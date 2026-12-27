class_name ChunkManager
extends Node

## Deterministic seed-based 16x16-tile chunk streaming manager for Tidewood.
## Uses a per-chunk tile occupancy grid + minimum prop spacing so driftwood,
## boulders, ore crystals, tide pools, and wildlife never double-stack or overlap.

const CHUNK_TILES: int = 16
const TILE_PX: int = 16
const CHUNK_PX: int = CHUNK_TILES * TILE_PX

const STREAM_RADIUS_X: int = 2
const CAMP_HEARTH_TILE: Vector2i = Vector2i(20, 9)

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

var world_seed: int = 4082026


static func chunk_key(cx: int) -> String:
	return "%d,0" % cx


static func world_to_chunk_x(world_pos: Vector2) -> int:
	return int(floor(world_pos.x / float(CHUNK_PX)))


static func get_shoreline_row(tide: int) -> int:
	match tide:
		TimeManager.TideState.LOW:
			return 17
		TimeManager.TideState.HIGH:
			return 15
		_:
			return 16


static func is_low_tide_loot_exposed(tide: int) -> bool:
	return tide == TimeManager.TideState.LOW


static func hash_chunk_seed(base_seed: int, cx: int) -> int:
	var h: int = base_seed ^ (cx * 73856093)
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
	return h if h > 0 else 1


static func _can_place(tile: Vector2i, occupied: Dictionary, min_spacing: int, is_camp_chunk: bool) -> bool:
	# Always preserve camp clearing, hearth, lanterns, stairs, and approach path.
	if is_camp_chunk and tile.x >= 16 and tile.x <= 24 and tile.y >= 4 and tile.y <= 12:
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


static func generate_chunk_data(base_seed: int, cx: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash_chunk_seed(base_seed, cx)
	var is_camp_chunk: bool = (cx == 1)

	var resources: Array[Dictionary] = []
	var loot_nodes: Array[Dictionary] = []
	var wildlife: Array[Dictionary] = []
	var nature_loops: Array[Dictionary] = []

	var tile_start_x: int = cx * CHUNK_TILES
	var occupied: Dictionary = {} # Vector2i -> String

	# Reserve camp fixed props on starting chunk so nothing spawns on top of them.
	if is_camp_chunk:
		occupied[Vector2i(16, 8)] = "camp_prop"
		occupied[Vector2i(25, 8)] = "camp_prop"
		occupied[Vector2i(17, 10)] = "lantern"
		occupied[Vector2i(23, 10)] = "lantern"
		occupied[Vector2i(20, 9)] = "hearth"

	# 1. Nature loops (M1-09) placed FIRST with varied offsets across chunks.
	var pool_offset: int = (abs(cx * 5 + 3) + rng.randi_range(0, 3)) % 11 + 2
	var pool_tile := Vector2i(tile_start_x + pool_offset, 14)
	if _can_place(pool_tile, occupied, 2, is_camp_chunk):
		occupied[pool_tile] = "tide_pool"
		nature_loops.append({"type": "tide_pool", "tile": pool_tile})

	# Rock waves vary cleanly across chunks (absent or shifted per chunk hash).
	if (abs(hash_chunk_seed(base_seed + 19, cx)) % 3) != 0:
		var wave_tx: int = tile_start_x + ((abs(cx * 7 + 11) + rng.randi_range(0, 2)) % 12) + 2
		var wave_tile := Vector2i(wave_tx, 17)
		if _can_place(wave_tile, occupied, 2, false):
			occupied[wave_tile] = "rock_waves"
			nature_loops.append({"type": "rock_waves", "tile": wave_tile})

	var pine_tx: int = tile_start_x + rng.randi_range(1, CHUNK_TILES - 2)
	for _attempt in range(8):
		var pt := Vector2i(pine_tx, rng.randi_range(6, 9))
		if _can_place(pt, occupied, 3, is_camp_chunk):
			occupied[pt] = "sway_pine"
			nature_loops.append({"type": "sway_pine", "tile": pt})
			break
		pine_tx = tile_start_x + rng.randi_range(1, CHUNK_TILES - 2)

	var bush_tx: int = tile_start_x + (1 if is_camp_chunk else rng.randi_range(2, CHUNK_TILES - 3))
	var bt := Vector2i(bush_tx, 10)
	if _can_place(bt, occupied, 2, is_camp_chunk):
		occupied[bt] = "rustle_bush"
		nature_loops.append({"type": "rustle_bush", "tile": bt})

	# 2. Low-Tide Beach Loot (ADD-04) spaced apart cleanly along wet sand belt (y=15).
	var loot_keys: Array[String] = ["sunken_crate", "pearl_clam", "anchor_lockbox", "tide_ore"]
	var loot_count: int = 2
	for i in range(loot_count):
		for _attempt in range(10):
			var lx: int = tile_start_x + (2 + i * 7 + rng.randi_range(0, 3))
			lx = clampi(lx, tile_start_x + 1, tile_start_x + CHUNK_TILES - 2)
			var lt := Vector2i(lx, 15)
			if _can_place(lt, occupied, 3, false):
				var ltype: String = loot_keys[(abs(cx) * 2 + i + rng.randi_range(0, 1)) % loot_keys.size()]
				occupied[lt] = "loot"
				loot_nodes.append({
					"id": "loot_%d_%d" % [cx, i],
					"type": ltype,
					"tile": lt,
				})
				break

	# 3. Resource nodes (M1-01) enforcing min spacing >= 3 so driftwood never double-stacks!
	var res_keys: Array[String] = ["driftwood", "berry_bush", "pine", "iron_ore", "copper_ore", "boulder", "salvage"]
	var target_res: int = 4 if is_camp_chunk else 5
	for i in range(target_res):
		var placed: bool = false
		for _attempt in range(16):
			var rtype: String = res_keys[rng.randi_range(0, res_keys.size() - 1)]
			var tx: int = tile_start_x + rng.randi_range(1, CHUNK_TILES - 2)
			var ty: int = 13 if (rtype == "driftwood" or rtype == "salvage") else rng.randi_range(6, 11)
			var rt := Vector2i(tx, ty)
			if _can_place(rt, occupied, 3, is_camp_chunk):
				occupied[rt] = rtype
				resources.append({
					"id": "res_%d_%d" % [cx, i],
					"type": rtype,
					"tile": rt,
				})
				placed = true
				break
		if not placed:
			continue

	# 4. Ambient wildlife (M1-07) enforcing min spacing >= 2 from ALL props, rocks, and ore!
	var critter_types: Array[String] = ["seagull", "deer", "otter", "sand_crab"]
	for i in range(2):
		var wtype: String = critter_types[(abs(cx) + i * 2) % critter_types.size()]
		for _attempt in range(16):
			var wx: int = tile_start_x + rng.randi_range(2, CHUNK_TILES - 3)
			var wy: int = 18 if wtype == "otter" else (15 if wtype == "sand_crab" else (14 if wtype == "seagull" else rng.randi_range(7, 10)))
			var wt := Vector2i(wx, wy)
			if _can_place(wt, occupied, 2, is_camp_chunk):
				occupied[wt] = wtype
				wildlife.append({
					"id": "wild_%d_%d" % [cx, i],
					"type": wtype,
					"tile": wt,
				})
				break

	return {
		"cx": cx,
		"key": chunk_key(cx),
		"tile_start_x": tile_start_x,
		"resources": resources,
		"loot": loot_nodes,
		"wildlife": wildlife,
		"nature_loops": nature_loops,
	}


func get_active_chunk_coords(center_world_pos: Vector2) -> Array[int]:
	var center_cx: int = world_to_chunk_x(center_world_pos)
	var out: Array[int] = []
	for dx in range(-STREAM_RADIUS_X, STREAM_RADIUS_X + 1):
		out.append(center_cx + dx)
	return out
