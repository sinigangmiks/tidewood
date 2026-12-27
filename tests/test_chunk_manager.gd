extends GutTest

## Headless GUT tests for ChunkManager determinism, prop/wildlife non-overlap spacing,
## M2-03 item IDs, dynamic tide loot exposure, and SaveManager persistence.


func before_each() -> void:
	SaveManager.reset_world_state(123456)


func test_chunk_generation_is_deterministic_per_seed() -> void:
	var a: Dictionary = ChunkManager.generate_chunk_data(123456, 2)
	var b: Dictionary = ChunkManager.generate_chunk_data(123456, 2)
	var c: Dictionary = ChunkManager.generate_chunk_data(999999, 2)

	assert_eq(a["key"], "2,0")
	assert_eq(a["resources"], b["resources"])
	assert_eq(a["loot"], b["loot"])
	assert_eq(a["wildlife"], b["wildlife"])
	assert_ne(a["resources"], c["resources"], "Different world seed should vary resource layout.")


func test_camp_chunk_protects_hearth_clearing() -> void:
	var camp: Dictionary = ChunkManager.generate_chunk_data(4082026, 1)
	for res_var in (camp["resources"] as Array):
		var rd: Dictionary = res_var as Dictionary
		var t: Vector2i = rd["tile"] as Vector2i
		var inside_camp: bool = (t.x >= 16 and t.x <= 24 and t.y >= 4 and t.y <= 12)
		assert_false(inside_camp, "Camp hearth clearing must stay clear of random resource nodes.")


func test_zero_overlapping_props_and_wildlife_spacing() -> void:
	for seed_val in [123456, 4082026, 999991]:
		for cx in range(-1, 4):
			var data: Dictionary = ChunkManager.generate_chunk_data(seed_val, cx)
			var seen_tiles: Dictionary = {}
			var res_tiles: Array[Vector2i] = []

			for nl_var in (data["nature_loops"] as Array):
				var t: Vector2i = (nl_var as Dictionary)["tile"] as Vector2i
				assert_false(seen_tiles.has(t), "Nature loop overlaps tile %s in chunk %d" % [str(t), cx])
				seen_tiles[t] = "nature"

			for l_var in (data["loot"] as Array):
				var t: Vector2i = (l_var as Dictionary)["tile"] as Vector2i
				assert_false(seen_tiles.has(t), "Loot overlaps tile %s in chunk %d" % [str(t), cx])
				seen_tiles[t] = "loot"

			for r_var in (data["resources"] as Array):
				var rd: Dictionary = r_var as Dictionary
				var t: Vector2i = rd["tile"] as Vector2i
				assert_false(seen_tiles.has(t), "Resource overlaps tile %s in chunk %d" % [str(t), cx])
				for prev_t in res_tiles:
					var manhattan: int = abs(t.x - prev_t.x) + abs(t.y - prev_t.y)
					assert_gte(manhattan, 3, "Resources %s and %s too close in chunk %d" % [str(t), str(prev_t), cx])
				res_tiles.append(t)
				seen_tiles[t] = "resource"

			for w_var in (data["wildlife"] as Array):
				var wt: Vector2i = (w_var as Dictionary)["tile"] as Vector2i
				assert_false(seen_tiles.has(wt), "Wildlife overlaps prop at %s in chunk %d" % [str(wt), cx])
				for other_var in seen_tiles.keys():
					var ot: Vector2i = other_var as Vector2i
					var manhattan: int = abs(wt.x - ot.x) + abs(wt.y - ot.y)
					assert_gte(manhattan, 2, "Wildlife at %s too close to %s in chunk %d" % [str(wt), str(ot), cx])
				seen_tiles[wt] = "wildlife"


func test_chunk_uses_m2_03_item_ids() -> void:
	for k_var in ChunkManager.RESOURCE_DEFS.keys():
		var iid: String = str((ChunkManager.RESOURCE_DEFS[k_var] as Dictionary)["item"])
		assert_true(RecipeCatalog.ITEM_INFO.has(iid), "Resource item %s should exist in M2-03/M2-04 catalog" % iid)
	for k_var in ChunkManager.LOW_TIDE_LOOT_DEFS.keys():
		var iid: String = str((ChunkManager.LOW_TIDE_LOOT_DEFS[k_var] as Dictionary)["item"])
		assert_true(RecipeCatalog.ITEM_INFO.has(iid), "Loot item %s should exist in M2-03/M2-04 catalog" % iid)


func test_tide_shoreline_and_low_tide_loot_exposure() -> void:
	assert_eq(ChunkManager.get_shoreline_row(TimeManager.TideState.LOW), 17)
	assert_eq(ChunkManager.get_shoreline_row(TimeManager.TideState.RISING), 16)
	assert_eq(ChunkManager.get_shoreline_row(TimeManager.TideState.FALLING), 16)
	assert_eq(ChunkManager.get_shoreline_row(TimeManager.TideState.HIGH), 15)

	assert_true(ChunkManager.is_low_tide_loot_exposed(TimeManager.TideState.LOW))
	assert_false(ChunkManager.is_low_tide_loot_exposed(TimeManager.TideState.RISING))
	assert_false(ChunkManager.is_low_tide_loot_exposed(TimeManager.TideState.HIGH))
	assert_false(ChunkManager.is_low_tide_loot_exposed(TimeManager.TideState.FALLING))


func test_save_manager_persists_only_modified_chunks_and_inventory() -> void:
	assert_eq(SaveManager.get_modified_chunk_count(), 0)
	SaveManager.add_item("driftwood", 4)
	SaveManager.add_item("pearl_shell", 1)
	SaveManager.record_removed_node("1,0", "res_1_0")
	SaveManager.record_harvested_loot("2,0", "loot_2_1")
	SaveManager.set_floor(Vector2i(19, 9), "floor_redwood")
	SaveManager.set_structure(Vector2i(18, 9), {"id": "wall", "tier": 2, "hp": 110.0, "max_hp": 110.0})

	assert_eq(SaveManager.get_modified_chunk_count(), 2)
	assert_true(SaveManager.is_node_removed("1,0", "res_1_0"))
	assert_false(SaveManager.is_node_removed("3,0", "res_3_0"))
	assert_true(SaveManager.is_loot_harvested("2,0", "loot_2_1"))
	assert_eq(SaveManager.get_item_count("driftwood"), 4)
	assert_eq(SaveManager.get_item_count("pearl_shell"), 1)

	assert_true(SaveManager.save_game())
	SaveManager.reset_world_state(1)
	assert_eq(SaveManager.get_item_count("driftwood"), 0)
	assert_eq(SaveManager.get_modified_chunk_count(), 0)
	assert_eq(SaveManager.placed_floors.size(), 0)

	assert_true(SaveManager.load_game())
	assert_eq(SaveManager.world_seed, 123456)
	assert_eq(SaveManager.get_item_count("driftwood"), 4)
	assert_eq(SaveManager.get_item_count("pearl_shell"), 1)
	assert_eq(SaveManager.get_floor(Vector2i(19, 9)), "floor_redwood")
	assert_eq(int(SaveManager.get_structure(Vector2i(18, 9)).get("tier", 0)), 2)
	assert_true(SaveManager.is_node_removed("1,0", "res_1_0"))
	assert_true(SaveManager.is_loot_harvested("2,0", "loot_2_1"))
	SaveManager.delete_save()
