class_name ChunkManager
extends Node

## True 2D All-Direction deterministic 16x16-tile chunk streaming manager (v0.5.0).
## Supports (cx, cy) streaming outward from starter cove (1, 0) / Hearth (20, 9),
## layered elevation & moisture noise biomes, curved coastline + offshore islets,
## meandering freshwater river + wooden bridge + stepping-stone fords, open north
## cliff trail pass, M4-07 feathered transitions, M4-08 scenic props, M5-01 rare
## landmarks, and zero prop/wildlife overlap spacing.

const CHUNK_TILES: int = 16
const TILE_PX: int = 16
const CHUNK_PX: int = CHUNK_TILES * TILE_PX

const STREAM_RADIUS_X: int = 2
const STREAM_RADIUS_Y: int = 1
const CAMP_CHUNK_X: int = 1
const CAMP_CHUNK_Y: int = 0
const CAMP_HEARTH_TILE: Vector2i = Vector2i(20, 9)
const TRAIL_CENTER_X: int = 19 # 3-tile-wide main north pass at x=18, 19, 20 for smooth diagonal movement

enum Biome {
	OCEAN_DEEP,
	OCEAN_SHALLOW,
	BEACH,
	COASTAL_MEADOW,
	WILDFLOWER_HIGHLAND,
	DEEP_REDWOOD,
	MISTY_MARSH,
	SLATE_HIGHLAND,
	RUIN_GROVE,
}

# Resource node catalog (M1-01, skipping r0_c2 clipped trunk per AGENTS.md)
const RESOURCE_DEFS: Dictionary = {
	"driftwood": {"tex": "res://assets/art_sliced/props/m1_01/r1_c2.png", "item": "driftwood", "qty": 2, "hp": 1, "solid": false, "label": "Driftwood"},
	"berry_bush": {"tex": "res://assets/art_sliced/props/m1_01/r1_c1.png", "item": "berries", "qty": 3, "hp": 1, "solid": false, "label": "Berry Bush"},
	"pine": {"tex": "res://assets/art_sliced/props/m1_01/r0_c1.png", "item": "redwood_log", "qty": 3, "hp": 2, "solid": true, "label": "Young Pine"},
	"iron_ore": {"tex": "res://assets/art_sliced/props/m1_01/r2_c0.png", "item": "iron_ore", "qty": 2, "hp": 2, "solid": true, "label": "Iron Vein"},
	"copper_ore": {"tex": "res://assets/art_sliced/props/m1_01/r2_c1.png", "item": "iron_ore", "qty": 2, "hp": 2, "solid": true, "label": "Copper Vein"},
	"boulder": {"tex": "res://assets/art_sliced/props/m1_01/r2_c4.png", "item": "stone", "qty": 3, "hp": 2, "solid": true, "label": "Mossy Boulder"},
	"salvage": {"tex": "res://assets/art_sliced/props/m1_01/r2_c3.png", "item": "brass_gear", "qty": 1, "hp": 1, "solid": false, "label": "Salvage Pile"},
}

# Low Tide discovery catalog (ADD-04)
const LOW_TIDE_LOOT_DEFS: Dictionary = {
	"sunken_crate": {
		"intact": "res://assets/art_sliced/props/add_04/r0_c0.png",
		"opened": "res://assets/art_sliced/props/add_04/r1_c0.png",
		"item": "flax_reeds",
		"qty": 3,
		"label": "Sunken Crate",
	},
	"pearl_clam": {
		"intact": "res://assets/art_sliced/props/add_04/r0_c1.png",
		"opened": "res://assets/art_sliced/props/add_04/r1_c1.png",
		"item": "pearl_shell",
		"qty": 1,
		"label": "Giant Pearl Clam",
	},
	"anchor_lockbox": {
		"intact": "res://assets/art_sliced/props/add_04/r0_c2.png",
		"opened": "res://assets/art_sliced/props/add_04/r1_c2.png",
		"item": "brass_gear",
		"qty": 2,
		"label": "Anchor Lockbox",
	},
	"tide_ore": {
		"intact": "res://assets/art_sliced/props/add_04/r0_c3.png",
		"opened": "res://assets/art_sliced/props/add_04/r1_c3.png",
		"item": "sea_crystal",
		"qty": 2,
		"label": "Glowing Tide-Ore",
	},
}

# M4-08 scenic inland props catalog
const SCENIC_PROP_DEFS: Array[Dictionary] = [
	{"id": "old_campfire", "tex": "res://assets/art_sliced/props/m4_08/r0_c0.png", "solid": true, "biome": "redwood"},
	{"id": "signpost", "tex": "res://assets/art_sliced/props/m4_08/r0_c1.png", "solid": true, "biome": "meadow"},
	{"id": "hollow_log", "tex": "res://assets/art_sliced/props/m4_08/r0_c2.png", "solid": true, "biome": "redwood"},
	{"id": "monolith", "tex": "res://assets/art_sliced/props/m4_08/r0_c3.png", "solid": true, "biome": "ruin"},
	{"id": "spring_pool", "tex": "res://assets/art_sliced/props/m4_08/r1_c0.png", "solid": false, "biome": "meadow"},
	{"id": "mushroom_ring", "tex": "res://assets/art_sliced/props/m4_08/r1_c1.png", "solid": false, "biome": "redwood"},
	{"id": "trail_cairn", "tex": "res://assets/art_sliced/props/m4_08/r1_c2.png", "solid": true, "biome": "highland"},
	{"id": "ivy_wagon", "tex": "res://assets/art_sliced/props/m4_08/r1_c3.png", "solid": true, "biome": "meadow"},
	{"id": "mossy_boulder_lg", "tex": "res://assets/art_sliced/props/m4_08/r2_c0.png", "solid": true, "biome": "highland"},
	{"id": "ruin_arch", "tex": "res://assets/art_sliced/props/m4_08/r2_c1.png", "solid": false, "biome": "ruin"},
	{"id": "berry_bramble", "tex": "res://assets/art_sliced/props/m4_08/r2_c2.png", "solid": false, "biome": "meadow"},
	{"id": "crystal_beacon", "tex": "res://assets/art_sliced/props/m4_08/r2_c3.png", "solid": true, "biome": "cave"},
]

# Outer landmarks (M5-01 + Sea Cave entrance from M5-02)
const LANDMARK_PLACEMENTS: Array[Dictionary] = [
	{"id": "shipwreck_west", "cx": -1, "cy": 0, "local": Vector2i(8, 15), "type": "shipwreck", "name": "Weathered Shipwreck", "tex": "res://assets/art_sliced/landmarks/m5_01/r0_c0.png"},
	{"id": "mossy_shrine_ne", "cx": 2, "cy": -1, "local": Vector2i(8, 7), "type": "shrine", "name": "Ancient Mossy Shrine", "tex": "res://assets/art_sliced/landmarks/m5_01/r0_c1.png"},
	{"id": "watchtower_nw", "cx": 0, "cy": -1, "local": Vector2i(7, 6), "type": "watchtower", "name": "Ruined Watchtower", "tex": "res://assets/art_sliced/landmarks/m5_01/r0_c2.png"},
	{"id": "sea_cave_north", "cx": 1, "cy": -2, "local": Vector2i(10, 8), "type": "cave", "name": "Glowing Sea Cave", "tex": "res://assets/art_sliced/props/m4_08/r2_c3.png"},
]

var world_seed: int = 4082026

static var _noise_seed_cached: int = -1
static var _warp_noise: FastNoiseLite = null
static var _elev_noise: FastNoiseLite = null
static var _moist_noise: FastNoiseLite = null


static func _ensure_noises(base_seed: int) -> void:
	if _noise_seed_cached == base_seed and _warp_noise != null:
		return
	_noise_seed_cached = base_seed
	_warp_noise = FastNoiseLite.new()
	_warp_noise.seed = base_seed + 101
	_warp_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_warp_noise.frequency = 0.045
	_elev_noise = FastNoiseLite.new()
	_elev_noise.seed = base_seed + 11
	_elev_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_elev_noise.frequency = 0.052
	_elev_noise.fractal_octaves = 2
	_moist_noise = FastNoiseLite.new()
	_moist_noise.seed = base_seed + 53
	_moist_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_moist_noise.frequency = 0.058
	_moist_noise.fractal_octaves = 2


static func chunk_key(cx: int, cy: int = 0) -> String:
	return "%d,%d" % [cx, cy]


static func world_to_chunk_x(world_pos: Vector2) -> int:
	return int(floor(world_pos.x / float(CHUNK_PX)))


static func world_to_chunk_y(world_pos: Vector2) -> int:
	return int(floor(world_pos.y / float(CHUNK_PX)))


static func world_to_chunk(world_pos: Vector2) -> Vector2i:
	return Vector2i(world_to_chunk_x(world_pos), world_to_chunk_y(world_pos))


static func get_shoreline_row(tide: int) -> int:
	match tide:
		TimeManager.TideState.LOW:
			return 17
		TimeManager.TideState.HIGH:
			return 15
		_:
			return 16


static func get_curved_shore_row(tx: int, tide: int, base_seed: int = 4082026) -> int:
	return int(round(get_curved_shore_y_f(float(tx), tide, base_seed)))


static func get_curved_shore_y_f(tx_f: float, tide: int, base_seed: int = 4082026) -> float:
	var base_y: float = float(get_shoreline_row(tide))
	var dx: float = tx_f - float(CAMP_HEARTH_TILE.x)
	# Keep starter cove sandy beach wide & seam-free across both 16:9 and 20:9 cameras
	if absf(dx) <= 22.0:
		return base_y
	var blend: float = clampf((absf(dx) - 22.0) / 18.0, 0.0, 1.0)
	var phase: float = float((base_seed % 997)) * 0.017
	var curve: float = sin(dx * 0.072 + phase) * 2.4 + cos(dx * 0.032 - phase * 0.6) * 1.4
	return base_y + curve * blend


static func get_cliff_row(tx: int, base_seed: int = 4082026) -> int:
	# Keep camp cliff pass, waterfall alcove & cabin backdrop crisp at y=3 (2-tile-tall face: y=3 & y=4),
	# then curve gently northward/southward outside camp so the cliff never reads like a ruler-straight wall!
	var dx: float = float(tx - CAMP_HEARTH_TILE.x)
	if absf(dx) <= 10.0 or (tx >= 7 and tx <= 12):
		return 3
	var blend: float = clampf((absf(dx) - 10.0) / 14.0, 0.0, 1.0)
	var phase: float = float(base_seed % 421) * 0.023
	var wave: float = sin(dx * 0.095 + phase) * 1.1 + cos(dx * 0.045) * 0.6
	return clampi(3 + int(round(wave * blend)), 1, 4)


static func _islet_sdf(tx_f: float, ty_f: float, tide: int, base_seed: int = 4082026) -> float:
	# Returns negative inside rounded organic islet, 0.0 at shoreline, positive in water.
	var shore_base: float = float(get_shoreline_row(tide))
	var phase: float = float(base_seed % 313) * 0.03
	var c1 := Vector2(4.0, shore_base + 7.2)
	var c2 := Vector2(42.0, shore_base + 6.4 + sin(phase) * 0.5)
	var p1 := Vector2(tx_f, ty_f) - c1
	var p2 := Vector2(tx_f, ty_f) - c2
	var a1: float = atan2(p1.y, p1.x)
	var a2: float = atan2(p2.y, p2.x)
	# Organic slightly oblong cove islets with gentle scalloped lobes (NEVER a 3x3 square!)
	var r1: float = 3.2 + sin(a1 * 3.0 + phase) * 0.28 + cos(a1 * 2.0) * 0.22
	var r2: float = 3.5 + sin(a2 * 3.0 - phase) * 0.30 + cos(a2 * 2.0 + 1.0) * 0.24
	var d1: float = Vector2(p1.x, p1.y * 1.16).length() - r1
	var d2: float = Vector2(p2.x, p2.y * 1.14).length() - r2
	return minf(d1, d2)


static func is_offshore_islet(tx: int, ty: int, shore_y: int, base_seed: int = 4082026) -> bool:
	if ty < shore_y + 3 or ty > shore_y + 12:
		return false
	var tide_guess: int = TimeManager.TideState.LOW if shore_y >= 17 else (TimeManager.TideState.HIGH if shore_y <= 15 else TimeManager.TideState.RISING)
	return _islet_sdf(float(tx) + 0.5, float(ty) + 0.5, tide_guess, base_seed) <= 0.15


static func is_offshore_islet_grass(tx: int, ty: int, tide: int, base_seed: int = 4082026) -> bool:
	return _islet_sdf(float(tx) + 0.5, float(ty) + 0.5, tide, base_seed) <= -1.05


static func get_water_depth_field(base_seed: int, tx_f: float, ty_f: float, tide: int = TimeManager.TideState.LOW) -> float:
	# Single Source of Truth for shader ocean depth, animations, and spawn safety!
	#   0.00..0.33 = dry land / dry beach sand
	#   0.33..0.41 = damp wet sand edge
	#   0.41..0.60 = shallow turquoise water (wading / Witch hover)
	#   0.60..1.00 = deep coastal sapphire (rafting / rowboat)
	var shore_f: float = get_curved_shore_y_f(tx_f, tide, base_seed)
	var dist_from_shore: float = ty_f - shore_f
	# Main coastline depth
	var main_d: float = clampf(0.41 + dist_from_shore * 0.088, 0.0, 1.0)
	# Blend smoothly around organic rounded offshore islets
	var isl_d: float = _islet_sdf(tx_f, ty_f, tide, base_seed)
	if isl_d < 2.8:
		var islet_water_d: float = clampf(0.41 + isl_d * 0.095, 0.0, 1.0)
		main_d = minf(main_d, islet_water_d)
	return main_d


static func is_dry_land_pos(base_seed: int, world_pos: Vector2, tide: int = TimeManager.TideState.LOW) -> bool:
	var tx_f: float = world_pos.x / float(TILE_PX)
	var ty_f: float = world_pos.y / float(TILE_PX)
	var tx: int = int(floor(tx_f))
	var ty: int = int(floor(ty_f))
	if is_bridge_tile(tx, ty, base_seed) or is_ford_tile(tx, ty, base_seed):
		return true
	if is_river_tile(tx, ty, base_seed):
		return false
	return get_water_depth_field(base_seed, tx_f, ty_f, tide) < 0.41


static func is_camp_dirt_tile(tx: int, ty: int) -> bool:
	# Organic rounded Hearth clearing around (20.5, 9.5) — domain-warped edge, ZERO 90-degree blocks!
	_ensure_noises(4082026)
	var wx: float = float(tx) + 0.5 + _warp_noise.get_noise_2d(float(tx) * 2.2, float(ty) * 2.2) * 0.45
	var wy: float = float(ty) + 0.5 + _warp_noise.get_noise_2d(float(tx) * 2.2 + 31.0, float(ty) * 2.2 - 19.0) * 0.40
	var dx: float = wx - 20.5
	var dy: float = wy - 9.5
	if (dx * dx) / 10.2 + (dy * dy) / 4.8 <= 1.0:
		return true
	# Slender graceful west path to Cabin door (x=14..17, y=9)
	if ty == 9 and tx >= 14 and tx <= 17:
		return true
	# Smooth curving east path toward Dock Alcove (diagonal curve, zero rigid stair!)
	if ty == 10 and tx >= 23 and tx <= 25:
		return true
	if ty == 11 and tx >= 25 and tx <= 29:
		return true
	return false


static func get_islet_landmarks(base_seed: int = 4082026) -> Array[Dictionary]:
	# Purposeful focal landmarks seated strictly inside each rounded islet's grass core!
	var shore_base: int = get_shoreline_row(TimeManager.TideState.LOW)
	var phase: float = float(base_seed % 313) * 0.03
	var w_center := Vector2i(4, shore_base + 7)
	var e_center := Vector2i(42, shore_base + 6 + int(round(sin(phase) * 0.5)))
	return [
		{"id": "islet_w_pine", "kind": "prop", "tex": "res://assets/art_sliced/v140/cliffs_trees/tree_cliff_pine_gnarled.png", "tile": w_center + Vector2i(-1, -1), "solid": true, "offset": Vector2(0, -30), "scale": 0.62},
		{"id": "islet_w_rock", "kind": "prop", "tex": "res://assets/art_sliced/v140/cliffs_trees/rock_mossy_cluster.png", "tile": w_center + Vector2i(1, 0), "solid": true, "offset": Vector2(0, -14), "scale": 0.44},
		{"id": "islet_w_crystal", "kind": "harvest", "item": "sea_crystal", "qty": 3, "label": "Islet Tide-Ore", "tex": "res://assets/art_sliced/props/add_04/r0_c3.png", "tile": w_center + Vector2i(0, 1)},
		{"id": "islet_e_pine", "kind": "prop", "tex": "res://assets/art_sliced/v140/cliffs_trees/tree_cliff_pine_gnarled.png", "tile": e_center + Vector2i(-1, -1), "solid": true, "offset": Vector2(0, -30), "scale": 0.64},
		{"id": "islet_e_rock", "kind": "prop", "tex": "res://assets/art_sliced/v140/cliffs_trees/rock_mossy_cluster.png", "tile": e_center + Vector2i(1, -1), "solid": true, "offset": Vector2(0, -14), "scale": 0.42},
		{"id": "islet_e_salvage", "kind": "harvest", "item": "brass_gear", "qty": 2, "label": "Salvage Chest", "tex": "res://assets/art_sliced/props/add_04/r0_c0.png", "tile": e_center + Vector2i(0, 1)},
	]


static func is_tile_reachable(base_seed: int, start_tile: Vector2i, goal_tile: Vector2i, max_steps: int = 800, allow_water: bool = false) -> bool:
	if start_tile == goal_tile:
		return true
	var queue: Array[Vector2i] = [start_tile]
	var visited: Dictionary = {start_tile: true}
	var dirs: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]
	var steps: int = 0
	while not queue.is_empty() and steps < max_steps:
		var cur: Vector2i = queue.pop_front()
		steps += 1
		for d in dirs:
			var nxt: Vector2i = cur + d
			if visited.has(nxt):
				continue
			if nxt == goal_tile:
				return true
			var cr: int = get_cliff_row(nxt.x, base_seed)
			if (nxt.y == cr or nxt.y == cr + 1) and not (nxt.x >= 18 and nxt.x <= 20):
				continue
			if not allow_water and not is_bridge_tile(nxt.x, nxt.y, base_seed) and not is_ford_tile(nxt.x, nxt.y, base_seed):
				if is_river_tile(nxt.x, nxt.y, base_seed):
					continue
				if get_water_depth_field(base_seed, float(nxt.x) + 0.5, float(nxt.y) + 0.5, TimeManager.TideState.LOW) >= 0.56:
					continue
			visited[nxt] = true
			queue.append(nxt)
	return false


static func get_river_center_y(tx: int, base_seed: int = 4082026) -> int:
	var phase: float = float((base_seed % 509)) * 0.013
	# Keep main wooden bridge straight & readable directly north of camp clearing
	if abs(tx - TRAIL_CENTER_X) <= 8:
		return -3
	return -3 + int(round(sin(float(tx - TRAIL_CENTER_X) * 0.14 + phase) * 1.4))


static func is_river_tile(tx: int, ty: int, base_seed: int = 4082026) -> bool:
	var ry: int = get_river_center_y(tx, base_seed)
	# Recessed 2-tile-wide meandering northern river!
	if ty == ry or ty == ry + 1:
		return true
	var prev_ry: int = get_river_center_y(tx - 1, base_seed)
	if prev_ry != ry and (ty == prev_ry or ty == prev_ry + 1):
		return true
	return false


static func is_bridge_tile(tx: int, ty: int, base_seed: int = 4082026) -> bool:
	if not is_river_tile(tx, ty, base_seed):
		return false
	# Main wooden bridge centered cleanly on the 3-tile-wide North Trail pass (18, 19, 20)!
	if tx >= TRAIL_CENTER_X - 1 and tx <= TRAIL_CENTER_X + 1:
		return true
	# Additional wooden bridge west & east along secondary trails
	if tx == -2 or tx == 40:
		return true
	return false


static func is_ford_tile(tx: int, ty: int, base_seed: int = 4082026) -> bool:
	if not is_river_tile(tx, ty, base_seed) or is_bridge_tile(tx, ty, base_seed):
		return false
	# Stepping-stone fords spaced cleanly across the river
	var mod_x: int = posmod(tx - 8, 22)
	return mod_x == 0


static func is_main_trail_tile(tx: int, ty: int) -> bool:
	# Continuous walkable dirt trail running directly north from starter camp clearing into deep woods.
	# Widened to 3 tiles (18, 19, 20) so diagonal entry feels smooth with zero snagging.
	if tx >= TRAIL_CENTER_X - 1 and tx <= TRAIL_CENTER_X + 1:
		if ty <= 11 and ty >= -28:
			return true
	# East-west crossroads just north of the river bridge and south near camp
	if (ty == 6 or ty == -10) and tx >= -24 and tx <= 60:
		return true
	return false


static func _value_noise_2d(x: int, y: int, base_seed: int) -> float:
	var h: int = base_seed ^ (x * 374761393) ^ (y * 668265263)
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
	return float(h) / 2147483647.0


static func smooth_noise_2d(tx: float, ty: float, scale: float, base_seed: int) -> float:
	var sx: float = tx / scale
	var sy: float = ty / scale
	var x0: int = int(floor(sx))
	var y0: int = int(floor(sy))
	var fx: float = sx - float(x0)
	var fy: float = sy - float(y0)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var n00: float = _value_noise_2d(x0, y0, base_seed)
	var n10: float = _value_noise_2d(x0 + 1, y0, base_seed)
	var n01: float = _value_noise_2d(x0, y0 + 1, base_seed)
	var n11: float = _value_noise_2d(x0 + 1, y0 + 1, base_seed)
	var nx0: float = lerpf(n00, n10, fx)
	var nx1: float = lerpf(n01, n11, fx)
	return lerpf(nx0, nx1, fy)


static func get_biome(base_seed: int, tx: int, ty: int, tide: int = TimeManager.TideState.LOW) -> int:
	var shore_y: int = get_curved_shore_row(tx, tide, base_seed)
	if ty >= shore_y:
		if is_offshore_islet(tx, ty, shore_y, base_seed):
			return Biome.COASTAL_MEADOW if is_offshore_islet_grass(tx, ty, tide, base_seed) else Biome.BEACH
		var wd: float = get_water_depth_field(base_seed, float(tx) + 0.5, float(ty) + 0.5, tide)
		if wd >= 0.60 or ty >= shore_y + 3:
			return Biome.OCEAN_DEEP
		return Biome.OCEAN_SHALLOW

	if ty >= 13 and ty < shore_y:
		return Biome.BEACH

	# Keep starter cove clearing & immediate flanks sunny coastal meadow
	if tx >= 6 and tx <= 34 and ty >= -2 and ty <= 12:
		return Biome.COASTAL_MEADOW

	var ry: int = get_river_center_y(tx, base_seed)
	# Domain-warped FastNoiseLite elevation & moisture so northern plateaus & biome borders curve organically!
	_ensure_noises(base_seed)
	var wx: float = float(tx) + _warp_noise.get_noise_2d(float(tx), float(ty)) * 5.2
	var wy: float = float(ty) + _warp_noise.get_noise_2d(float(tx) + 73.0, float(ty) - 41.0) * 5.2
	var elev: float = _elev_noise.get_noise_2d(wx, wy) * 0.5 + 0.5
	var moist: float = _moist_noise.get_noise_2d(wx, wy) * 0.5 + 0.5

	# Smooth cohesive northern forest belt north of the meandering river!
	if ty < ry:
		if elev > 0.78 and ty <= -12:
			return Biome.SLATE_HIGHLAND
		if moist > 0.68 and tx >= 36:
			return Biome.MISTY_MARSH
		if elev > 0.62 and moist < 0.30 and ty <= -10:
			return Biome.RUIN_GROVE
		return Biome.DEEP_REDWOOD

	# Coastal highlands & eastern marsh transition smoothly beyond the cove
	if tx >= 36 and moist > 0.56:
		return Biome.MISTY_MARSH
	if elev > 0.68 and ty <= 10:
		return Biome.WILDFLOWER_HIGHLAND
	if moist > 0.62 and tx <= 2:
		return Biome.DEEP_REDWOOD
	return Biome.COASTAL_MEADOW


static func is_water_biome(b: int) -> bool:
	return b == Biome.OCEAN_DEEP or b == Biome.OCEAN_SHALLOW


static func is_low_tide_loot_exposed(tide: int) -> bool:
	return tide == TimeManager.TideState.LOW


static func hash_chunk_seed(base_seed: int, cx: int, cy: int = 0) -> int:
	var h: int = base_seed ^ (cx * 73856093) ^ (cy * 19349663)
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
	return h if h > 0 else 1


static func get_difficulty_tier(world_pos: Vector2) -> float:
	# Starter Cove (1.0x) -> Deep Forest/Marsh (2.5x) -> Sea Cave/Outer Landmarks (5.0x)
	var hearth_pos := Vector2(float(CAMP_HEARTH_TILE.x * TILE_PX), float(CAMP_HEARTH_TILE.y * TILE_PX))
	var dist_tiles: float = world_pos.distance_to(hearth_pos) / float(TILE_PX)
	if dist_tiles <= 18.0:
		return 1.0
	if dist_tiles <= 44.0:
		return lerpf(1.0, 2.5, (dist_tiles - 18.0) / 26.0)
	return lerpf(2.5, 5.0, clampf((dist_tiles - 44.0) / 40.0, 0.0, 1.0))


static func _can_place(tile: Vector2i, occupied: Dictionary, min_spacing: int, is_camp_chunk: bool) -> bool:
	# Protect generous 10x6+ walkable clearing around Starter Hearth + Cabin door + East Dock walkway
	if is_camp_chunk and tile.x >= 12 and tile.x <= 27 and tile.y >= 4 and tile.y <= 12:
		return false
	# Protect East Trader Dock Alcove so bushes/trees never overlap merchants or stall
	if is_camp_chunk and tile.x >= 28 and tile.x <= 35 and tile.y >= 9 and tile.y <= 13:
		return false
	# Protect main north trail, bridges, and river channel from blocking spawns
	if (tile.x == TRAIL_CENTER_X or tile.x == TRAIL_CENTER_X + 1) and tile.y <= 12 and tile.y >= -20:
		return false
	for existing_var in occupied.keys():
		var other: Vector2i = existing_var as Vector2i
		var dx: int = abs(tile.x - other.x)
		var dy: int = abs(tile.y - other.y)
		if dx == 0 and dy == 0:
			return false
		if (dx + dy) < min_spacing:
			return false
	return true


static func generate_chunk_data(base_seed: int, cx: int, cy: int = 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash_chunk_seed(base_seed, cx, cy)
	var is_camp_chunk: bool = (cx == CAMP_CHUNK_X and cy == CAMP_CHUNK_Y)

	var resources: Array[Dictionary] = []
	var loot_nodes: Array[Dictionary] = []
	var wildlife: Array[Dictionary] = []
	var nature_loops: Array[Dictionary] = []
	var scenic_props: Array[Dictionary] = []
	var landmarks: Array[Dictionary] = []

	var tile_start_x: int = cx * CHUNK_TILES
	var tile_start_y: int = cy * CHUNK_TILES
	var occupied: Dictionary = {}

	# Compute dominant biome at chunk center for parchment map coloring
	var center_biome: int = get_biome(base_seed, tile_start_x + 8, tile_start_y + 8)

	# Reserve fixed camp clearing & north pass tiles on starter chunk
	if is_camp_chunk:
		occupied[Vector2i(16, 8)] = "camp_prop"
		occupied[Vector2i(25, 8)] = "camp_prop"
		occupied[Vector2i(17, 10)] = "lantern"
		occupied[Vector2i(23, 10)] = "lantern"
		occupied[Vector2i(20, 9)] = "hearth"

	# 0. Check rare outer landmarks (M5-01 / Sea Cave)
	for lm in LANDMARK_PLACEMENTS:
		if int(lm["cx"]) == cx and int(lm["cy"]) == cy:
			var lloc: Vector2i = lm["local"] as Vector2i
			var lt := Vector2i(tile_start_x + lloc.x, tile_start_y + lloc.y)
			occupied[lt] = "landmark"
			landmarks.append({
				"id": str(lm["id"]),
				"type": str(lm["type"]),
				"name": str(lm["name"]),
				"tex": str(lm["tex"]),
				"tile": lt,
			})

	# Skip land props on pure deep ocean chunks (cy >= 2)
	var is_ocean_chunk: bool = (cy >= 2)
	if is_ocean_chunk:
		return {
			"cx": cx,
			"cy": cy,
			"key": chunk_key(cx, cy),
			"biome": Biome.OCEAN_DEEP,
			"tile_start_x": tile_start_x,
			"tile_start_y": tile_start_y,
			"resources": resources,
			"loot": loot_nodes,
			"wildlife": wildlife,
			"nature_loops": nature_loops,
			"scenic_props": scenic_props,
			"landmarks": landmarks,
		}

	# Coastal belt chunks (cy == 0): tide pools, rock waves, beach loot, driftwood!
	if cy == 0:
		var pool_offset: int = (abs(cx * 5 + 3) + rng.randi_range(0, 3)) % 11 + 2
		var pool_tile := Vector2i(tile_start_x + pool_offset, 14)
		if _can_place(pool_tile, occupied, 2, is_camp_chunk):
			occupied[pool_tile] = "tide_pool"
			nature_loops.append({"type": "tide_pool", "tile": pool_tile})

		if (abs(hash_chunk_seed(base_seed + 19, cx, cy)) % 3) != 0:
			var wave_tx: int = tile_start_x + ((abs(cx * 7 + 11) + rng.randi_range(0, 2)) % 12) + 2
			var wave_tile := Vector2i(wave_tx, 17)
			if _can_place(wave_tile, occupied, 2, false):
				occupied[wave_tile] = "rock_waves"
				nature_loops.append({"type": "rock_waves", "tile": wave_tile})

		var loot_keys: Array[String] = ["sunken_crate", "pearl_clam", "anchor_lockbox", "tide_ore"]
		for i in range(2):
			for _attempt in range(10):
				var lx: int = tile_start_x + (2 + i * 7 + rng.randi_range(0, 3))
				lx = clampi(lx, tile_start_x + 1, tile_start_x + CHUNK_TILES - 2)
				var sy_l: int = get_curved_shore_row(lx, TimeManager.TideState.LOW, base_seed)
				var ly: int = sy_l - 2
				var lt := Vector2i(lx, ly)
				var lwd: float = get_water_depth_field(base_seed, float(lx) + 0.5, float(ly) + 0.5, TimeManager.TideState.LOW)
				if lwd < 0.34 and _can_place(lt, occupied, 3, false):
					occupied[lt] = "loot"
					loot_nodes.append({
						"id": "loot_%d_%d" % [cx, i],
						"type": loot_keys[(abs(cx) * 2 + i + rng.randi_range(0, 1)) % loot_keys.size()],
						"tile": lt,
					})
					break

	# Nature loops (swaying pine & rustling bush) on non-ocean dry land chunks
	if cy <= 0:
		var py_min: int = tile_start_y + 2
		var py_max: int = (9 if cy == 0 else tile_start_y + CHUNK_TILES - 3)
		for _attempt in range(12):
			var pt := Vector2i(tile_start_x + rng.randi_range(1, CHUNK_TILES - 2), rng.randi_range(py_min, py_max))
			var cr: int = get_cliff_row(pt.x, base_seed)
			var pwd: float = get_water_depth_field(base_seed, float(pt.x) + 0.5, float(pt.y) + 0.5, TimeManager.TideState.LOW)
			if pwd < 0.16 and not (pt.y == cr or pt.y == cr + 1) and not is_river_tile(pt.x, pt.y, base_seed) and _can_place(pt, occupied, 3, is_camp_chunk):
				occupied[pt] = "sway_pine"
				nature_loops.append({"type": "sway_pine", "tile": pt})
				break

		var bt := Vector2i(tile_start_x + (1 if is_camp_chunk else rng.randi_range(2, CHUNK_TILES - 3)), 10 if cy == 0 else rng.randi_range(tile_start_y + 2, tile_start_y + CHUNK_TILES - 3))
		var bcr: int = get_cliff_row(bt.x, base_seed)
		var bwd: float = get_water_depth_field(base_seed, float(bt.x) + 0.5, float(bt.y) + 0.5, TimeManager.TideState.LOW)
		if bwd < 0.16 and not (bt.y == bcr or bt.y == bcr + 1) and not is_river_tile(bt.x, bt.y, base_seed) and _can_place(bt, occupied, 2, is_camp_chunk):
			occupied[bt] = "rustle_bush"
			nature_loops.append({"type": "rustle_bush", "tile": bt})

	# M4-08 scenic inland props on cy <= 0 (always place a signpost right beside the camp north trail!)
	if is_camp_chunk:
		var sp_tile := Vector2i(21, 5)
		occupied[sp_tile] = "signpost"
		scenic_props.append({"id": "signpost", "tex": "res://assets/art_sliced/props/m4_08/r0_c1.png", "solid": true, "tile": sp_tile})
	elif cy < 0:
		var prop_count: int = 3
		for i in range(prop_count):
			for _attempt in range(12):
				var tx: int = tile_start_x + rng.randi_range(2, CHUNK_TILES - 3)
				var ty: int = tile_start_y + rng.randi_range(2, CHUNK_TILES - 3)
				var pt := Vector2i(tx, ty)
				if is_river_tile(tx, ty, base_seed) or is_main_trail_tile(tx, ty):
					continue
				if _can_place(pt, occupied, 3, false):
					var b: int = get_biome(base_seed, tx, ty)
					var pool: Array[Dictionary] = _scenic_pool_for_biome(b)
					var pick: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
					occupied[pt] = "scenic"
					scenic_props.append({"id": str(pick["id"]), "tex": str(pick["tex"]), "solid": bool(pick["solid"]), "tile": pt})
					break

	# Resource nodes (M1-01) enforcing min spacing >= 3 & strict dry-land exclusion
	var res_keys: Array[String] = ["driftwood", "berry_bush", "pine", "iron_ore", "copper_ore", "boulder", "salvage"]
	if cy < 0:
		res_keys = ["pine", "pine", "berry_bush", "iron_ore", "copper_ore", "boulder", "berry_bush"]
	var target_res: int = 4 if is_camp_chunk else 5
	for i in range(target_res):
		for _attempt in range(16):
			var rtype: String = res_keys[rng.randi_range(0, res_keys.size() - 1)]
			var tx: int = tile_start_x + rng.randi_range(1, CHUNK_TILES - 2)
			var ty: int
			if cy == 0:
				ty = 13 if (rtype == "driftwood" or rtype == "salvage") else rng.randi_range(6, 11)
			else:
				ty = tile_start_y + rng.randi_range(1, CHUNK_TILES - 2)
			if is_river_tile(tx, ty, base_seed) or is_main_trail_tile(tx, ty):
				continue
			var rcr: int = get_cliff_row(tx, base_seed)
			if ty == rcr or ty == rcr + 1:
				continue
			var rwd: float = get_water_depth_field(base_seed, float(tx) + 0.5, float(ty) + 0.5, TimeManager.TideState.LOW)
			# Strict exclusion: NEVER spawn trees, bushes, rocks, or ore on wet sand, surf, shallow water, or islets!
			var is_beach_pick: bool = (rtype == "driftwood" or rtype == "salvage")
			if is_beach_pick and rwd >= 0.30:
				continue
			if not is_beach_pick and rwd >= 0.16:
				continue
			if is_offshore_islet(tx, ty, get_curved_shore_row(tx, TimeManager.TideState.LOW, base_seed), base_seed):
				continue
			var rt := Vector2i(tx, ty)
			if _can_place(rt, occupied, 3, is_camp_chunk):
				occupied[rt] = rtype
				var rid: String = ("res_%d_%d" % [cx, i]) if cy == 0 else ("res_%d_%d_%d" % [cx, cy, i])
				resources.append({"id": rid, "type": rtype, "tile": rt})
				break

	# Ambient wildlife (M1-07) enforcing min spacing >= 2 & strict water/land rules!
	var critter_types: Array[String] = ["seagull", "deer", "otter", "sand_crab"]
	if cy != 0:
		critter_types = ["deer", "seagull", "deer", "otter"]
	for i in range(2):
		var wtype: String = critter_types[(abs(cx) + abs(cy) + i * 2) % critter_types.size()]
		for _attempt in range(16):
			var wx: int = tile_start_x + rng.randi_range(2, CHUNK_TILES - 3)
			var wy: int
			if cy == 0:
				var wsy: int = get_curved_shore_row(wx, TimeManager.TideState.LOW, base_seed)
				wy = wsy + 2 if wtype == "otter" else (wsy - 3 if wtype == "sand_crab" else (wsy - 4 if wtype == "seagull" else rng.randi_range(7, 10)))
			else:
				wy = tile_start_y + rng.randi_range(2, CHUNK_TILES - 3)
			var wcr: int = get_cliff_row(wx, base_seed)
			if wy == wcr or wy == wcr + 1:
				continue
			var wwd: float = get_water_depth_field(base_seed, float(wx) + 0.5, float(wy) + 0.5, TimeManager.TideState.LOW)
			if wtype == "otter":
				if wwd < 0.48:
					continue
			elif wtype == "deer":
				if wwd >= 0.16 or is_river_tile(wx, wy, base_seed) or is_offshore_islet(wx, wy, get_curved_shore_row(wx, TimeManager.TideState.LOW, base_seed), base_seed):
					continue
			else:
				if wwd >= 0.30 or is_river_tile(wx, wy, base_seed):
					continue
			var wt := Vector2i(wx, wy)
			if _can_place(wt, occupied, 2, is_camp_chunk):
				occupied[wt] = wtype
				wildlife.append({"id": "wild_%d_%d_%d" % [cx, cy, i], "type": wtype, "tile": wt})
				break

	return {
		"cx": cx,
		"cy": cy,
		"key": chunk_key(cx, cy),
		"biome": center_biome,
		"tile_start_x": tile_start_x,
		"tile_start_y": tile_start_y,
		"resources": resources,
		"loot": loot_nodes,
		"wildlife": wildlife,
		"nature_loops": nature_loops,
		"scenic_props": scenic_props,
		"landmarks": landmarks,
	}


static func _scenic_pool_for_biome(b: int) -> Array[Dictionary]:
	var tag: String = "meadow"
	match b:
		Biome.DEEP_REDWOOD:
			tag = "redwood"
		Biome.SLATE_HIGHLAND, Biome.WILDFLOWER_HIGHLAND:
			tag = "highland"
		Biome.RUIN_GROVE:
			tag = "ruin"
		Biome.MISTY_MARSH:
			tag = "redwood"
	var out: Array[Dictionary] = []
	for p in SCENIC_PROP_DEFS:
		if str(p["biome"]) == tag or str(p["biome"]) == "meadow":
			out.append(p)
	return out if not out.is_empty() else [SCENIC_PROP_DEFS[0]]


func get_active_chunk_coords_2d(center_world_pos: Vector2) -> Array[Vector2i]:
	var c: Vector2i = world_to_chunk(center_world_pos)
	var out: Array[Vector2i] = []
	for dy in range(-STREAM_RADIUS_Y, STREAM_RADIUS_Y + 1):
		for dx in range(-STREAM_RADIUS_X, STREAM_RADIUS_X + 1):
			out.append(Vector2i(c.x + dx, c.y + dy))
	return out


func get_active_chunk_coords(center_world_pos: Vector2) -> Array[int]:
	var center_cx: int = world_to_chunk_x(center_world_pos)
	var out: Array[int] = []
	for dx in range(-STREAM_RADIUS_X, STREAM_RADIUS_X + 1):
		out.append(center_cx + dx)
	return out
