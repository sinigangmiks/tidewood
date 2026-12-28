class_name RecipeCatalog
extends RefCounted

## 5-Pillar Crafting catalog, M2-03/M2-04 item metadata, consumable effects,
## and Storage Chest-pull crafting helpers for Tidewood Milestone 2.

const PILLARS: Array[String] = ["Tools", "Gear", "Cooking", "Alchemy", "Refine"]

const ITEM_INFO: Dictionary = {
	# M2-03 raw materials
	"driftwood": {"name": "Driftwood", "icon": "res://assets/art_sliced/items/m2_03/r0_c0.png", "kind": "raw"},
	"redwood_log": {"name": "Redwood Log", "icon": "res://assets/art_sliced/items/m2_03/r0_c1.png", "kind": "raw"},
	"stone": {"name": "Coastal Stone", "icon": "res://assets/art_sliced/items/m2_03/r0_c2.png", "kind": "raw"},
	"iron_ore": {"name": "Iron Ore", "icon": "res://assets/art_sliced/items/m2_03/r0_c3.png", "kind": "raw"},
	"pearl_shell": {"name": "Pearl Shell", "icon": "res://assets/art_sliced/items/m2_03/r1_c0.png", "kind": "raw"},
	"brass_gear": {"name": "Brass Gear", "icon": "res://assets/art_sliced/items/m2_03/r1_c1.png", "kind": "raw"},
	"sea_crystal": {"name": "Sea Crystal", "icon": "res://assets/art_sliced/items/m2_03/r1_c2.png", "kind": "raw"},
	"flax_reeds": {"name": "Flax Reeds", "icon": "res://assets/art_sliced/items/m2_03/r1_c3.png", "kind": "raw"},
	"berries": {"name": "Coastal Berries", "icon": "res://assets/art_sliced/items/m2_03/r3_c0.png", "kind": "food", "hp": 8.0, "stamina": 14.0},
	"tubers": {"name": "Salt Tubers", "icon": "res://assets/art_sliced/items/m2_03/r3_c1.png", "kind": "food", "hp": 6.0, "stamina": 18.0},
	"moon_kelp": {"name": "Moon-Kelp", "icon": "res://assets/art_sliced/items/m2_03/r2_c3.png", "kind": "raw"},
	"resin": {"name": "Pine Resin", "icon": "res://assets/art_sliced/items/m2_03/r3_c2.png", "kind": "raw"},
	# M2-04 crafted tools/gear/food/tonics/refined
	"hatchet": {"name": "Stone Hatchet", "icon": "res://assets/art_sliced/items/m2_04/r0_c0.png", "kind": "tool"},
	"pickaxe": {"name": "Stone Pickaxe", "icon": "res://assets/art_sliced/items/m2_04/r0_c1.png", "kind": "tool"},
	"iron_sword": {"name": "Iron Blade", "icon": "res://assets/art_sliced/items/m2_04/r0_c2.png", "kind": "tool"},
	"mallet": {"name": "Builder Mallet", "icon": "res://assets/art_sliced/items/m2_04/r0_c3.png", "kind": "tool"},
	"lantern": {"name": "Camp Lantern", "icon": "res://assets/art_sliced/items/m2_04/r1_c0.png", "kind": "gear"},
	"boots": {"name": "Coastal Boots", "icon": "res://assets/art_sliced/items/m2_04/r1_c1.png", "kind": "gear"},
	"raw_fish": {"name": "Silver Fish", "icon": "res://assets/art_sliced/items/m2_04/r2_c0.png", "kind": "food", "hp": 6.0, "stamina": 10.0},
	"grilled_fish": {"name": "Grilled Fish", "icon": "res://assets/art_sliced/items/m2_04/r2_c1.png", "kind": "food", "hp": 24.0, "stamina": 35.0},
	"berry_stew": {"name": "Berry Stew", "icon": "res://assets/art_sliced/items/m2_04/r2_c2.png", "kind": "food", "hp": 32.0, "stamina": 42.0},
	"hearth_roast": {"name": "Hearth Roast", "icon": "res://assets/art_sliced/items/m2_04/r2_c3.png", "kind": "food", "hp": 55.0, "stamina": 60.0},
	"stamina_tonic": {"name": "Stamina Tonic", "icon": "res://assets/art_sliced/items/m2_04/r3_c0.png", "kind": "tonic", "hp": 10.0, "stamina": 75.0},
	"healing_tonic": {"name": "Healing Tonic", "icon": "res://assets/art_sliced/items/m2_04/r3_c1.png", "kind": "tonic", "hp": 65.0, "stamina": 15.0},
	"iron_ingot": {"name": "Iron Ingot", "icon": "res://assets/art_sliced/items/m2_04/r3_c2.png", "kind": "refined"},
	"rune_core": {"name": "Rune Core", "icon": "res://assets/art_sliced/items/m2_04/r3_c3.png", "kind": "refined"},
	# M4 Maritime & Outfits
	"log_raft": {"name": "Log Raft", "icon": "res://assets/art_sliced/props/m1_02/r0_c0.png", "kind": "gear"},
	"rowboat": {"name": "Coastal Rowboat", "icon": "res://assets/art_sliced/props/m1_02/r0_c2.png", "kind": "gear"},
	"outfit_souwester": {"name": "Sou'wester Coat", "icon": "res://assets/art_sliced/characters/m0_18/r0_c0.png", "kind": "outfit", "outfit_idx": 0},
	"outfit_scout": {"name": "Scout Vest", "icon": "res://assets/art_sliced/characters/m0_18/r1_c0.png", "kind": "outfit", "outfit_idx": 1},
	"outfit_trapper": {"name": "Trapper Poncho", "icon": "res://assets/art_sliced/characters/m0_18/r2_c0.png", "kind": "outfit", "outfit_idx": 2},
	"outfit_rune": {"name": "Rune Mantle", "icon": "res://assets/art_sliced/characters/m0_18/r3_c0.png", "kind": "outfit", "outfit_idx": 3},
	"waystone_kit": {"name": "Waystone Kit", "icon": "res://assets/art_sliced/vfx/m4_09/r0_c2.png", "kind": "gear"},
	# M5-06 Endgame Legendary Weapons, Gear & Grand Feasts
	"coral_greatsword": {"name": "Coral Greatsword", "icon": "res://assets/art_sliced/items/m5_06/r0_c0.png", "kind": "tool"},
	"treant_staff": {"name": "Elder Treant Staff", "icon": "res://assets/art_sliced/items/m5_06/r0_c1.png", "kind": "tool"},
	"crystal_harpoon": {"name": "Crystal Harpoon", "icon": "res://assets/art_sliced/items/m5_06/r0_c2.png", "kind": "tool"},
	"storm_lantern": {"name": "Storm Lantern", "icon": "res://assets/art_sliced/items/m5_06/r0_c3.png", "kind": "gear"},
	"seafood_platter": {"name": "Grand Seafood Platter", "icon": "res://assets/art_sliced/items/m5_06/r1_c0.png", "kind": "food", "hp": 85.0, "stamina": 90.0},
	"berry_tart": {"name": "Golden Berry Tart", "icon": "res://assets/art_sliced/items/m5_06/r1_c1.png", "kind": "food", "hp": 55.0, "stamina": 85.0},
	"master_elixir": {"name": "Tidewood Elixir", "icon": "res://assets/art_sliced/items/m5_06/r1_c2.png", "kind": "tonic", "hp": 100.0, "stamina": 100.0},
}

const RAW_ORDER: Array[String] = [
	"driftwood", "redwood_log", "stone", "iron_ore",
	"pearl_shell", "brass_gear", "sea_crystal", "flax_reeds",
	"berries", "tubers", "moon_kelp", "resin",
]

const CRAFTED_ORDER: Array[String] = [
	"hatchet", "pickaxe", "iron_sword", "mallet",
	"lantern", "boots", "log_raft", "rowboat",
	"raw_fish", "grilled_fish", "berry_stew", "hearth_roast",
	"stamina_tonic", "healing_tonic", "iron_ingot", "rune_core",
	"outfit_souwester", "outfit_scout", "outfit_trapper", "outfit_rune",
	"coral_greatsword", "treant_staff", "crystal_harpoon", "storm_lantern",
	"seafood_platter", "berry_tart", "master_elixir",
]

const RECIPES: Array[Dictionary] = [
	# Pillar 1: Tools
	{"id": "hatchet", "pillar": "Tools", "station": "hand", "station_label": "Camp", "out": "hatchet", "qty": 1, "cost": {"driftwood": 2, "stone": 2}},
	{"id": "pickaxe", "pillar": "Tools", "station": "hand", "station_label": "Camp", "out": "pickaxe", "qty": 1, "cost": {"driftwood": 2, "stone": 3}},
	{"id": "mallet", "pillar": "Tools", "station": "hand", "station_label": "Camp", "out": "mallet", "qty": 1, "cost": {"redwood_log": 1, "driftwood": 2}},
	{"id": "iron_sword", "pillar": "Tools", "station": "workbench", "station_label": "Workbench", "out": "iron_sword", "qty": 1, "cost": {"redwood_log": 1, "iron_ingot": 2}},
	{"id": "coral_greatsword", "pillar": "Tools", "station": "rune_anvil", "station_label": "Rune Anvil", "out": "coral_greatsword", "qty": 1, "cost": {"iron_ingot": 2, "pearl_shell": 2, "sea_crystal": 2}},
	{"id": "treant_staff", "pillar": "Tools", "station": "rune_anvil", "station_label": "Rune Anvil", "out": "treant_staff", "qty": 1, "cost": {"redwood_log": 4, "resin": 2, "rune_core": 1}},
	{"id": "crystal_harpoon", "pillar": "Tools", "station": "rune_anvil", "station_label": "Rune Anvil", "out": "crystal_harpoon", "qty": 1, "cost": {"sea_crystal": 3, "iron_ingot": 2, "brass_gear": 1}},
	# Pillar 2: Gear & Maritime
	{"id": "lantern", "pillar": "Gear", "station": "workbench", "station_label": "Workbench", "out": "lantern", "qty": 1, "cost": {"driftwood": 2, "brass_gear": 1}},
	{"id": "boots", "pillar": "Gear", "station": "workbench", "station_label": "Workbench", "out": "boots", "qty": 1, "cost": {"flax_reeds": 3, "driftwood": 1}},
	{"id": "log_raft", "pillar": "Gear", "station": "hand", "station_label": "Camp", "out": "log_raft", "qty": 1, "cost": {"driftwood": 4, "flax_reeds": 2}},
	{"id": "rowboat", "pillar": "Gear", "station": "workbench", "station_label": "Workbench", "out": "rowboat", "qty": 1, "cost": {"redwood_log": 5, "iron_ore": 2, "flax_reeds": 2}},
	{"id": "outfit_scout", "pillar": "Gear", "station": "workbench", "station_label": "Workbench", "out": "outfit_scout", "qty": 1, "cost": {"flax_reeds": 4, "driftwood": 2}},
	{"id": "outfit_trapper", "pillar": "Gear", "station": "workbench", "station_label": "Workbench", "out": "outfit_trapper", "qty": 1, "cost": {"flax_reeds": 4, "redwood_log": 2, "resin": 1}},
	{"id": "outfit_rune", "pillar": "Gear", "station": "rune_anvil", "station_label": "Rune Anvil", "out": "outfit_rune", "qty": 1, "cost": {"sea_crystal": 2, "flax_reeds": 4, "rune_core": 1}},
	{"id": "storm_lantern", "pillar": "Gear", "station": "rune_anvil", "station_label": "Rune Anvil", "out": "storm_lantern", "qty": 1, "cost": {"brass_gear": 2, "sea_crystal": 2, "rune_core": 1}},
	# Pillar 3: Cooking
	{"id": "grilled_fish", "pillar": "Cooking", "station": "hand", "station_label": "Hearth", "out": "grilled_fish", "qty": 1, "cost": {"raw_fish": 1}},
	{"id": "berry_stew", "pillar": "Cooking", "station": "hand", "station_label": "Hearth", "out": "berry_stew", "qty": 1, "cost": {"berries": 3, "tubers": 1}},
	{"id": "hearth_roast", "pillar": "Cooking", "station": "cooking_pot", "station_label": "Cooking Pot", "out": "hearth_roast", "qty": 1, "cost": {"raw_fish": 1, "berries": 2, "tubers": 1}},
	{"id": "seafood_platter", "pillar": "Cooking", "station": "cooking_pot", "station_label": "Cooking Pot", "out": "seafood_platter", "qty": 1, "cost": {"raw_fish": 2, "pearl_shell": 1, "tubers": 1}},
	{"id": "berry_tart", "pillar": "Cooking", "station": "cooking_pot", "station_label": "Cooking Pot", "out": "berry_tart", "qty": 1, "cost": {"berries": 4, "flax_reeds": 1, "resin": 1}},
	# Pillar 4: Alchemy
	{"id": "stamina_tonic", "pillar": "Alchemy", "station": "alchemy_table", "station_label": "Alchemy Table", "out": "stamina_tonic", "qty": 1, "cost": {"berries": 2, "flax_reeds": 1}},
	{"id": "healing_tonic", "pillar": "Alchemy", "station": "alchemy_table", "station_label": "Alchemy Table", "out": "healing_tonic", "qty": 1, "cost": {"moon_kelp": 1, "berries": 2}},
	{"id": "master_elixir", "pillar": "Alchemy", "station": "alchemy_table", "station_label": "Alchemy Table", "out": "master_elixir", "qty": 1, "cost": {"moon_kelp": 2, "sea_crystal": 1, "berries": 2}},
	# Pillar 5: Refine / Rune
	{"id": "iron_ingot", "pillar": "Refine", "station": "furnace", "station_label": "Furnace", "out": "iron_ingot", "qty": 1, "cost": {"iron_ore": 2, "driftwood": 1}},
	{"id": "rune_core", "pillar": "Refine", "station": "rune_anvil", "station_label": "Rune Anvil", "out": "rune_core", "qty": 1, "cost": {"sea_crystal": 1, "iron_ingot": 1, "pearl_shell": 1}},
]


static func get_item_name(item_id: String) -> String:
	if ITEM_INFO.has(item_id):
		return str((ITEM_INFO[item_id] as Dictionary)["name"])
	return item_id.capitalize()


static func get_item_icon(item_id: String) -> String:
	if ITEM_INFO.has(item_id):
		return str((ITEM_INFO[item_id] as Dictionary)["icon"])
	return "res://assets/art_sliced/items/m2_03/r0_c0.png"


static func is_consumable(item_id: String) -> bool:
	if not ITEM_INFO.has(item_id):
		return false
	var info: Dictionary = ITEM_INFO[item_id] as Dictionary
	return info.has("hp") or info.has("stamina")


static func get_recipes_for_pillar(pillar: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in RECIPES:
		if str(r["pillar"]) == pillar:
			out.append(r)
	return out


static func find_recipe(recipe_id: String) -> Dictionary:
	for r in RECIPES:
		if str(r["id"]) == recipe_id:
			return r
	return {}


static func has_station_nearby(station_id: String, center_tile: Vector2i, radius_tiles: int = 12) -> bool:
	if station_id == "hand" or station_id.is_empty():
		return true
	for k_var in SaveManager.placed_structures.keys():
		var st: Dictionary = SaveManager.placed_structures[k_var] as Dictionary
		if str(st.get("id", "")) == station_id:
			var t: Vector2i = SaveManager.parse_tile_key(str(k_var))
			if t.distance_to(center_tile) <= float(radius_tiles):
				return true
	return false


static func can_craft(recipe: Dictionary, center_tile: Vector2i, radius_tiles: int = 12, require_station: bool = true) -> bool:
	if recipe.is_empty():
		return false
	if require_station:
		var station_id: String = str(recipe.get("station", "hand"))
		if not has_station_nearby(station_id, center_tile, radius_tiles):
			return false
	var cost: Dictionary = recipe.get("cost", {}) as Dictionary
	for item_var in cost.keys():
		var iid: String = str(item_var)
		var need: int = int(cost[iid])
		if SaveManager.get_total_item_count_with_chests(iid, center_tile, radius_tiles) < need:
			return false
	return true


static func craft(recipe_id: String, center_tile: Vector2i, radius_tiles: int = 12, require_station: bool = true) -> Dictionary:
	var recipe: Dictionary = find_recipe(recipe_id)
	if recipe.is_empty():
		return {"ok": false, "reason": "Unknown recipe."}
	if require_station and not has_station_nearby(str(recipe.get("station", "hand")), center_tile, radius_tiles):
		return {"ok": false, "reason": "Place a %s nearby." % str(recipe.get("station_label", "Station"))}
	if not can_craft(recipe, center_tile, radius_tiles, false):
		return {"ok": false, "reason": "Missing ingredients."}

	var cost: Dictionary = recipe.get("cost", {}) as Dictionary
	for item_var in cost.keys():
		var iid: String = str(item_var)
		SaveManager.consume_with_chests(iid, int(cost[iid]), center_tile, radius_tiles)

	var out_id: String = str(recipe["out"])
	var out_qty: int = int(recipe.get("qty", 1))
	SaveManager.add_item(out_id, out_qty)
	return {"ok": true, "item": out_id, "qty": out_qty}


static func use_consumable(item_id: String) -> Dictionary:
	if not is_consumable(item_id):
		return {"ok": false, "reason": "Cannot use that item."}
	if not SaveManager.consume_item(item_id, 1):
		return {"ok": false, "reason": "None left."}
	var info: Dictionary = ITEM_INFO[item_id] as Dictionary
	var hp_gain: float = float(info.get("hp", 0.0))
	var st_gain: float = float(info.get("stamina", 0.0))
	SaveManager.player_hp = clampf(SaveManager.player_hp + hp_gain, 0.0, 100.0)
	SaveManager.player_stamina = clampf(SaveManager.player_stamina + st_gain, 0.0, 100.0)
	return {"ok": true, "hp": hp_gain, "stamina": st_gain}
