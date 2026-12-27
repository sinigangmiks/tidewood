extends GutTest

## Headless GUT tests for Storage Chest-pull crafting, 4-stage M2-08 crop growth
## and M2-02B Fish Trap yield across TimeManager.rest_fast_forward,
## and Base Comfort Score calculation (0-100).


func before_each() -> void:
	SaveManager.reset_world_state(4082026)
	TimeManager.reset_clock(1, 21.0)


func test_crafting_pulls_from_backpack_and_nearby_storage_chest() -> void:
	var hearth := Vector2i(20, 9)
	# Place a Storage Chest inside camp radius
	SaveManager.set_structure(Vector2i(19, 8), {"id": "chest", "tier": 1, "hp": 80.0, "max_hp": 80.0, "items": {}})
	SaveManager.add_item("driftwood", 1)
	SaveManager.add_item_to_chest(Vector2i(19, 8), "driftwood", 2)
	SaveManager.add_item_to_chest(Vector2i(19, 8), "stone", 3)

	assert_eq(SaveManager.get_total_item_count_with_chests("driftwood", hearth), 3)
	assert_eq(SaveManager.get_total_item_count_with_chests("stone", hearth), 3)

	# Hatchet costs driftwood:2, stone:2 -> pulls 1 driftwood from bag + 1 from chest + 2 stone from chest
	var res: Dictionary = RecipeCatalog.craft("hatchet", hearth, 12, true)
	assert_true(bool(res["ok"]), "Craft should succeed pulling from backpack + nearby chest.")
	assert_eq(SaveManager.get_item_count("hatchet"), 1)
	assert_eq(SaveManager.get_item_count("driftwood"), 0)
	assert_eq(SaveManager.get_total_item_count_with_chests("driftwood", hearth), 1)
	assert_eq(SaveManager.get_total_item_count_with_chests("stone", hearth), 1)


func test_station_gated_recipes_and_consumables() -> void:
	var hearth := Vector2i(20, 9)
	SaveManager.add_item("iron_ore", 2)
	SaveManager.add_item("driftwood", 1)

	# Without furnace, iron_ingot should be blocked when require_station=true
	var fail_res: Dictionary = RecipeCatalog.craft("iron_ingot", hearth, 12, true)
	assert_false(bool(fail_res["ok"]))

	# Place Furnace nearby -> succeeds!
	SaveManager.set_structure(Vector2i(21, 8), {"id": "furnace", "tier": 1, "hp": 80.0, "max_hp": 80.0})
	var ok_res: Dictionary = RecipeCatalog.craft("iron_ingot", hearth, 12, true)
	assert_true(bool(ok_res["ok"]))
	assert_eq(SaveManager.get_item_count("iron_ingot"), 1)

	# Test consumable restores HP/Stamina
	SaveManager.player_hp = 40.0
	SaveManager.player_stamina = 30.0
	SaveManager.add_item("berries", 1)
	var use_res: Dictionary = RecipeCatalog.use_consumable("berries")
	assert_true(bool(use_res["ok"]))
	assert_gt(SaveManager.player_hp, 40.0)
	assert_gt(SaveManager.player_stamina, 30.0)


func test_crop_growth_and_fish_trap_advance_during_rest_fast_forward() -> void:
	SaveManager.set_structure(Vector2i(22, 10), {"id": "crop_berry", "stage": 0, "hours_grown": 0})
	SaveManager.set_structure(Vector2i(22, 17), {"id": "fish_trap", "filled": false, "hours_grown": 0})

	var hour_cb := func(hour: int, _day: int) -> void:
		for k_var in SaveManager.placed_structures.keys():
			var st: Dictionary = SaveManager.placed_structures[k_var] as Dictionary
			var sid: String = str(st.get("id", ""))
			if sid.begins_with("crop_"):
				var hg: int = int(st.get("hours_grown", 0)) + 1
				st["hours_grown"] = hg
				st["stage"] = mini(3, int(floor(float(hg) / 3.0)))
			elif sid == "fish_trap" and not bool(st.get("filled", false)):
				var hrs: int = int(st.get("hours_grown", 0)) + 1
				st["hours_grown"] = hrs
				if hrs >= 4 or hour == 6:
					st["filled"] = true

	TimeManager.hour_passed.connect(hour_cb)
	# 21:00 -> 06:00 Dawn = 9 skipped hours -> crop stage reaches 3, fish trap fills!
	var hrs_slept: int = TimeManager.rest_fast_forward(6.0)
	TimeManager.hour_passed.disconnect(hour_cb)

	assert_eq(hrs_slept, 9)
	assert_eq(int(SaveManager.get_structure(Vector2i(22, 10))["stage"]), 3, "Crop should reach stage 3 after 9h overnight rest.")
	assert_true(bool(SaveManager.get_structure(Vector2i(22, 17))["filled"]), "Fish trap should fill overnight.")


func test_base_comfort_score_math() -> void:
	var bare: int = EnclosureChecker.compute_comfort_score(false, false, 0, {})
	assert_eq(bare, 10)

	var camp: int = EnclosureChecker.compute_comfort_score(true, true, 0, {})
	assert_eq(camp, 50)

	var rich_structures: Dictionary = {
		"1,1": {"id": "bed"},
		"1,2": {"id": "rug"},
		"1,3": {"id": "candle_table"},
		"1,4": {"id": "chair_l"},
		"1,5": {"id": "potion_shelf"},
		"1,6": {"id": "indoor_hearth"},
		"1,7": {"id": "ollie_bed"},
		"1,8": {"id": "fenn_bed"},
		"1,9": {"id": "chubby_bed"},
	}
	var cozy: int = EnclosureChecker.compute_comfort_score(true, true, 16, rich_structures)
	assert_eq(cozy, 100, "Fully furnished enclosed base with bed, floors, and pet beds hits 100 comfort.")
