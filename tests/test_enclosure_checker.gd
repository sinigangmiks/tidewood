extends GutTest

## Headless GUT tests for EnclosureChecker BFS flood-fill, Smart Gate perimeter sealing,
## bounded termination on open terrain, and M2-01 wall auto-tiling.


func before_each() -> void:
	SaveManager.reset_world_state(4082026)


func _build_box(x0: int, y0: int, x1: int, y1: int, gate_tile: Vector2i = Vector2i(-99, -99)) -> Dictionary:
	var structures: Dictionary = {}
	for x in range(x0, x1 + 1):
		for y in range(y0, y1 + 1):
			var on_edge: bool = (x == x0 or x == x1 or y == y0 or y == y1)
			if not on_edge:
				continue
			var t := Vector2i(x, y)
			var is_gate: bool = (t == gate_tile)
			structures[SaveManager.tile_key(t)] = {
				"id": "smart_gate" if is_gate else "wall",
				"tier": 2 if is_gate else 1,
				"hp": 100.0,
				"max_hp": 100.0,
			}
	return structures


func test_open_perimeter_fails_enclosure() -> void:
	var st: Dictionary = _build_box(18, 7, 22, 11)
	# Remove one wall piece to leave a gap.
	st.erase(SaveManager.tile_key(Vector2i(20, 11)))
	var res: Dictionary = EnclosureChecker.check_enclosure(Vector2i(20, 9), st, 64)
	assert_false(bool(res["enclosed"]), "Wall loop with gap must NOT be enclosed.")
	assert_true(bool(res["hit_bound"]), "Flood-fill should stop safely at max_cells bound.")


func test_closed_wall_and_smart_gate_loop_passes() -> void:
	var gate_tile := Vector2i(20, 11)
	var st: Dictionary = _build_box(18, 7, 22, 11, gate_tile)
	var res: Dictionary = EnclosureChecker.check_enclosure(Vector2i(20, 9), st, 64)
	assert_true(bool(res["enclosed"]), "Closed wall + Smart Gate loop must be Enclosed Sanctuary.")
	assert_false(bool(res["hit_bound"]))
	assert_eq((res["interior_tiles"] as Array).size(), 9, "5x5 box outer ring leaves 3x3 = 9 interior tiles.")
	assert_true(EnclosureChecker.is_tile_inside(Vector2i(20, 9), res))
	assert_false(EnclosureChecker.is_tile_inside(Vector2i(10, 10), res))


func test_open_world_terminates_safely_within_bound() -> void:
	var res: Dictionary = EnclosureChecker.check_enclosure(Vector2i(20, 9), {}, 48)
	assert_false(bool(res["enclosed"]))
	assert_true(bool(res["hit_bound"]))


func test_wall_autotile_pieces_and_damage_cracks() -> void:
	var st: Dictionary = _build_box(18, 7, 22, 11, Vector2i(20, 11))
	assert_eq(BuildManager.compute_wall_piece(Vector2i(18, 7), st), 2, "Top-left corner should be pillar.")
	assert_eq(BuildManager.compute_wall_piece(Vector2i(19, 7), st), 0, "Top edge should be horizontal.")
	assert_eq(BuildManager.compute_wall_piece(Vector2i(18, 9), st), 1, "Left edge should be vertical.")
	assert_eq(BuildManager.get_damage_crack_path(false, 90.0, 100.0), "")
	assert_true(BuildManager.get_damage_crack_path(false, 50.0, 100.0).ends_with("r1_c0.png"))
	assert_true(BuildManager.get_damage_crack_path(true, 20.0, 100.0).ends_with("r1_c3.png"))


func test_build_placement_legality_for_fish_trap_and_hearth() -> void:
	var check_hearth: Dictionary = BuildManager.check_placement("wall", Vector2i(20, 9), {}, {}, 17, Vector2i(20, 9))
	assert_eq(check_hearth["state"], "blocked")

	var trap_dry: Dictionary = BuildManager.check_placement("fish_trap", Vector2i(20, 12), {}, {}, 17, Vector2i(20, 9))
	assert_eq(trap_dry["state"], "blocked")

	var trap_surf: Dictionary = BuildManager.check_placement("fish_trap", Vector2i(20, 17), {}, {}, 17, Vector2i(20, 9))
	assert_eq(trap_surf["state"], "valid")

	var wall_upgrade: Dictionary = BuildManager.check_placement("wall", Vector2i(19, 9), {
		SaveManager.tile_key(Vector2i(19, 9)): {"id": "wall", "tier": 1, "hp": 60.0, "max_hp": 60.0}
	}, {}, 17, Vector2i(20, 9))
	assert_eq(wall_upgrade["state"], "upgrade")
	assert_eq(int(wall_upgrade["target_tier"]), 2)
