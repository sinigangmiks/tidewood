class_name ChunkManager
extends Node

## Deterministic seed-based 16x16-tile chunk streaming manager for Tidewood M1.
## Generates endless coastal chunks outward from camp, syncs dynamic tide water levels,
## exposes ADD-04 Low-Tide discoveries, and persists ONLY modified chunks in SaveManager.

const CHUNK_TILES: int = 16
const TILE_PX: int = 16
const CHUNK_PX: int = CHUNK_TILES * TILE_PX

const STREAM_RADIUS_X: int = 2
const CAMP_HEARTH_TILE: Vector2i = Vector2i(20, 9)

# Resource node catalog (M1-01, skipping r0_c2 clipped trunk per AGENTS.md)
const RESOURCE_DEFS: Dictionary = {
	"driftwood": {"tex": "res://assets/art_sliced/props/m1_01/r1_c2.png", "item": "wood", "qty": 2, "hp": 1, "solid": false, "label": "Driftwood"},
	"berry_bush": {"tex": "res://assets/art_sliced/props/m1_01/r1_c1.png", "item": "berries", "qty": 3, "hp": 1, "solid": false, "label": "Berry Bush"},
	"pine": {"tex": "res://assets/art_sliced/props/m1_01/r0_c1.png", "item": "wood", "qty": 3, "hp": 2, "solid": true, "label": "Young Pine"},
	"iron_ore": {"tex": "res://assets/art_sliced/props/m1_01/r2_c0.png", "item": "ore", "qty": 2, "hp": 2, "solid": true, "label": "Iron Vein"},
	"copper_ore": {"tex": "res://assets/art_sliced/props/m1_01/r2_c1.png", "item": "ore", "qty": 2, "hp": 2, "solid": true, "label": "Copper Vein"},
	"boulder": {"tex": "res://assets/art_sliced/props/m1_01/r2_c4.png", "item": "stone", "qty": 3, "hp": 2, "solid": true, "label": "Mossy Boulder"},
	"salvage": {"tex": "res://assets/art_sliced/props/m1_01/r2_c3.png", "item": "salvage", "qty": 2, "hp": 1, "solid": false, "label": "Salvage Pile"},
}

# Low Tide discovery catalog (ADD-04)
const LOW_TIDE_LOOT_DEFS: Dictionary = {
	"sunken_crate": {
		"intact": "res://assets/art_sliced/props/add_04/r0_c0.png",
		"opened": "res://assets/art_sliced/props/add_04/r1_c0.png",
		"item": "salvage",
		"qty": 3,
		"label": "Sunken Crate",
	},
	"pearl_clam": {
		"intact": "res://assets/art_sliced/props/add_04/r0_c1.png",
		"opened": "res://assets/art_sliced/props/add_04/r1_c1.png",
		"item": "pearl",
		"qty": 1,
		"label": "Giant Pearl Clam",
	},
	"anchor_lockbox": {
		"intact": "res://assets/art_sliced/props/add_04/r0_c2.png",
		"opened": "res://assets/art_sliced/props/add_04/r1_c2.png",
		"item": "salvage",
		"qty": 4,
		"label": "Anchor Lockbox",
	},
	"tide_ore": {
		"intact": "res://assets/art_sliced/props/add_04/r0_c3.png",
		"opened": "res://assets/art_sliced/props/add_04/r1_c3.png",
		"item": "ore",
		"qty": 3,
		"label": "Glowing Tide-Ore",
	},
}

var world_seed: int = 4082026
var loaded_chunks: Dictionary = {}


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


static func generate_chunk_data(base_seed: int, cx: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash_chunk_seed(base_seed, cx)
	var is_camp_chunk: bool = (cx == 1)

	var resources: Array[Dictionary] = []
	var loot_nodes: Array[Dictionary] = []
	var wildlife: Array[Dictionary] = []
	var nature_loops: Array[Dictionary] = []

	var tile_start_x: int = cx * CHUNK_TILES

	# 1. Resource nodes (M1-01) in meadow & dry beach
	var res_keys: Array[String] = ["driftwood", "berry_bush", "pine", "iron_ore", "copper_ore", "boulder", "salvage"]
	var res_count: int = 4 if is_camp_chunk else 6
	for i in range(res_count):
		var tx: int = tile_start_x + rng.randi_range(1, CHUNK_TILES - 2)
		var rtype: String = res_keys[rng.randi_range(0, res_keys.size() - 1)]
		var ty: int = 13 if (rtype == "driftwood" or rtype == "salvage") else rng.randi_range(6, 11)
		# Keep camp hearth, lanterns, and stone stairs clear!
		if is_camp_chunk and tx >= 16 and tx <= 24 and ty >= 4 and ty <= 12:
			continue
		resources.append({
			"id": "res_%d_%d" % [cx, i],
			"type": rtype,
			"tile": Vector2i(tx, ty),
		})

	# 2. Low-Tide Beach Loot (ADD-04) sitting cleanly on wet sand belt (y=15..16)
	var loot_keys: Array[String] = ["sunken_crate", "pearl_clam", "anchor_lockbox", "tide_ore"]
	var loot_count: int = 2
	for i in range(loot_count):
		var lx: int = tile_start_x + (3 + i * 7 + rng.randi_range(-1, 1))
		var ltype: String = loot_keys[(abs(cx) * 2 + i + rng.randi_range(0, 1)) % loot_keys.size()]
		loot_nodes.append({
			"id": "loot_%d_%d" % [cx, i],
			"type": ltype,
			"tile": Vector2i(lx, 15),
		})

	# 3. Ambient wildlife (M1-07)
	var critter_types: Array[String] = ["seagull", "deer", "otter", "sand_crab"]
	for i in range(2):
		var wx: int = tile_start_x + rng.randi_range(2, CHUNK_TILES - 3)
		var wtype: String = critter_types[(abs(cx) + i * 2) % critter_types.size()]
		var wy: int = 18 if wtype == "otter" else (15 if wtype == "sand_crab" else (14 if wtype == "seagull" else 9))
		if is_camp_chunk and wx >= 18 and wx <= 22 and wy == 9:
			wx = 14
		wildlife.append({
			"id": "wild_%d_%d" % [cx, i],
			"type": wtype,
			"tile": Vector2i(wx, wy),
		})

	# 4. Swaying nature loops (M1-09)
	nature_loops.append({
		"type": "tide_pool",
		"tile": Vector2i(tile_start_x + 4 + rng.randi_range(0, 2), 14),
	})
	nature_loops.append({
		"type": "sway_pine",
		"tile": Vector2i(tile_start_x + 12 + rng.randi_range(-1, 1), 7),
	})
	var bush_tx: int = tile_start_x + 2 + rng.randi_range(0, 2)
	if is_camp_chunk and bush_tx >= 17 and bush_tx <= 23:
		bush_tx = 16
	nature_loops.append({
		"type": "rustle_bush",
		"tile": Vector2i(bush_tx, 10),
	})
	nature_loops.append({
		"type": "rock_waves",
		"tile": Vector2i(tile_start_x + 11 + rng.randi_range(-2, 2), 17),
	})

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
