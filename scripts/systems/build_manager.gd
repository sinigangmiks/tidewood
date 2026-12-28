class_name BuildManager
extends RefCounted

## Base-building catalog, orthogonal auto-tiling for 4-tier M2-01 walls & Smart Gates,
## ADD-02 placement ghost validation & crack damage overlays, interior floors,
## Milestone 3 automated Defenses (using canonical M3-09B rolling spike drum!),
## and wall damage / repair helpers.

const CATEGORIES: Array[String] = [
	"Walls & Gates",
	"Floors",
	"Stations",
	"Defenses",
	"Farming & Traps",
	"Comfort Decor",
]

# v1.1.0 sleek 4-pill mobile Build Mode categories
const MOBILE_CATEGORIES: Array[String] = ["Build", "Farm", "Defense", "Remove"]

const GHOST_VALID: String = "res://assets/art_sliced/base/add_02/r2_c0.png"
const GHOST_BLOCKED: String = "res://assets/art_sliced/base/add_02/r2_c2.png"
const GHOST_UPGRADE: String = "res://assets/art_sliced/base/add_02/r2_c3.png"

const WALL_TIER_NAMES: Array[String] = ["Driftwood", "Redwood", "Stone", "Rune-Stone"]
const WALL_TIER_MAX_HP: Array[float] = [60.0, 110.0, 180.0, 280.0]
const WALL_UPGRADE_COSTS: Array[Dictionary] = [
	{"driftwood": 2},
	{"redwood_log": 2},
	{"stone": 3},
	{"stone": 2, "rune_core": 1},
]

const FLOOR_TEXTURES: Dictionary = {
	"floor_redwood": "res://assets/art_sliced/base/add_02/r0_c0.png",
	"floor_driftwood": "res://assets/art_sliced/base/add_02/r0_c1.png",
	"floor_cobble": "res://assets/art_sliced/base/add_02/r0_c2.png",
	"floor_reed": "res://assets/art_sliced/base/add_02/r0_c3.png",
}

const BUILD_ITEMS: Array[Dictionary] = [
	# Walls & Gates (M2-01 + v1.4.0 diagonal palisades & modular gatehouse)
	{"id": "wall", "cat": "Walls & Gates", "name": "Wall", "icon": "res://assets/art_sliced/base/m2_01/r0_c0.png", "kind": "wall", "cost": {"driftwood": 2}},
	{"id": "smart_gate", "cat": "Walls & Gates", "name": "Gate", "icon": "res://assets/art_sliced/base/m2_01/r0_c3.png", "kind": "gate", "cost": {"driftwood": 3}},
	{"id": "wall_palisade_diag_nw", "cat": "Walls & Gates", "name": "Diag NW", "icon": "res://assets/art_sliced/v140/diag_cliffs_wf/wall_palisade_diag_nw.png", "kind": "wall_diag", "solid": true, "cost": {"driftwood": 2}},
	{"id": "wall_palisade_diag_ne", "cat": "Walls & Gates", "name": "Diag NE", "icon": "res://assets/art_sliced/v140/diag_cliffs_wf/wall_palisade_diag_ne.png", "kind": "wall_diag", "solid": true, "cost": {"driftwood": 2}},
	{"id": "gatehouse", "cat": "Walls & Gates", "name": "Gatehouse", "icon": "res://assets/art_sliced/v140/diag_cliffs_wf/gatehouse_curved_full.png", "kind": "gatehouse", "solid": true, "cost": {"redwood_log": 4, "stone": 2}},
	# Floors (ADD-02 row 0)
	{"id": "floor_redwood", "cat": "Floors", "name": "Plank", "icon": "res://assets/art_sliced/base/add_02/r0_c0.png", "kind": "floor", "cost": {"redwood_log": 1}},
	{"id": "floor_driftwood", "cat": "Floors", "name": "Drift Flr", "icon": "res://assets/art_sliced/base/add_02/r0_c1.png", "kind": "floor", "cost": {"driftwood": 1}},
	{"id": "floor_cobble", "cat": "Floors", "name": "Cobble", "icon": "res://assets/art_sliced/base/add_02/r0_c2.png", "kind": "floor", "cost": {"stone": 1}},
	{"id": "floor_reed", "cat": "Floors", "name": "Reed Mat", "icon": "res://assets/art_sliced/base/add_02/r0_c3.png", "kind": "floor", "cost": {"flax_reeds": 1}},
	# Stations (M2-02, M2-05, M2-09)
	{"id": "workbench", "cat": "Stations", "name": "Bench", "icon": "res://assets/art_sliced/base/m2_02/r0_c0.png", "kind": "station", "solid": true, "cost": {"driftwood": 3}},
	{"id": "chest", "cat": "Stations", "name": "Chest", "icon": "res://assets/art_sliced/base/m2_02/r0_c1.png", "kind": "station", "solid": true, "cost": {"driftwood": 3}},
	{"id": "shelter", "cat": "Stations", "name": "Canopy", "icon": "res://assets/art_sliced/base/m2_02/r1_c0.png", "kind": "decor", "solid": false, "cost": {"driftwood": 4, "flax_reeds": 2}},
	{"id": "furnace", "cat": "Stations", "name": "Furnace", "icon": "res://assets/art_sliced/base/m2_05/r0_c0.png", "kind": "station_anim", "solid": true, "row": 0, "sheet": "m2_05", "cost": {"stone": 4}},
	{"id": "cooking_pot", "cat": "Stations", "name": "Pot", "icon": "res://assets/art_sliced/base/m2_05/r1_c0.png", "kind": "station_anim", "solid": true, "row": 1, "sheet": "m2_05", "cost": {"stone": 2, "driftwood": 2}},
	{"id": "alchemy_table", "cat": "Stations", "name": "Alchemy", "icon": "res://assets/art_sliced/base/m2_05/r2_c0.png", "kind": "station_anim", "solid": true, "row": 2, "c0": 0, "frames": 2, "sheet": "m2_05", "cost": {"redwood_log": 2, "stone": 2}},
	{"id": "rune_anvil", "cat": "Stations", "name": "Anvil", "icon": "res://assets/art_sliced/base/m2_05/r2_c2.png", "kind": "station_anim", "solid": true, "row": 2, "c0": 2, "frames": 2, "sheet": "m2_05", "cost": {"stone": 3, "iron_ingot": 1}},
	{"id": "fish_smoker", "cat": "Stations", "name": "Smoker", "icon": "res://assets/art_sliced/base/m2_09/r0_c0.png", "kind": "camp_anim", "solid": true, "row": 0, "sheet": "m2_09", "cost": {"driftwood": 3, "stone": 1}},
	{"id": "camp_banner", "cat": "Stations", "name": "Banner", "icon": "res://assets/art_sliced/base/m2_09/r1_c0.png", "kind": "camp_anim", "solid": false, "row": 1, "sheet": "m2_09", "cost": {"driftwood": 2, "flax_reeds": 2}},
	{"id": "rain_barrel", "cat": "Stations", "name": "Barrel", "icon": "res://assets/art_sliced/base/m2_09/r2_c0.png", "kind": "camp_anim", "solid": true, "row": 2, "sheet": "m2_09", "cost": {"redwood_log": 2}},
	{"id": "windmill", "cat": "Stations", "name": "Mill", "icon": "res://assets/art_sliced/base/m2_09/r3_c0.png", "kind": "camp_anim", "solid": true, "row": 3, "sheet": "m2_09", "cost": {"redwood_log": 3, "flax_reeds": 2}},
	{"id": "waystone", "cat": "Stations", "name": "Waystone", "icon": "res://assets/art_sliced/vfx/m4_09/r0_c2.png", "kind": "waystone", "solid": true, "cost": {"stone": 4, "sea_crystal": 1}},
	# Defenses (M3-03, M3-06, M3-07, M3-08, canonical M3-09B)
	{"id": "spike_barrier", "cat": "Defenses", "name": "Spikes", "icon": "res://assets/art_sliced/base/m3_03/r0_c2.png", "kind": "defense", "solid": false, "cost": {"driftwood": 3}},
	{"id": "saw_trap", "cat": "Defenses", "name": "Saw", "icon": "res://assets/art_sliced/vfx/m3_06/r0_c0.png", "kind": "defense", "solid": false, "cost": {"driftwood": 2, "iron_ore": 2}},
	{"id": "rolling_drum", "cat": "Defenses", "name": "Drum", "icon": "res://assets/art_sliced/base/m3_09b/r0_c0.png", "kind": "defense", "solid": false, "cost": {"redwood_log": 2, "iron_ore": 2}},
	{"id": "rune_post", "cat": "Defenses", "name": "Rune", "icon": "res://assets/art_sliced/vfx/m3_06/r2_c0.png", "kind": "defense", "solid": true, "cost": {"stone": 2, "sea_crystal": 1}},
	{"id": "ember_brazier", "cat": "Defenses", "name": "Brazier", "icon": "res://assets/art_sliced/vfx/m3_06/r2_c2.png", "kind": "defense", "solid": true, "cost": {"stone": 2, "driftwood": 2}},
	{"id": "mist_totem", "cat": "Defenses", "name": "Mist", "icon": "res://assets/art_sliced/vfx/m3_06/r1_c0.png", "kind": "defense", "solid": true, "cost": {"stone": 2, "pearl_shell": 1}},
	{"id": "storm_totem", "cat": "Defenses", "name": "Storm", "icon": "res://assets/art_sliced/vfx/m3_06/r1_c2.png", "kind": "defense", "solid": true, "cost": {"stone": 3, "sea_crystal": 1}},
	{"id": "ballista", "cat": "Defenses", "name": "Ballista", "icon": "res://assets/art_sliced/base/m3_08/r0_c0.png", "kind": "defense", "solid": true, "cost": {"redwood_log": 3, "iron_ore": 2}},
	{"id": "catapult", "cat": "Defenses", "name": "Catapult", "icon": "res://assets/art_sliced/base/m3_08/r2_c0.png", "kind": "defense", "solid": true, "cost": {"redwood_log": 4, "stone": 3}},
	{"id": "tower_watch_round", "cat": "Defenses", "name": "Tower", "icon": "res://assets/art_sliced/v140/diag_cliffs_wf/tower_watch_round.png", "kind": "watchtower", "solid": true, "cost": {"redwood_log": 4, "stone": 3}},
	# Farming & Traps (M2-08, M2-02B canonical)
	{"id": "crop_berry", "cat": "Farming & Traps", "name": "Berries", "icon": "res://assets/art_sliced/base/m2_08/r0_c3.png", "kind": "crop", "row": 0, "yield_item": "berries", "yield_qty": 3, "cost": {"berries": 1}},
	{"id": "crop_tuber", "cat": "Farming & Traps", "name": "Tubers", "icon": "res://assets/art_sliced/base/m2_08/r1_c3.png", "kind": "crop", "row": 1, "yield_item": "tubers", "yield_qty": 3, "cost": {"driftwood": 1}},
	{"id": "crop_flax", "cat": "Farming & Traps", "name": "Flax", "icon": "res://assets/art_sliced/base/m2_08/r2_c3.png", "kind": "crop", "row": 2, "yield_item": "flax_reeds", "yield_qty": 3, "cost": {"driftwood": 1}},
	{"id": "crop_kelp", "cat": "Farming & Traps", "name": "Kelp", "icon": "res://assets/art_sliced/base/m2_08/r3_c3.png", "kind": "crop", "row": 3, "yield_item": "moon_kelp", "yield_qty": 2, "cost": {"berries": 1}},
	{"id": "fish_trap", "cat": "Farming & Traps", "name": "Fish Trap", "icon": "res://assets/art_sliced/base/m2_02b/r0_c1.png", "kind": "fish_trap", "solid": false, "cost": {"driftwood": 2, "flax_reeds": 1}},
	# Comfort Decor (M2-02B canonical bed + ADD-03)
	{"id": "bed", "cat": "Comfort Decor", "name": "Bed", "icon": "res://assets/art_sliced/base/m2_02b/r0_c0.png", "kind": "decor", "solid": true, "cost": {"redwood_log": 2, "flax_reeds": 2}},
	{"id": "rug", "cat": "Comfort Decor", "name": "Rug", "icon": "res://assets/art_sliced/base/add_03/r0_c0.png", "kind": "decor_flat", "solid": false, "cost": {"flax_reeds": 2}},
	{"id": "candle_table", "cat": "Comfort Decor", "name": "Candle", "icon": "res://assets/art_sliced/base/add_03/r0_c1.png", "kind": "decor", "solid": true, "cost": {"driftwood": 2}},
	{"id": "chair_l", "cat": "Comfort Decor", "name": "Chair L", "icon": "res://assets/art_sliced/base/add_03/r0_c2.png", "kind": "decor", "solid": true, "cost": {"driftwood": 1}},
	{"id": "chair_r", "cat": "Comfort Decor", "name": "Chair R", "icon": "res://assets/art_sliced/base/add_03/r0_c3.png", "kind": "decor", "solid": true, "cost": {"driftwood": 1}},
	{"id": "potion_shelf", "cat": "Comfort Decor", "name": "Shelf", "icon": "res://assets/art_sliced/base/add_03/r1_c0.png", "kind": "decor", "solid": true, "cost": {"redwood_log": 1, "driftwood": 1}},
	{"id": "antler_trophy", "cat": "Comfort Decor", "name": "Trophy", "icon": "res://assets/art_sliced/base/add_03/r1_c1.png", "kind": "decor", "solid": false, "cost": {"driftwood": 2}},
	{"id": "indoor_hearth", "cat": "Comfort Decor", "name": "Hearth", "icon": "res://assets/art_sliced/base/add_03/r1_c2.png", "kind": "decor", "solid": true, "cost": {"stone": 2, "driftwood": 1}},
	{"id": "ollie_bed", "cat": "Comfort Decor", "name": "Ollie", "icon": "res://assets/art_sliced/base/add_03/r2_c0.png", "kind": "decor_flat", "solid": false, "cost": {"flax_reeds": 2}},
	{"id": "fenn_bed", "cat": "Comfort Decor", "name": "Fenn", "icon": "res://assets/art_sliced/base/add_03/r2_c1.png", "kind": "decor_flat", "solid": false, "cost": {"flax_reeds": 2}},
	{"id": "chubby_bed", "cat": "Comfort Decor", "name": "Chubby", "icon": "res://assets/art_sliced/base/add_03/r2_c2.png", "kind": "decor_flat", "solid": false, "cost": {"driftwood": 1, "flax_reeds": 2}},
]


static func get_items_for_category(cat: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in BUILD_ITEMS:
		if str(item["cat"]) == cat:
			out.append(item)
	return out


static func get_items_for_mobile_category(mcat: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match mcat:
		"Farm":
			return get_items_for_category("Farming & Traps")
		"Defense":
			return get_items_for_category("Defenses")
		"Remove":
			return out
		_:
			for c in ["Walls & Gates", "Floors", "Stations", "Comfort Decor"]:
				out.append_array(get_items_for_category(c))
			return out


static func can_afford_item(item_id: String, center_tile: Vector2i, radius_tiles: int = 12) -> bool:
	var cost: Dictionary = get_cost_for_placement(item_id, 1)
	if cost.is_empty():
		return true
	return _can_afford(cost, center_tile, radius_tiles)


static func get_primary_cost_pip(item_id: String) -> Dictionary:
	var cost: Dictionary = get_cost_for_placement(item_id, 1)
	if cost.is_empty():
		return {"item": "driftwood", "qty": 0}
	var first_key: String = str(cost.keys()[0])
	return {"item": first_key, "qty": int(cost[first_key])}


static func find_def(item_id: String) -> Dictionary:
	for item in BUILD_ITEMS:
		if str(item["id"]) == item_id:
			return item
	return {}


static func compute_wall_piece(tile: Vector2i, structures: Dictionary) -> int:
	var n: bool = EnclosureChecker.is_enclosing_structure(_get_st(tile + Vector2i(0, -1), structures))
	var s: bool = EnclosureChecker.is_enclosing_structure(_get_st(tile + Vector2i(0, 1), structures))
	var e: bool = EnclosureChecker.is_enclosing_structure(_get_st(tile + Vector2i(1, 0), structures))
	var w: bool = EnclosureChecker.is_enclosing_structure(_get_st(tile + Vector2i(-1, 0), structures))
	var has_h: bool = e or w
	var has_v: bool = n or s
	if has_h and has_v:
		return 2
	if has_v:
		return 1
	return 0


static func get_wall_texture_path(is_gate: bool, tier: int, piece: int, gate_open: bool = false) -> String:
	var r: int = clampi(tier - 1, 0, 3)
	var col: int = (4 if gate_open else 3) if is_gate else clampi(piece, 0, 2)
	return "res://assets/art_sliced/base/m2_01/r%d_c%d.png" % [r, col]


static func get_damage_crack_path(is_stone: bool, hp: float, max_hp: float) -> String:
	if max_hp <= 0.0 or hp >= max_hp * 0.75:
		return ""
	if hp >= max_hp * 0.35:
		return "res://assets/art_sliced/base/add_02/%s.png" % ("r1_c2" if is_stone else "r1_c0")
	return "res://assets/art_sliced/base/add_02/%s.png" % ("r1_c3" if is_stone else "r1_c1")


static func _get_st(tile: Vector2i, structures: Dictionary) -> Dictionary:
	var k: String = SaveManager.tile_key(tile)
	return (structures[k] as Dictionary) if structures.has(k) else {}


static func damage_structure(tile: Vector2i, amount: float) -> Dictionary:
	var st: Dictionary = SaveManager.get_structure(tile)
	if st.is_empty():
		return {"ok": false, "destroyed": false, "hp": 0.0}
	var new_hp: float = maxf(0.0, float(st.get("hp", 60.0)) - maxf(0.0, amount))
	if new_hp <= 0.0:
		SaveManager.remove_structure(tile)
		return {"ok": true, "destroyed": true, "hp": 0.0}
	st["hp"] = new_hp
	SaveManager.set_structure(tile, st)
	return {"ok": true, "destroyed": false, "hp": new_hp}


static func repair_structure(tile: Vector2i, heal_amount: float = 40.0) -> Dictionary:
	var st: Dictionary = SaveManager.get_structure(tile)
	if st.is_empty():
		return {"ok": false, "repaired": 0.0}
	var cur_hp: float = float(st.get("hp", 60.0))
	var max_hp: float = float(st.get("max_hp", 60.0))
	if cur_hp >= max_hp:
		return {"ok": false, "repaired": 0.0}
	var next_hp: float = minf(max_hp, cur_hp + heal_amount)
	st["hp"] = next_hp
	SaveManager.set_structure(tile, st)
	return {"ok": true, "repaired": next_hp - cur_hp, "hp": next_hp}


static func check_placement(item_id: String, tile: Vector2i, structures: Dictionary, floors: Dictionary, surf_row: int, hearth_tile: Vector2i) -> Dictionary:
	var def: Dictionary = find_def(item_id)
	if def.is_empty():
		return {"state": "blocked", "reason": "Unknown piece", "ghost_tex": GHOST_BLOCKED, "target_tier": 1}

	if tile == hearth_tile:
		return {"state": "blocked", "reason": "Hearth tile reserved", "ghost_tex": GHOST_BLOCKED, "target_tier": 1}

	var kind: String = str(def["kind"])
	if kind == "fish_trap":
		var in_shallow: bool = (tile.y >= surf_row and tile.y <= surf_row + 2)
		if not in_shallow:
			return {"state": "blocked", "reason": "Place in shallow surf", "ghost_tex": GHOST_BLOCKED, "target_tier": 1}
		if structures.has(SaveManager.tile_key(tile)):
			return {"state": "blocked", "reason": "Occupied", "ghost_tex": GHOST_BLOCKED, "target_tier": 1}
		return {"state": "valid", "reason": "Valid surf trap", "ghost_tex": GHOST_VALID, "target_tier": 1}

	if tile.y >= surf_row:
		return {"state": "blocked", "reason": "Must place on dry ground", "ghost_tex": GHOST_BLOCKED, "target_tier": 1}

	if kind == "waystone" and SaveManager.waystones.size() >= SaveManager.MAX_WAYSTONES and not SaveManager.waystones.has(SaveManager.tile_key(tile)):
		return {"state": "blocked", "reason": "Waystone cap reached (5 max)", "ghost_tex": GHOST_BLOCKED, "target_tier": 1}

	if kind == "floor":
		var cur_floor: String = str(floors.get(SaveManager.tile_key(tile), ""))
		if cur_floor == item_id:
			return {"state": "blocked", "reason": "Floor already placed", "ghost_tex": GHOST_BLOCKED, "target_tier": 1}
		return {"state": "valid", "reason": "Place floor", "ghost_tex": GHOST_VALID, "target_tier": 1}

	var existing: Dictionary = _get_st(tile, structures)
	if not existing.is_empty():
		if (kind == "wall" or kind == "gate") and str(existing.get("id", "")) == item_id:
			var cur_tier: int = int(existing.get("tier", 1))
			if cur_tier < 4:
				return {
					"state": "upgrade",
					"reason": "Upgrade to %s" % WALL_TIER_NAMES[cur_tier],
					"ghost_tex": GHOST_UPGRADE,
					"target_tier": cur_tier + 1,
				}
		return {"state": "blocked", "reason": "Tile occupied", "ghost_tex": GHOST_BLOCKED, "target_tier": 1}

	return {"state": "valid", "reason": "Place %s" % str(def["name"]), "ghost_tex": GHOST_VALID, "target_tier": 1}


static func get_cost_for_placement(item_id: String, target_tier: int = 1) -> Dictionary:
	var def: Dictionary = find_def(item_id)
	if def.is_empty():
		return {}
	if (str(def["kind"]) == "wall" or str(def["kind"]) == "gate") and target_tier >= 2 and target_tier <= 4:
		return WALL_UPGRADE_COSTS[target_tier - 1]
	return def.get("cost", {}) as Dictionary


static func _can_afford(cost: Dictionary, center_tile: Vector2i, radius_tiles: int = 12) -> bool:
	for k_var in cost.keys():
		var iid: String = str(k_var)
		if SaveManager.get_total_item_count_with_chests(iid, center_tile, radius_tiles) < int(cost[iid]):
			return false
	return true


static func place_or_upgrade(item_id: String, tile: Vector2i, surf_row: int, hearth_tile: Vector2i, center_tile: Vector2i, check_cost: bool = true) -> Dictionary:
	var check: Dictionary = check_placement(item_id, tile, SaveManager.placed_structures, SaveManager.placed_floors, surf_row, hearth_tile)
	var state: String = str(check["state"])
	if state == "blocked":
		return {"ok": false, "reason": str(check["reason"])}

	var target_tier: int = int(check["target_tier"])
	var cost: Dictionary = get_cost_for_placement(item_id, target_tier)
	if check_cost and not _can_afford(cost, center_tile):
		return {"ok": false, "reason": "Missing materials."}

	if check_cost:
		for k_var in cost.keys():
			var iid: String = str(k_var)
			SaveManager.consume_with_chests(iid, int(cost[iid]), center_tile)

	var def: Dictionary = find_def(item_id)
	var kind: String = str(def["kind"])
	if kind == "floor":
		SaveManager.set_floor(tile, item_id)
		return {"ok": true, "action": "floor", "item": item_id}

	var max_hp: float = WALL_TIER_MAX_HP[clampi(target_tier - 1, 0, 3)] if (kind == "wall" or kind == "gate") else 80.0
	var entry: Dictionary = {
		"id": item_id,
		"tier": target_tier,
		"hp": max_hp,
		"max_hp": max_hp,
		"stage": 0,
		"hours_grown": 0,
		"filled": false,
		"items": {},
	}
	if state == "upgrade":
		var existing: Dictionary = SaveManager.get_structure(tile)
		entry["items"] = existing.get("items", {})
	if kind == "waystone":
		SaveManager.register_waystone(tile, "Outpost Waystone", true)
	SaveManager.set_structure(tile, entry)
	return {"ok": true, "action": state, "item": item_id, "tier": target_tier}


static func demolish(tile: Vector2i) -> Dictionary:
	var st: Dictionary = SaveManager.get_structure(tile)
	if not st.is_empty():
		var sid: String = str(st.get("id", ""))
		var def: Dictionary = find_def(sid)
		if sid == "waystone":
			SaveManager.waystones.erase(SaveManager.tile_key(tile))
			SaveManager.map_updated.emit()
		SaveManager.remove_structure(tile)
		if not def.is_empty():
			var cost: Dictionary = def.get("cost", {}) as Dictionary
			for k_var in cost.keys():
				var iid: String = str(k_var)
				var refund: int = maxi(1, int(ceil(float(cost[iid]) * 0.5)))
				SaveManager.add_item(iid, refund)
		return {"ok": true, "removed": sid}

	var fl: String = SaveManager.get_floor(tile)
	if not fl.is_empty():
		SaveManager.set_floor(tile, "")
		var fdef: Dictionary = find_def(fl)
		if not fdef.is_empty():
			var fcost: Dictionary = fdef.get("cost", {}) as Dictionary
			for k_var in fcost.keys():
				SaveManager.add_item(str(k_var), 1)
		return {"ok": true, "removed": fl}

	return {"ok": false, "reason": "Nothing to remove."}
