extends Node

## SaveManager for Tidewood Milestone 2+.
## Tracks full backpack inventory (M2-03/M2-04), Storage Chest contents,
## world seed, placed base structures/floors/crops/fish traps, Well-Rested buff,
## and ONLY player-modified chunks.

signal inventory_changed
signal chunk_modified(chunk_key: String)
signal structures_changed

const SAVE_PATH: String = "user://tidewood_save.json"
const MAX_WAYSTONES: int = 5

var world_seed: int = 4082026
var inventory: Dictionary = {}
var modified_chunks: Dictionary = {}
var discovered_chunks: Dictionary = {}  # "cx,cy" -> true
var waystones: Dictionary = {}          # "tx,ty" -> { "name": String, "lit": bool }
var landmarks_found: Dictionary = {}    # id -> { "type": String, "tile": [x,y], "name": String }
var trader_bought_rare: Dictionary = {} # item_id -> bool
var coins: int = 45
var homestead_tier: int = 1 # 1=Hut, 2=Mossy Cottage, 3=Two-Story Lookout Homestead
var bosses_defeated: Dictionary = {} # "crimson_leviathan", "elder_treant", "abyssal_monarch"
var landmarks_restored: Dictionary = {} # "shrine", "shipwreck", "watchtower", "lighthouse"
var achievements: Dictionary = {} # 8 UI-11 medallion IDs
var bestiary_seen: Dictionary = {}
var victory_triggered: bool = false
var monsters_slain: int = 0
# Map "x,y" tile key -> Dictionary describing placed floor/structure/crop/trap
var placed_floors: Dictionary = {}      # "tx,ty" -> floor_id
var placed_structures: Dictionary = {}  # "tx,ty" -> { id, tier, hp, max_hp, stage, filled, items }
var player_hp: float = 100.0
var player_stamina: float = 100.0
var well_rested_hours: int = 0

signal coins_changed(new_coins: int)
signal map_updated
signal achievement_unlocked(ach_id: String, ach_name: String)
signal victory_achieved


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
		"log_raft": 0,
		"rowboat": 0,
		"raw_fish": 0,
		"grilled_fish": 0,
		"berry_stew": 0,
		"hearth_roast": 0,
		"stamina_tonic": 0,
		"healing_tonic": 0,
		"iron_ingot": 0,
		"rune_core": 0,
		"outfit_souwester": 1,
		"outfit_scout": 0,
		"outfit_trapper": 0,
		"outfit_rune": 0,
		"waystone_kit": 0,
	}


func reset_world_state(new_seed: int = 4082026) -> void:
	world_seed = new_seed
	_reset_inventory_dict()
	modified_chunks.clear()
	discovered_chunks.clear()
	waystones.clear()
	landmarks_found.clear()
	trader_bought_rare.clear()
	coins = 45
	homestead_tier = 1
	bosses_defeated.clear()
	landmarks_restored.clear()
	achievements.clear()
	bestiary_seen.clear()
	victory_triggered = false
	monsters_slain = 0
	placed_floors.clear()
	placed_structures.clear()
	player_hp = 100.0
	player_stamina = 100.0
	well_rested_hours = 0
	inventory_changed.emit()
	structures_changed.emit()
	coins_changed.emit(coins)
	map_updated.emit()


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
	var cy: int = int(floor(float(tile.y) / 16.0))
	var ck: String = "%d,%d" % [cx, cy]
	_ensure_chunk_entry(ck)
	chunk_modified.emit(ck)


# --- Coins, Discovery, Waystones (Cap 5) & Landmarks (Milestone 4) ---

func add_coins(amount: int) -> void:
	if amount <= 0:
		return
	coins += amount
	coins_changed.emit(coins)


func spend_coins(amount: int) -> bool:
	if amount <= 0:
		return true
	if coins < amount:
		return false
	coins -= amount
	coins_changed.emit(coins)
	return true


func mark_chunk_discovered(cx: int, cy: int) -> bool:
	var ck: String = "%d,%d" % [cx, cy]
	if discovered_chunks.has(ck):
		return false
	discovered_chunks[ck] = true
	map_updated.emit()
	return true


func is_chunk_discovered(cx: int, cy: int) -> bool:
	return discovered_chunks.has("%d,%d" % [cx, cy])


func get_discovered_chunk_count() -> int:
	return discovered_chunks.size()


func register_waystone(tile: Vector2i, label: String, lit: bool = true) -> bool:
	var k: String = tile_key(tile)
	if waystones.has(k):
		var cur: Dictionary = waystones[k] as Dictionary
		if lit and not bool(cur.get("lit", false)):
			cur["lit"] = true
			map_updated.emit()
		return true
	if waystones.size() >= MAX_WAYSTONES:
		return false
	waystones[k] = {"name": label, "lit": lit, "tile": [tile.x, tile.y]}
	map_updated.emit()
	return true


func light_waystone(tile: Vector2i) -> bool:
	var k: String = tile_key(tile)
	if not waystones.has(k):
		return false
	(waystones[k] as Dictionary)["lit"] = true
	map_updated.emit()
	return true


func is_waystone_lit(tile: Vector2i) -> bool:
	var k: String = tile_key(tile)
	if not waystones.has(k):
		return false
	return bool((waystones[k] as Dictionary).get("lit", false))


func get_waystones_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k_var in waystones.keys():
		var k: String = str(k_var)
		var d: Dictionary = waystones[k] as Dictionary
		var t: Vector2i = parse_tile_key(k)
		out.append({"key": k, "tile": t, "name": str(d.get("name", "Waystone")), "lit": bool(d.get("lit", false))})
	return out


func mark_landmark_found(landmark_id: String, landmark_type: String, tile: Vector2i, label: String) -> bool:
	if landmarks_found.has(landmark_id):
		return false
	landmarks_found[landmark_id] = {"type": landmark_type, "tile": [tile.x, tile.y], "name": label}
	map_updated.emit()
	return true


# --- Milestone 5 Endgame, Boss Trophies, Achievements & Victory ---

const ACHIEVEMENT_DEFS: Array[Dictionary] = [
	{"id": "hearthstone", "name": "Hearthstone", "desc": "Build & light your coastal sanctuary.", "icon": "res://assets/art_sliced/ui/ui_11/r0_c0.png"},
	{"id": "fortifier", "name": "Fortifier", "desc": "Enclose camp with walls & gate.", "icon": "res://assets/art_sliced/ui/ui_11/r0_c1.png"},
	{"id": "crimson_slayer", "name": "Crimson Slayer", "desc": "Defeat the Reef Leviathan.", "icon": "res://assets/art_sliced/ui/ui_11/r0_c2.png"},
	{"id": "treant_conqueror", "name": "Treant Conqueror", "desc": "Defeat Elder Redwood Treant.", "icon": "res://assets/art_sliced/ui/ui_11/r0_c3.png"},
	{"id": "abyssal_victor", "name": "Abyssal Victor", "desc": "Defeat Abyssal Crystal Monarch.", "icon": "res://assets/art_sliced/ui/ui_11/r1_c0.png"},
	{"id": "pack_leader", "name": "Pack Leader", "desc": "Bond & care for Ollie, Fenn & Chubby.", "icon": "res://assets/art_sliced/ui/ui_11/r1_c1.png"},
	{"id": "sea_voyager", "name": "Sea Voyager", "desc": "Craft a raft/boat or restore shipwreck.", "icon": "res://assets/art_sliced/ui/ui_11/r1_c2.png"},
	{"id": "master_artisan", "name": "Master Artisan", "desc": "Upgrade Homestead or light Lighthouse.", "icon": "res://assets/art_sliced/ui/ui_11/r1_c3.png"},
]


func record_boss_defeat(boss_id: String) -> void:
	bosses_defeated[boss_id] = true
	bestiary_seen[boss_id] = true
	match boss_id:
		"crimson_leviathan":
			unlock_achievement("crimson_slayer")
		"elder_treant":
			unlock_achievement("treant_conqueror")
		"abyssal_monarch":
			unlock_achievement("abyssal_victor")
	check_victory_condition()


func restore_landmark(lid: String) -> bool:
	if landmarks_restored.has(lid):
		return false
	landmarks_restored[lid] = true
	if lid == "shipwreck":
		unlock_achievement("sea_voyager")
	elif lid == "lighthouse":
		unlock_achievement("master_artisan")
	check_victory_condition()
	return true


func upgrade_homestead() -> int:
	if homestead_tier < 3:
		homestead_tier += 1
		if homestead_tier >= 3:
			unlock_achievement("master_artisan")
	return homestead_tier


func unlock_achievement(ach_id: String) -> bool:
	if achievements.has(ach_id):
		return false
	achievements[ach_id] = true
	var nm: String = ach_id.capitalize()
	for d in ACHIEVEMENT_DEFS:
		if str(d["id"]) == ach_id:
			nm = str(d["name"])
			break
	achievement_unlocked.emit(ach_id, nm)
	return true


func check_victory_condition() -> bool:
	if victory_triggered:
		return false
	var all_bosses: bool = bool(bosses_defeated.get("crimson_leviathan", false)) and bool(bosses_defeated.get("elder_treant", false)) and bool(bosses_defeated.get("abyssal_monarch", false))
	var lighthouse_lit: bool = bool(landmarks_restored.get("lighthouse", false))
	if all_bosses or lighthouse_lit:
		victory_triggered = true
		victory_achieved.emit()
		return true
	return false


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
		"discovered_chunks": discovered_chunks,
		"waystones": waystones,
		"landmarks_found": landmarks_found,
		"trader_bought_rare": trader_bought_rare,
		"coins": coins,
		"homestead_tier": homestead_tier,
		"bosses_defeated": bosses_defeated,
		"landmarks_restored": landmarks_restored,
		"achievements": achievements,
		"bestiary_seen": bestiary_seen,
		"victory_triggered": victory_triggered,
		"monsters_slain": monsters_slain,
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
	if typeof(data.get("discovered_chunks")) == TYPE_DICTIONARY:
		discovered_chunks = (data["discovered_chunks"] as Dictionary).duplicate(true)
	if typeof(data.get("waystones")) == TYPE_DICTIONARY:
		waystones = (data["waystones"] as Dictionary).duplicate(true)
	if typeof(data.get("landmarks_found")) == TYPE_DICTIONARY:
		landmarks_found = (data["landmarks_found"] as Dictionary).duplicate(true)
	if typeof(data.get("trader_bought_rare")) == TYPE_DICTIONARY:
		trader_bought_rare = (data["trader_bought_rare"] as Dictionary).duplicate(true)
	coins = int(data.get("coins", 45))
	homestead_tier = clampi(int(data.get("homestead_tier", 1)), 1, 3)
	if typeof(data.get("bosses_defeated")) == TYPE_DICTIONARY:
		bosses_defeated = (data["bosses_defeated"] as Dictionary).duplicate(true)
	if typeof(data.get("landmarks_restored")) == TYPE_DICTIONARY:
		landmarks_restored = (data["landmarks_restored"] as Dictionary).duplicate(true)
	if typeof(data.get("achievements")) == TYPE_DICTIONARY:
		achievements = (data["achievements"] as Dictionary).duplicate(true)
	if typeof(data.get("bestiary_seen")) == TYPE_DICTIONARY:
		bestiary_seen = (data["bestiary_seen"] as Dictionary).duplicate(true)
	victory_triggered = bool(data.get("victory_triggered", false))
	monsters_slain = int(data.get("monsters_slain", 0))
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
