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
	var dock: Control = hud.get_node("SafeArea/Root/QuickDock") as Control
	var cat_strip: Control = hud.get_node("SafeArea/Root/BuildCatStrip") as Control
	var drawer: Control = hud.get_node("SafeArea/Root/BuildDrawer") as Control

	hud.call("set_build_mode", true)
	assert_false(top_left.visible, "Build Mode must hide TopLeftCluster")
	assert_false(top_right.visible, "Build Mode must hide TopRightMedallions")
	assert_false(dock.visible, "Build Mode must hide QuickDock")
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
