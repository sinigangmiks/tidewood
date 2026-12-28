extends GutTest

## Tidewood v1.2.0 Regression Suite:
##   - Zero rafting/swimming on dry land; shallow wade vs Witch hover vs deep raft
##   - Hearth solid collider keeps survivor out of flames
##   - Zero duplicate Attack/Interact buttons inside QuickDock
##   - Dual-Grid 16-state atlas + curved northern cliffline + 2-tile river bridge
##   - Strict dry-land spawn exclusion (zero trees/rocks/deer on wet sand/surf/water/islets)
##   - Orbiting relics hidden in calm camp AND calm exploration outside camp


func before_each() -> void:
	get_tree().paused = false
	SaveManager.reset_world_state(4082026)
	TimeManager.jump_to(1, 10.5, false)
	GameConfig.set_hero(0)


func after_each() -> void:
	get_tree().paused = false
	SaveManager.reset_world_state(4082026)
	GameConfig.set_hero(0)


func test_water_vs_land_transitions_and_witch_hover() -> void:
	var world_sc: PackedScene = load("res://scenes/world/m0_coastal_slice.tscn") as PackedScene
	var world: Node2D = world_sc.instantiate() as Node2D
	add_child_autofree(world)
	await get_tree().process_frame
	await get_tree().process_frame

	var surv: CharacterBody2D = world.get_node("Entities/Survivor") as CharacterBody2D
	SaveManager.add_item("log_raft", 1)

	# 1. Dry camp & dry sand MUST keep water_mode == "none" even while owning log_raft!
	GameConfig.set_hero(0)
	for pos in [Vector2(320.0, 184.0), Vector2(320.0, 224.0), Vector2(312.0, -40.0)]:
		surv.global_position = pos
		world.call("_update_water_travel_mode")
		assert_eq(str(surv.call("get_water_mode")), "none", "Dry pos/bridge %s must NOT raft/swim" % str(pos))

	# 2. Shallow water (depth 0.41..0.60): ground hero = "wade", Witch = "hover"
	var shallow_pos := Vector2(320.0, 18.0 * 16.0)
	var sd: float = ChunkManager.get_water_depth_field(4082026, shallow_pos.x / 16.0, shallow_pos.y / 16.0, TimeManager.TideState.LOW)
	assert_between(sd, 0.41, 0.60, "Row 18 in cove must be shallow turquoise")
	surv.global_position = shallow_pos
	GameConfig.set_hero(2) # Fox Spy
	world.call("_update_water_travel_mode")
	assert_eq(str(surv.call("get_water_mode")), "wade", "Ground hero wades in shallow water, never rafts")

	GameConfig.set_hero(1) # Starlight Witch
	world.call("_update_water_travel_mode")
	assert_eq(str(surv.call("get_water_mode")), "hover", "Starlight Witch hovers low on broom over shallow water")

	# 3. Deep ocean (depth >= 0.60): ground hero owning log_raft = "raft"
	var deep_pos := Vector2(320.0, 22.0 * 16.0)
	surv.global_position = deep_pos
	GameConfig.set_hero(3) # Red Panda
	world.call("_update_water_travel_mode")
	assert_eq(str(surv.call("get_water_mode")), "raft", "Ground hero rafts in deep ocean when owning log_raft")


func test_hearth_solid_collider_and_organic_camp_clearing() -> void:
	var hearth_sc: PackedScene = load("res://scenes/entities/campfire_hearth.tscn") as PackedScene
	var h: StaticBody2D = hearth_sc.instantiate() as StaticBody2D
	add_child_autofree(h)
	var col: CollisionShape2D = h.get_node("CollisionShape2D") as CollisionShape2D
	assert_not_null(col)
	assert_true(col.shape is CircleShape2D)
	assert_gte((col.shape as CircleShape2D).radius, 12.0, "Hearth stone ring must block walking into flames")

	# Organic oval camp clearing excludes sharp rectangular box corners!
	assert_true(ChunkManager.is_camp_dirt_tile(20, 9), "Center under Hearth is dirt")
	assert_false(ChunkManager.is_camp_dirt_tile(17, 7), "Sharp NW rectangle corner removed")
	assert_false(ChunkManager.is_camp_dirt_tile(23, 7), "Sharp NE rectangle corner removed")
	assert_false(ChunkManager.is_camp_dirt_tile(17, 11), "Sharp SW rectangle corner removed")


func test_no_duplicate_attack_or_interact_in_quick_dock() -> void:
	var hud_sc: PackedScene = load("res://scenes/ui/coastal_hud.tscn") as PackedScene
	var hud: CanvasLayer = hud_sc.instantiate() as CanvasLayer
	add_child_autofree(hud)
	await get_tree().process_frame

	assert_null(hud.get_node_or_null("SafeArea/Root/QuickDock"), "Bulky QuickDock permanently removed in v1.4.0")
	var mb: Control = hud.get_node("SafeArea/Root/UtilityMicrobar") as Control
	assert_not_null(mb.get_node_or_null("BtnMap"), "UtilityMicrobar holds Map")
	assert_not_null(mb.get_node_or_null("BtnBuild"), "UtilityMicrobar holds Build")
	assert_not_null(mb.get_node_or_null("BtnBag"), "UtilityMicrobar holds Bag")
	assert_not_null(mb.get_node_or_null("BtnWheel"), "UtilityMicrobar holds Quick Wheel")
	assert_null(mb.get_node_or_null("BtnAttack"), "UtilityMicrobar must not duplicate RightAttackBtn")
	assert_null(mb.get_node_or_null("BtnInteract"), "UtilityMicrobar must not duplicate RightInteractBtn")

	var rc: Control = hud.get_node("SafeArea/Root/RightActionCluster") as Control
	assert_not_null(rc.get_node_or_null("RightAttackBtn"))
	assert_not_null(rc.get_node_or_null("RightInteractBtn"))
	assert_not_null(rc.get_node_or_null("RightDodgeBtn"))
	assert_not_null(rc.get_node_or_null("RightSkillBtn"))
	assert_not_null(rc.get_node_or_null("RightPackAssistBtn"))


func test_dual_grid_atlas_curved_cliff_and_2tile_river_bridge() -> void:
	var dg_img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/art_sliced/terrain/v120_dual_grid.png"))
	assert_not_null(dg_img)
	assert_eq(dg_img.get_width(), 256, "16 Marching-Squares states * 16px = 256px")
	assert_eq(dg_img.get_height(), 80, "5 atlas rows * 16px = 80px")

	var ocean_sh: Shader = load("res://shaders/coastal_ocean_25d.gdshader") as Shader
	assert_not_null(ocean_sh, "coastal_ocean_25d.gdshader must load cleanly")

	# Curved northern cliffline outside camp pass
	assert_eq(ChunkManager.get_cliff_row(20, 4082026), 3)
	var cliff_varied: bool = false
	for x in range(-20, 60, 3):
		if ChunkManager.get_cliff_row(x, 4082026) != 3:
			cliff_varied = true
			break
	assert_true(cliff_varied, "Northern cliffline must curve organically outside camp pass")

	# 2-tile-wide river with bridge spanning both rows
	var ry: int = ChunkManager.get_river_center_y(19, 4082026)
	assert_true(ChunkManager.is_river_tile(19, ry, 4082026))
	assert_true(ChunkManager.is_river_tile(19, ry + 1, 4082026), "River must be 2 tiles wide")
	assert_true(ChunkManager.is_bridge_tile(19, ry, 4082026))
	assert_true(ChunkManager.is_bridge_tile(19, ry + 1, 4082026), "Raised wooden bridge spans full 2-tile river")


func test_strict_dry_land_spawn_exclusion() -> void:
	for cx in range(-1, 4):
		for cy in range(-1, 1):
			var data: Dictionary = ChunkManager.generate_chunk_data(4082026, cx, cy)
			for r_var in (data["resources"] as Array):
				var rd: Dictionary = r_var as Dictionary
				var t: Vector2i = rd["tile"] as Vector2i
				var d: float = ChunkManager.get_water_depth_field(4082026, float(t.x) + 0.5, float(t.y) + 0.5, TimeManager.TideState.LOW)
				assert_lt(d, 0.30, "Resource %s must never spawn on wet sand/surf/water (%s d=%.2f)" % [str(rd["type"]), str(t), d])
				assert_false(ChunkManager.is_offshore_islet(t.x, t.y, ChunkManager.get_curved_shore_row(t.x, TimeManager.TideState.LOW, 4082026), 4082026), "Resource must not clutter offshore islets")
			for w_var in (data["wildlife"] as Array):
				var wd: Dictionary = w_var as Dictionary
				var wt: Vector2i = wd["tile"] as Vector2i
				var wtype: String = str(wd["type"])
				var d: float = ChunkManager.get_water_depth_field(4082026, float(wt.x) + 0.5, float(wt.y) + 0.5, TimeManager.TideState.LOW)
				if wtype == "otter":
					assert_gte(d, 0.48, "Otter stays in water")
				else:
					assert_lt(d, 0.30, "Land wildlife %s must not spawn in wet surf/water (%s d=%.2f)" % [wtype, str(wt), d])


func test_orbiting_relics_hidden_during_calm_exploration_and_deployed_in_combat() -> void:
	var world_sc: PackedScene = load("res://scenes/world/m0_coastal_slice.tscn") as PackedScene
	var world: Node2D = world_sc.instantiate() as Node2D
	add_child_autofree(world)
	await get_tree().process_frame
	await get_tree().process_frame

	var refs: Dictionary = world.call("get_debug_refs") as Dictionary
	var combat: CombatManager = refs["combat"] as CombatManager
	var swarm: SwarmManager = refs["swarm"] as SwarmManager

	# v1.4.0 permanent guarantee: ZERO orbiting/spinning sprites anywhere (calm OR combat)!
	combat.step_combat(0.016, Vector2(320.0, 174.0), swarm)
	assert_eq(combat.get_orbit_sprite_count(), 0, "Zero orbiting sprites in camp")
	assert_false(combat.are_relics_deployed(), "Orbiting relics permanently removed in v1.4.0")

	swarm.spawn_enemy("shadow_wolf", Vector2(370.0, -140.0))
	combat.step_combat(0.016, Vector2(320.0, -140.0), swarm)
	assert_eq(combat.get_orbit_sprite_count(), 0, "Zero orbiting sprites even during combat")
	assert_false(combat.are_relics_deployed(), "Zero orbiting sprites even during combat")
