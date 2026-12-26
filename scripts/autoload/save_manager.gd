extends Node

## SaveManager for Tidewood Milestone 1+.
## Tracks inventory pickups, world seed, and ONLY player-modified chunks
## so endless chunk streaming stays lightweight on budget Android devices.

signal inventory_changed
signal chunk_modified(chunk_key: String)

const SAVE_PATH: String = "user://tidewood_save.json"

var world_seed: int = 4082026
var inventory: Dictionary = {
	"wood": 0,
	"stone": 0,
	"berries": 0,
	"ore": 0,
	"pearl": 0,
	"salvage": 0,
}
var modified_chunks: Dictionary = {}


func reset_world_state(new_seed: int = 4082026) -> void:
	world_seed = new_seed
	inventory = {
		"wood": 0,
		"stone": 0,
		"berries": 0,
		"ore": 0,
		"pearl": 0,
		"salvage": 0,
	}
	modified_chunks.clear()
	inventory_changed.emit()


func add_item(item_id: String, qty: int = 1) -> void:
	if qty <= 0:
		return
	var current: int = int(inventory.get(item_id, 0))
	inventory[item_id] = current + qty
	inventory_changed.emit()


func get_item_count(item_id: String) -> int:
	return int(inventory.get(item_id, 0))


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
	if typeof(data.get("inventory")) == TYPE_DICTIONARY:
		inventory = (data["inventory"] as Dictionary).duplicate()
	if typeof(data.get("modified_chunks")) == TYPE_DICTIONARY:
		modified_chunks = (data["modified_chunks"] as Dictionary).duplicate(true)
	TimeManager.jump_to(int(data.get("day", 1)), float(data.get("hour", 10.5)), false)
	inventory_changed.emit()
	return true


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
