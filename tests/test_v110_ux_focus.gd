extends GutTest

## Tidewood v1.1.0 UX, Focus, Sprite Integrity & Build Mode Test Suite.
## Verifies:
##   1. Every modal and UI-14 radial wheel dismisses cleanly when close button emits pressed (even while paused!)
##   2. h0_02_fox_spy_hero_5x8.png and all 6 other repacked hero/survivor sheets have zero non-transparent pixels on internal cut lines
##   3. Build Mode hides combat HUD, switches across the 4 mobile categories, rejects blocked/overlapping placements, and restores HUD on Done
##   4. Day-1 starter camp does not spawn endgame bosses, traders on top of hearth, or overlapping duplicate props; gated props stay hidden Day 1


func before_each() -> void:
	get_tree().paused = false
	SaveManager.reset_world_state(4082026)
	TimeManager.jump_to(1, 10.5, false)
	GameConfig.set_hero(2) # White Fox Spy


func after_each() -> void:
	get_tree().paused = false
	SaveManager.reset_world_state(4082026)
	GameConfig.set_hero(0)


func test_all_modals_and_radial_close_while_paused() -> void:
	var hud_scene: PackedScene = load("res://scenes/ui/coastal_hud.tscn") as PackedScene
	var hud: CanvasLayer = hud_scene.instantiate() as CanvasLayer
	add_child_autofree(hud)
	await get_tree().process_frame

	assert_eq(hud.process_mode, Node.PROCESS_MODE_ALWAYS, "CoastalHUD must remain interactive while paused")
	get_tree().paused = true

	var modal_checks: Array[Array] = [
		["SafeArea/Root/InventoryModal", "CenterContainer/Frame/CloseButton"],
		["SafeArea/Root/CraftingModal", "CenterContainer/Frame/CloseButton"],
		["SafeArea/Root/TradeModal", "CenterContainer/Panel/CloseBtn"],
		["SafeArea/Root/WorldMapModal", "CenterContainer/Panel/CloseBtn"],
		["SafeArea/Root/AlmanacModal", "CenterContainer/Panel/CloseBtn"],
	]
	for entry in modal_checks:
		var modal: Control = hud.get_node(str(entry[0])) as Control
		var close_btn: TextureButton = modal.get_node(str(entry[1])) as TextureButton
		assert_eq(modal.process_mode, Node.PROCESS_MODE_ALWAYS, "%s must process while paused" % modal.name)
		assert_gte(close_btn.custom_minimum_size.x, 36.0, "%s close button width >= 36" % modal.name)
		assert_gte(close_btn.custom_minimum_size.y, 36.0, "%s close button height >= 36" % modal.name)
		assert_eq(close_btn.get_index(), close_btn.get_parent().get_child_count() - 1, "%s close button must be last child so nothing overlaps it" % modal.name)
		modal.visible = true
		close_btn.emit_signal("pressed")
		assert_false(modal.visible, "%s must dismiss cleanly when close emits pressed while paused" % modal.name)

	# Settings modal check
	var settings_scene: PackedScene = load("res://scenes/ui/settings_modal.tscn") as PackedScene
	var settings: Control = settings_scene.instantiate() as Control
	add_child_autofree(settings)
	await get_tree().process_frame
	var s_close: TextureButton = settings.get_node("CenterContainer/Panel/CloseButton") as TextureButton
	assert_eq(settings.process_mode, Node.PROCESS_MODE_ALWAYS)
	assert_eq(s_close.get_index(), s_close.get_parent().get_child_count() - 1)
	settings.visible = true
	s_close.emit_signal("pressed")
	assert_false(settings.visible, "SettingsModal must dismiss cleanly while paused")

	# Radial Wheel check
	var radial: Control = hud.get_node("SafeArea/Root/RadialOverlay") as Control
	var rad_close: TextureButton = hud.get_node("SafeArea/Root/RadialOverlay/WheelWrap/RadClose") as TextureButton
	assert_eq(rad_close.get_index(), rad_close.get_parent().get_child_count() - 1)
	radial.visible = true
	rad_close.emit_signal("pressed")
	assert_false(radial.visible, "RadialOverlay must dismiss cleanly while paused")

	# Homestead Interior Exit Door check
	var interior: Control = hud.get_node("HomesteadInterior") as Control
	var door_btn: TextureButton = interior.get_node("Room/ExitDoorBtn") as TextureButton
	interior.visible = true
	door_btn.emit_signal("pressed")
	assert_false(interior.visible, "HomesteadInterior must exit cleanly via ExitDoorBtn while paused")


func test_repacked_sheets_zero_internal_cut_bleed() -> void:
	var manifest_text: String = FileAccess.get_file_as_string("res://assets/art/v110_sprite_fix_manifest.json")
	assert_gt(manifest_text.length(), 100, "v110_sprite_fix_manifest.json must exist")
	var parsed: Variant = JSON.parse_string(manifest_text)
	assert_eq(typeof(parsed), TYPE_DICTIONARY)
	var sheets: Array = (parsed as Dictionary)["sheets"] as Array
	assert_eq(sheets.size(), 7, "All 7 repacked hero/survivor sheets must be listed")

	for s_var in sheets:
		var s: Dictionary = s_var as Dictionary
		var dest: String = ProjectSettings.globalize_path("res://" + str(s["dest"]))
		var img: Image = Image.load_from_file(dest)
		assert_not_null(img, "Must load repacked sheet: %s" % str(s["file"]))
		var rows: int = int((s["grid"] as Array)[0])
		var cols: int = int((s["grid"] as Array)[1])
		var cw: int = int((s["cell_px"] as Array)[0])
		var ch: int = int((s["cell_px"] as Array)[1])
		assert_eq(img.get_width(), cols * cw, "%s width matches grid*cell" % str(s["file"]))
		assert_eq(img.get_height(), rows * ch, "%s height matches grid*cell" % str(s["file"]))
		var bleed_pixels: int = 0
		for r in range(1, rows):
			var y: int = r * ch
			for x in range(img.get_width()):
				if img.get_pixel(x, y).a > 0.07 or img.get_pixel(x, y - 1).a > 0.07:
					bleed_pixels += 1
		for c in range(1, cols):
			var x: int = c * cw
			for y in range(img.get_height()):
				if img.get_pixel(x, y).a > 0.07 or img.get_pixel(x - 1, y).a > 0.07:
					bleed_pixels += 1
		assert_eq(bleed_pixels, 0, "%s must have zero non-transparent pixels on internal cut lines" % str(s["file"]))


func test_mobile_build_mode_hud_swap_and_categories() -> void:
	var hud_scene: PackedScene = load("res://scenes/ui/coastal_hud.tscn") as PackedScene
	var hud: CanvasLayer = hud_scene.instantiate() as CanvasLayer
	add_child_autofree(hud)
	await get_tree().process_frame

	assert_eq(BuildManager.MOBILE_CATEGORIES, ["Build", "Farm", "Defense", "Remove"])
	var top_left: Control = hud.get_node("SafeArea/Root/TopLeftCluster") as Control
	var top_right: Control = hud.get_node("SafeArea/Root/TopRightMedallions") as Control
	var dock: Control = hud.get_node("SafeArea/Root/UtilityMicrobar") as Control
	var cat_strip: Control = hud.get_node("SafeArea/Root/BuildCatStrip") as Control
	var drawer: Control = hud.get_node("SafeArea/Root/BuildDrawer") as Control

	hud.call("set_build_mode", true)
	assert_false(top_left.visible, "Build Mode must hide TopLeftCluster")
	assert_false(top_right.visible, "Build Mode must hide TopRightMedallions")
	assert_false(dock.visible, "Build Mode must hide UtilityMicrobar")
	assert_true(cat_strip.visible, "Build Mode must display 4-pill category strip")
	assert_true(drawer.visible, "Build Mode opens blueprint drawer for Build category")

	hud.call("select_mobile_category", "Farm")
	assert_true(drawer.visible)
	assert_gt(BuildManager.get_items_for_mobile_category("Farm").size(), 0)
	hud.call("select_mobile_category", "Defense")
	assert_true(drawer.visible)
	assert_gt(BuildManager.get_items_for_mobile_category("Defense").size(), 0)
	hud.call("select_mobile_category", "Remove")
	assert_false(drawer.visible, "Remove mode closes blueprint drawer")

	# Verify overlapping/blocked placement check
	var hearth_chk: Dictionary = BuildManager.check_placement("wall", Vector2i(20, 9), {}, {}, 17, Vector2i(20, 9))
	assert_eq(hearth_chk["state"], "blocked", "Cannot build on Hearth tile")
	var water_chk: Dictionary = BuildManager.check_placement("wall", Vector2i(20, 18), {}, {}, 17, Vector2i(20, 9))
	assert_eq(water_chk["state"], "blocked", "Cannot build wall in water")

	# Restore HUD via Done button
	var done_btn: TextureButton = hud.get_node("SafeArea/Root/BuildCatStrip/CatHBox/DoneBuildBtn") as TextureButton
	done_btn.emit_signal("pressed")
	assert_false(bool(hud.call("is_build_mode_active")))
	assert_true(top_left.visible)
	assert_true(top_right.visible)
	assert_true(dock.visible)
	assert_false(cat_strip.visible)


func test_day1_camp_calm_no_bosses_traders_isolated_and_props_gated() -> void:
	var world_scene: PackedScene = load("res://scenes/world/m0_coastal_slice.tscn") as PackedScene
	var world: Node2D = world_scene.instantiate() as Node2D
	add_child_autofree(world)
	await get_tree().process_frame
	await get_tree().process_frame

	var refs: Dictionary = world.call("get_debug_refs") as Dictionary
	assert_false(bool((refs["boss"] as Node).call("is_alive")), "Reef Leviathan must NOT spawn Day 1")
	assert_false(bool((refs["treant_boss"] as Node).call("is_alive")), "Elder Treant must NOT spawn Day 1")
	assert_false(bool((refs["abyssal_boss"] as Node).call("is_alive")), "Abyssal Monarch must NOT spawn Day 1")

	var trader_pos: Vector2 = refs["trader_merchant_pos"] as Vector2
	var hearth_pos := Vector2(320.0, 152.0)
	assert_gt(trader_pos.distance_to(hearth_pos), 140.0, "Traders must sit in isolated East Dock alcove away from Hearth")

	var gated: Array = refs["gated_camp_props"] as Array
	assert_gt(gated.size(), 0)
	for g in gated:
		assert_false((g as Node2D).visible, "Progression utility props must stay hidden on Day 1")

	var camp_ws: Node2D = refs["camp_waystone_node"] as Node2D
	if camp_ws != null:
		assert_false(camp_ws.visible, "Extra Camp Waystone must stay gated on Day 1")

	# Passive orbiting relics stay hidden inside safe camp clearing
	var combat: CombatManager = refs["combat"] as CombatManager
	assert_false(combat.are_relics_deployed(), "Passive orbiting relics must hide safely inside camp clearing")

	# No stray dirt stub cutting into beach sand row y=13
	assert_false(ChunkManager.is_main_trail_tile(19, 13), "North dirt trail must stop at meadow edge (y=12), not beach")
	assert_false(ChunkManager.is_main_trail_tile(20, 13), "North dirt trail must stop at meadow edge (y=12), not beach")

	# No duplicate overlapping camp resources inside 10x6 clearing
	var camp_data: Dictionary = ChunkManager.generate_chunk_data(4082026, 1, 0)
	for r_var in (camp_data["resources"] as Array):
		var rt: Vector2i = (r_var as Dictionary)["tile"] as Vector2i
		var inside_clear: bool = (rt.x >= 12 and rt.x <= 27 and rt.y >= 4 and rt.y <= 12)
		assert_false(inside_clear, "Random resource nodes must NOT clutter Day-1 camp clearing: %s" % str(rt))

	# Clean bottom-left cove water row matches hearth row (zero seam step inside 16:9 / 20:9 view)
	for tx in range(2, 38):
		assert_eq(ChunkManager.get_curved_shore_row(tx, TimeManager.TideState.LOW, 4082026), 17)


func test_v111_boss_clearance_swarm_safety_pause_and_cabin() -> void:
	var world_scene: PackedScene = load("res://scenes/world/m0_coastal_slice.tscn") as PackedScene
	var world: Node2D = world_scene.instantiate() as Node2D
	add_child_autofree(world)
	await get_tree().process_frame
	await get_tree().process_frame

	var refs: Dictionary = world.call("get_debug_refs") as Dictionary
	var trader_pos: Vector2 = refs["trader_merchant_pos"] as Vector2
	var crimson_pos: Vector2 = refs["crimson_arena_pos"] as Vector2
	assert_gte(crimson_pos.distance_to(trader_pos), 160.0, "Crimson Boss arena must be >=160px clear of Traders")
	assert_gte(crimson_pos.distance_to(Vector2(520.0, 196.0)), 160.0, "Crimson Boss arena must be >=160px clear of Herbalist")

	var swarm: SwarmManager = refs["swarm"] as SwarmManager
	swarm.camp_safe_center = Vector2(320.0, 152.0)
	swarm.camp_safe_radius = 132.0
	var spawned_n: int = swarm.spawn_night_wave(Vector2(320.0, 152.0), 1, false)
	assert_gt(spawned_n, 0)
	for e in swarm._enemies:
		var ep: Vector2 = e["pos"] as Vector2
		assert_gte(ep.distance_to(Vector2(320.0, 152.0)), 132.0, "Night beasts must spawn outside camp clearing: %s" % str(ep))

	# Dawn clears nocturnal beasts
	world.call("_on_phase_changed", TimeManager.Phase.DAWN)
	assert_eq(swarm.get_active_count(), 0, "Nocturnal beasts must despawn at Dawn")

	# PauseSettingsModal opens from Sun/Moon button & pauses/unpauses cleanly
	var hud: CanvasLayer = world.get_node("CoastalHUD") as CanvasLayer
	var dn_btn: TextureButton = hud.get_node("SafeArea/Root/TopRightMedallions/Row/DayNightBtn") as TextureButton
	dn_btn.emit_signal("pressed")
	var ps_modal: Control = hud.get_node("PauseSettingsModal") as Control
	assert_true(ps_modal.visible, "Sun/Moon button opens PauseSettingsModal instead of quitting")
	assert_true(get_tree().paused, "PauseSettingsModal pauses tree")
	(ps_modal.get_node("CenterContainer/Panel/CloseButton") as TextureButton).emit_signal("pressed")
	assert_false(ps_modal.visible)
	assert_false(get_tree().paused, "Closing PauseSettingsModal unpauses tree")

	# Build Mode suppresses orbiting relics immediately
	var combat: CombatManager = refs["combat"] as CombatManager
	combat.trigger_weapon_drawn(5.0)
	hud.call("set_build_mode", true)
	combat.step_combat(0.016, Vector2(320.0, 174.0), swarm)
	assert_false(combat.are_relics_deployed(), "Orbiting relics must hide during Build Mode")
	hud.call("set_build_mode", false)

	# Homestead Interior trophy clearance >=8px & dynamic comfort score
	var interior: Control = hud.get_node("HomesteadInterior") as Control
	var crim_sh: Control = interior.get_node("Room/CrimsonShield") as Control
	var tre_sh: Control = interior.get_node("Room/TreantShield") as Control
	assert_gte(tre_sh.offset_left - crim_sh.offset_right, 8.0, "Crimson and Treant trophy shields must have >=8px gap")
	interior.call("open_interior", 64)
	assert_true((interior.get_node("TopStrip/StatusLabel") as Label).text.contains("COMFORT 64"), "Interior must show live comfort score, not hardcoded 100")
	(interior.get_node("Room/ExitDoorBtn") as TextureButton).emit_signal("pressed")
	assert_false(interior.visible)
	assert_false(get_tree().paused)


func test_v112_cliffs_water_anims_pet_routing_and_right_thumb() -> void:
	var world_scene: PackedScene = load("res://scenes/world/m0_coastal_slice.tscn") as PackedScene
	var world: Node2D = world_scene.instantiate() as Node2D
	add_child_autofree(world)
	await get_tree().process_frame
	await get_tree().process_frame

	# 1. Clean atlases & real TileSet physics collision on cliffs
	var cliff_layer: TileMapLayer = world.get_node("CliffLayer") as TileMapLayer
	assert_gt(cliff_layer.tile_set.get_physics_layers_count(), 0, "Cliff TileSet must define solid physics layer")
	assert_true(ResourceLoader.exists("res://assets/art_sliced/terrain/m0_02_clean_atlas.png"))
	assert_true(ResourceLoader.exists("res://assets/art_sliced/terrain/m5_09_clean_atlas.png"))

	# 2. All 4 heroes support water, combat & dodge animations
	var surv: CharacterBody2D = world.get_node("Entities/Survivor") as CharacterBody2D
	for hi in range(4):
		GameConfig.set_hero(hi)
		var sf: SpriteFrames = (surv.get_node("Sprite") as AnimatedSprite2D).sprite_frames
		assert_true(sf.has_animation(&"attack"), "Hero %d has attack anim" % hi)
		assert_true(sf.has_animation(&"dive"), "Hero %d has dodge/dive anim" % hi)
		surv.call("set_water_mode", "raft")
		sf = (surv.get_node("Sprite") as AnimatedSprite2D).sprite_frames
		assert_true(sf.has_animation(&"raft"), "Hero %d has raft water anim" % hi)
		surv.call("set_water_mode", "none")

	# 3. Companion crosses river without freezing in FOLLOW mode
	var comp := CompanionAgent.new()
	add_child_autofree(comp)
	comp.setup("chubby", Vector2(200.0, -30.0), Vector2(320.0, 152.0), 0)
	comp.state = CompanionAgent.State.FOLLOW
	var start_y: float = comp.position.y
	comp.step_companion(0.2, Vector2(200.0, -90.0), null, false, [])
	assert_lt(comp.position.y, start_y, "Chubby must keep moving across river water in FOLLOW mode")

	# 4. RightActionCluster & widened BuildConfirmPill / padded BuildDrawer
	var hud: CanvasLayer = world.get_node("CoastalHUD") as CanvasLayer
	var rc: Control = hud.get_node("SafeArea/Root/RightActionCluster") as Control
	var pill: Control = hud.get_node("SafeArea/Root/BuildConfirmPill") as Control
	assert_gte(pill.offset_right - pill.offset_left, 120.0, "BuildConfirmPill >= 120px wide")
	var pad: MarginContainer = hud.get_node("SafeArea/Root/BuildDrawer/DrawerPad") as MarginContainer
	assert_gte(pad.get_theme_constant("margin_left"), 10)
	assert_gte(pad.get_theme_constant("margin_right"), 10)
	hud.call("set_build_mode", true)
	assert_false(rc.visible, "RightActionCluster hides during Build Mode")
	hud.call("set_build_mode", false)
	assert_true(rc.visible, "RightActionCluster restores after Build Mode")
