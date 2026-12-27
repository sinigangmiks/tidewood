extends Node

## SaveManager for Tidewood Milestone 2+.
## Tracks full backpack inventory (M2-03/M2-04), Storage Chest contents,
## world seed, placed base structures/floors/crops/fish traps, Well-Rested buff,
## and ONLY player-modified chunks.

signal inventory_changed
signal chunk_modified(chunk_key: String)
signal structures_changed

const SAVE_PATH: String = "user://tidewood_save.json"

var world_seed: int = 4082026
var inventory: Dictionary = {}
var modified_chunks: Dictionary = {}
# Map "x,y" tile key -> Dictionary describing placed floor/structure/crop/trap
var placed_floors: Dictionary = {}      # "tx,ty" -> floor_id
var placed_structures: Dictionary = {}  # "tx,ty" -> { id, tier, hp, max_hp, stage, filled, items }
var player_hp: float = 100.0
var player_stamina: float = 100.0
var well_rested_hours: int = 0


func _ready() -> void:
	_reset_inventory_dict()


func _reset_inventory_dict() -> void:
	inventory = {
		# M2-03 raw materials
		"driftwood": 0,
		"redwood_log": 0,
		"stone": 0,
		"iron_ore": 0,
		"pearl_shell": 0,
		"brass_gear": 0,
		"sea_crystal": 0,
		"flax_reeds": 0,
		"berries": 0,
		"tubers": 0,
		"moon_kelp": 0,
		"resin": 0,
		# M2-04 crafted items/food/gear
		"hatchet": 0,
		"pickaxe": 0,
		"iron_sword": 0,
		"mallet": 0,
		"lantern": 0,
		"boots": 0,
		"raw_fish": 0,
		"grilled_fish": 0,
		"berry_stew": 0,
		"hearth_roast": 0,
		"stamina_tonic": 0,
		"healing_tonic": 0,
		"iron_ingot": 0,
		"rune_core": 0,
	}


func reset_world_state(new_seed: int = 4082026) -> void:
	world_seed = new_seed
	_reset_inventory_dict()
	modified_chunks.clear()
	placed_floors.clear()
	placed_structures.clear()
	player_hp = 100.0
	player_stamina = 100.0
	well_rested_hours = 0
	inventory_changed.emit()
	structures_changed.emit()


static func tile_key(tile: Vector2i) -> String:
	return "%d,%d" % [tile.x, tile.y]


static func parse_tile_key(k: String) -> Vector2i:
	var parts: PackedStringArray = k.split(",")
	if parts.size() != 2:
		return Vector2i.ZERO
	return Vector2i(parts[0].to_int(), parts[1].to_int())


func add_item(item_id: String, qty: int = 1) -> void:
	if qty <= 0:
		return
	var current: int = int(inventory.get(item_id, 0))
	inventory[item_id] = current + qty
	inventory_changed.emit()


func consume_item(item_id: String, qty: int = 1) -> bool:
	if qty <= 0:
		return true
	var cur: int = int(inventory.get(item_id, 0))
	if cur < qty:
		return false
	inventory[item_id] = cur - qty
	inventory_changed.emit()
	return true


func get_item_count(item_id: String) -> int:
	return int(inventory.get(item_id, 0))


# --- Storage Chest Helpers (for Campfire Chest Pull!) ---

func get_total_item_count_with_chests(item_id: String, center_tile: Vector2i, radius_tiles: int = 12) -> int:
	var total: int = get_item_count(item_id)
	for k_var in placed_structures.keys():
		var k: String = str(k_var)
		var st: Dictionary = placed_structures[k] as Dictionary
		if str(st.get("id", "")) != "chest":
			continue
		var ct: Vector2i = parse_tile_key(k)
		if ct.distance_to(center_tile) <= float(radius_tiles):
			var items: Dictionary = st.get("items", {}) as Dictionary
			total += int(items.get(item_id, 0))
	return total


func add_item_to_chest(chest_tile: Vector2i, item_id: String, qty: int) -> bool:
	var k: String = tile_key(chest_tile)
	if not placed_structures.has(k):
		return false
	var st: Dictionary = placed_structures[k] as Dictionary
	if str(st.get("id", "")) != "chest":
		return false
	if not st.has("items"):
		st["items"] = {}
	var items: Dictionary = st["items"] as Dictionary
	items[item_id] = int(items.get(item_id, 0)) + qty
	inventory_changed.emit()
	return true


func consume_with_chests(item_id: String, qty: int, center_tile: Vector2i, radius_tiles: int = 12) -> bool:
	if get_total_item_count_with_chests(item_id, center_tile, radius_tiles) < qty:
		return false
	var rem: int = qty
	# Pull from backpack first
	var in_bag: int = get_item_count(item_id)
	var take_bag: int = mini(rem, in_bag)
	if take_bag > 0:
		inventory[item_id] = in_bag - take_bag
		rem -= take_bag
	# Pull remainder from nearby Storage Chests
	if rem > 0:
		for k_var in placed_structures.keys():
			if rem <= 0:
				break
			var k: String = str(k_var)
			var st: Dictionary = placed_structures[k] as Dictionary
			if str(st.get("id", "")) != "chest":
				continue
			var ct: Vector2i = parse_tile_key(k)
			if ct.distance_to(center_tile) <= float(radius_tiles):
				var items: Dictionary = st.get("items", {}) as Dictionary
				var in_chest: int = int(items.get(item_id, 0))
				var take_c: int = mini(rem, in_chest)
				if take_c > 0:
					items[item_id] = in_chest - take_c
					rem -= take_c
	inventory_changed.emit()
	return true


# --- Structure & Floor Persistence ---

func set_floor(tile: Vector2i, floor_id: String) -> void:
	var k: String = tile_key(tile)
	if floor_id.is_empty():
		placed_floors.erase(k)
	else:
		placed_floors[k] = floor_id
	_mark_chunk_dirty_for_tile(tile)
	structures_changed.emit()


func get_floor(tile: Vector2i) -> String:
	return str(placed_floors.get(tile_key(tile), ""))


func set_structure(tile: Vector2i, data: Dictionary) -> void:
	var k: String = tile_key(tile)
	placed_structures[k] = data.duplicate(true)
	_mark_chunk_dirty_for_tile(tile)
	structures_changed.emit()


func remove_structure(tile: Vector2i) -> void:
	var k: String = tile_key(tile)
	if placed_structures.erase(k):
		_mark_chunk_dirty_for_tile(tile)
		structures_changed.emit()


func get_structure(tile: Vector2i) -> Dictionary:
	var k: String = tile_key(tile)
	if not placed_structures.has(k):
		return {}
	return placed_structures[k] as Dictionary


func has_structure(tile: Vector2i) -> bool:
	return placed_structures.has(tile_key(tile))


func _mark_chunk_dirty_for_tile(tile: Vector2i) -> void:
	var cx: int = int(floor(float(tile.x) / 16.0))
	var ck: String = "%d,0" % cx
	_ensure_chunk_entry(ck)
	chunk_modified.emit(ck)


func _ensure_chunk_entry(chunk_key: String) -> Dictionary:
	if not modified_chunks.has(chunk_key):
		modified_chunks[chunk_key] = {
			"removed_nodes": [],
			"harvested_loot": [],
		}
	return modified_chunks[chunk_key] as Dictionary


func record_removed_node(chunk_key: String, node_id: String) -> void:
	var entry: Dictionary = _ensure_chunk_entry(chunk_key)
	var removed: Array = entry["removed_nodes"] as Array
	if not removed.has(node_id):
		removed.append(node_id)
		chunk_modified.emit(chunk_key)


func is_node_removed(chunk_key: String, node_id: String) -> bool:
	if not modified_chunks.has(chunk_key):
		return false
	var entry: Dictionary = modified_chunks[chunk_key] as Dictionary
	var removed: Array = entry.get("removed_nodes", []) as Array
	return removed.has(node_id)


func record_harvested_loot(chunk_key: String, loot_id: String) -> void:
	var entry: Dictionary = _ensure_chunk_entry(chunk_key)
	var loot: Array = entry["harvested_loot"] as Array
	if not loot.has(loot_id):
		loot.append(loot_id)
		chunk_modified.emit(chunk_key)


func is_loot_harvested(chunk_key: String, loot_id: String) -> bool:
	if not modified_chunks.has(chunk_key):
		return false
	var entry: Dictionary = modified_chunks[chunk_key] as Dictionary
	var loot: Array = entry.get("harvested_loot", []) as Array
	return loot.has(loot_id)


func get_modified_chunk_count() -> int:
	return modified_chunks.size()


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	var payload: Dictionary = {
		"version": GameConfig.APP_VERSION,
		"world_seed": world_seed,
		"day": TimeManager.day,
		"hour": TimeManager.current_hour,
		"inventory": inventory,
		"modified_chunks": modified_chunks,
		"placed_floors": placed_floors,
		"placed_structures": placed_structures,
		"player_hp": player_hp,
		"player_stamina": player_stamina,
		"well_rested_hours": well_rested_hours,
	}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return true


func load_game() -> bool:
	if not has_save():
		return false
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var text: String = file.get_as_text()
	file.close()

	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = json.data as Dictionary
	world_seed = int(data.get("world_seed", 4082026))
	_reset_inventory_dict()
	if typeof(data.get("inventory")) == TYPE_DICTIONARY:
		var inv_loaded: Dictionary = data["inventory"] as Dictionary
		for k_var in inv_loaded.keys():
			inventory[str(k_var)] = int(inv_loaded[k_var])
	if typeof(data.get("modified_chunks")) == TYPE_DICTIONARY:
		modified_chunks = (data["modified_chunks"] as Dictionary).duplicate(true)
	if typeof(data.get("placed_floors")) == TYPE_DICTIONARY:
		placed_floors = (data["placed_floors"] as Dictionary).duplicate(true)
	if typeof(data.get("placed_structures")) == TYPE_DICTIONARY:
		placed_structures = (data["placed_structures"] as Dictionary).duplicate(true)
	player_hp = float(data.get("player_hp", 100.0))
	player_stamina = float(data.get("player_stamina", 100.0))
	well_rested_hours = int(data.get("well_rested_hours", 0))
	TimeManager.jump_to(int(data.get("day", 1)), float(data.get("hour", 10.5)), false)
	inventory_changed.emit()
	structures_changed.emit()
	return true


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
