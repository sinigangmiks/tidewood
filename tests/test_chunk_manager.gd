extends GutTest

## Headless GUT tests for ChunkManager determinism, dynamic tide loot exposure,
## and SaveManager persisting ONLY modified chunks + inventory pickups.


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
	SaveManager.add_item("wood", 4)
	SaveManager.add_item("pearl", 1)
	SaveManager.record_removed_node("1,0", "res_1_0")
	SaveManager.record_harvested_loot("2,0", "loot_2_1")

	assert_eq(SaveManager.get_modified_chunk_count(), 2)
	assert_true(SaveManager.is_node_removed("1,0", "res_1_0"))
	assert_false(SaveManager.is_node_removed("3,0", "res_3_0"))
	assert_true(SaveManager.is_loot_harvested("2,0", "loot_2_1"))
	assert_eq(SaveManager.get_item_count("wood"), 4)
	assert_eq(SaveManager.get_item_count("pearl"), 1)

	assert_true(SaveManager.save_game())
	SaveManager.reset_world_state(1)
	assert_eq(SaveManager.get_item_count("wood"), 0)
	assert_eq(SaveManager.get_modified_chunk_count(), 0)

	assert_true(SaveManager.load_game())
	assert_eq(SaveManager.world_seed, 123456)
	assert_eq(SaveManager.get_item_count("wood"), 4)
	assert_eq(SaveManager.get_item_count("pearl"), 1)
	assert_true(SaveManager.is_node_removed("1,0", "res_1_0"))
	assert_true(SaveManager.is_loot_harvested("2,0", "loot_2_1"))
	SaveManager.delete_save()
