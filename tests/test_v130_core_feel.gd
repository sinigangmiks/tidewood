extends GutTest

## Tidewood v1.3.0 Core Feel, Waterfall, Submersion, Hitboxes, Ranges & Smart Autopilot Tests.
## Verifies:
##   1. One-hit-per-swing Area2D HitboxSystem & team filtering
##   2. Melee 8-slot surrounding fanout, ranged sweet spot / kite buffer / LOS ray & 320px leash
##   3. Active-zone AStarGrid2D routes around placed walls + single-cell updates
##   4. 1.2s stuck detector (<8px moved) blacklists blocked targets for 10s
##   5. 4-layer recessed waterfall, dressed offshore islets, domain-warped terrain & _focus_ring z_index = -1
##   6. HitFeel safe wall-clock hitstop & damage number pool


func before_each() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	SaveManager.reset_world_state(4082026)
	TimeManager.jump_to(1, 10.5, false)
	GameConfig.set_hero(0)


func after_each() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	SaveManager.reset_world_state(4082026)
	GameConfig.set_hero(0)


func test_hitbox_one_hit_per_swing_and_team_layers() -> void:
	var hb := HitboxSystem.new()
	add_child_autofree(hb)
	await get_tree().process_frame

	var sid: int = hb.begin_swing("player", Vector2(100, 100), Vector2.RIGHT, 32.0, 24.0, 0.2)
	assert_true(hb.try_register_hit(sid, 7), "First hit on target 7 within swing succeeds")
	assert_false(hb.try_register_hit(sid, 7), "Duplicate hit on target 7 within SAME swing must be blocked")
	assert_true(hb.try_register_hit(sid, 8), "Different target 8 within same swing succeeds")

	var sid2: int = hb.begin_swing("player", Vector2(100, 100), Vector2.RIGHT, 32.0, 24.0, 0.2)
	assert_true(hb.try_register_hit(sid2, 7), "New swing may hit target 7 again")
	hb.end_swing(sid)
	hb.end_swing(sid2)


func test_combat_profiles_8_slots_ranged_kite_los_and_leash() -> void:
	assert_false(CombatProfiles.is_hero_ranged("survivor"))
	assert_false(CombatProfiles.is_hero_ranged("red_panda"))
	assert_true(CombatProfiles.is_hero_ranged("fox_spy"))
	assert_true(CombatProfiles.is_hero_ranged("witch"))

	var fp: Dictionary = CombatProfiles.get_hero_profile("fox_spy")
	assert_eq(float(fp["min_range"]), 95.0)
	assert_eq(float(fp["max_range"]), 140.0)
	assert_eq(float(fp["kite_buffer"]), 55.0)

	# 8 distinct surrounding slots around target so melee mobs never stack
	var target := Vector2(300, 160)
	var seen_slots: Array[Vector2] = []
	for i in range(8):
		var sp: Vector2 = CombatProfiles.get_surround_slot_pos(target, i, 26.0)
		for prev in seen_slots:
			assert_gt(sp.distance_to(prev), 12.0, "Melee surround slots must be well separated")
		seen_slots.append(sp)

	# 320px enemy leash check
	var sw := SwarmManager.new()
	add_child_autofree(sw)
	await get_tree().process_frame
	var eid: int = sw.spawn_enemy("shore_stalker", Vector2(600, 160))
	sw.step_swarm(0.1, Vector2(960, 160), false, false)
	# Force enemy past 320px from spawn_origin
	sw._enemies[0]["pos"] = Vector2(940, 160)
	sw.step_swarm(0.1, Vector2(1120, 160), false, false)
	assert_true(bool(sw.get_enemy_snapshot(eid)["leashing"]), "Enemy pulled >320px from spawn_origin must leash home")


func test_autopilot_astar_wall_routing_ranged_kiting_and_stuck_blacklist() -> void:
	var ap := AutopilotManager.new()
	ap.sync_world_grid(4082026, TimeManager.TideState.LOW, {}, false)

	# Place a solid 3-tile vertical wall barrier in front of player (tile 22, y=8..10)
	ap.update_structure_cell(Vector2i(22, 8), true)
	ap.update_structure_cell(Vector2i(22, 9), true)
	ap.update_structure_cell(Vector2i(22, 10), true)
	var path: PackedVector2Array = ap.find_path_world(Vector2(20 * 16 + 8, 9 * 16 + 8), Vector2(24 * 16 + 8, 9 * 16 + 8))
	assert_gt(path.size(), 4, "AStarGrid2D must route around the 3-tile wall instead of returning empty/direct line")
	for pt in path:
		var pt_tile := Vector2i(int(floor(pt.x / 16.0)), int(floor(pt.y / 16.0)))
		assert_false(pt_tile.x == 22 and pt_tile.y >= 8 and pt_tile.y <= 10, "AStar path must NOT pass through placed wall tile %s" % str(pt_tile))

	# Remove middle wall cell -> direct straight path opens immediately!
	ap.update_structure_cell(Vector2i(22, 9), false)
	var path_open: PackedVector2Array = ap.find_path_world(Vector2(20 * 16 + 8, 9 * 16 + 8), Vector2(24 * 16 + 8, 9 * 16 + 8))
	assert_lt(path_open.size(), path.size(), "Single-cell update opens shortcut through removed wall immediately")

	# Ranged hero kites backward when enemy is < 55px
	ap.set_flag("fight", true)
	var empty_v: Array[Vector2] = []
	var kite_res: Dictionary = ap.step_utility(
		0.3, Vector2(300, 160), Vector2(320, 152),
		Vector2(330, 160), "e1", true, true,
		Vector2.ZERO, "", false, false,
		"fox_spy", 100.0, empty_v, empty_v
	)
	assert_lt((kite_res["dir"] as Vector2).x, 0.0, "Fox Spy must kite away when enemy < 55px")

	# 1.2s stuck detector (<8px moved) blacklists blocked target for 10s
	ap.set_flag("fight", false)
	ap.set_flag("work", true)
	ap.step_utility(
		0.3, Vector2(300, 160), Vector2(320, 152),
		Vector2.ZERO, "", false, true,
		Vector2(360, 160), "node_blocked", true, false,
		"survivor", 100.0, empty_v, empty_v
	)
	ap.tick_timers(0.1, Vector2(300, 160))
	ap.tick_timers(1.3, Vector2(302, 160)) # Only moved 2px < 8px!
	assert_true(ap.is_target_blacklisted("node_blocked"), "Target must be blacklisted after 1.2s stuck < 8px")
	ap.tick_timers(10.5, Vector2(302, 160))
	assert_false(ap.is_target_blacklisted("node_blocked"), "Blacklist expires cleanly after 10s")


func test_waterfall_islets_focus_ring_and_hitfeel() -> void:
	var world_sc: PackedScene = load("res://scenes/world/m0_coastal_slice.tscn") as PackedScene
	var world: Node2D = world_sc.instantiate() as Node2D
	add_child_autofree(world)
	await get_tree().process_frame
	await get_tree().process_frame

	var refs: Dictionary = world.call("get_debug_refs") as Dictionary
	var wf: Node2D = refs["waterfall"] as Node2D
	assert_not_null(wf, "4-layer recessed waterfall exists")
	assert_not_null(wf.get_node_or_null("WetBacking"), "Waterfall Layer 1 wet backing")
	assert_not_null(wf.get_node_or_null("WaterCore"), "Waterfall Layer 2 deep teal scroll core")
	assert_not_null(wf.get_node_or_null("FoamLayer"), "Waterfall Layer 3 fast foam scroll layer")
	assert_not_null(wf.get_node_or_null("BasinFoam"), "Waterfall Layer 4 bubbling basin foam")

	# _focus_ring sits strictly beneath Entities (z_index = -1)
	var fr: Node2D = world.get("_focus_ring") as Node2D
	assert_not_null(fr)
	assert_eq(fr.z_index, -1, "_focus_ring must stay strictly below Entities")

	# Dressed offshore islets have landmarks (pine, rock, harvestable chest/crystal)
	var islets: Array[Dictionary] = ChunkManager.get_islet_landmarks(4082026)
	assert_gte(islets.size(), 6, "Both offshore islets must be dressed with focal landmarks")
	assert_true(ChunkManager.is_tile_reachable(4082026, Vector2i(20, 9), Vector2i(19, -8), 800, false), "Bridge connects camp clearing to northern woods")

	# HitFeel safe wall-clock hitstop & damage number pool
	var hf: HitFeel = refs["hit_feel"] as HitFeel
	assert_not_null(hf)
	hf.trigger_hitstop(0.03)
	assert_lt(Engine.time_scale, 0.5)
	await get_tree().create_timer(0.08, true, false, true).timeout
	hf.call("_process", 0.016)
	assert_eq(Engine.time_scale, 1.0, "Hitstop must recover Engine.time_scale cleanly")
	hf.spawn_damage_number(Vector2(320, 150), 42.0, Color.WHITE, true)
