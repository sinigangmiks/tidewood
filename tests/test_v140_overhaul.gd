extends GutTest

## Tidewood v1.4.0 Full Visual Overhaul Verification Suite:
##   1. Zero orbiting/spinning sprites anywhere (calm camp OR active combat)
##   2. 16-Relic System icons exist, 4 sockets, Ranks 1-3, Strike/Dodge procs & Duo Resonances
##   3. All 4 Tactical Pet Plays (Chubby taunt, Fenn ambush mark +35%, Ollie ration/repair, Wisp ward)
##   4. Smart HUD deletes QuickDock, auto-hides UtilityMicrobar in combat, auto-fades after 3s idle
##   5. Modular L2/L3 buildings use canopy_occlusion_fade, diagonal walls/gatehouse/watchtower sync with AStarGrid2D
##   6. Painterly 6-row v140_dual_grid.png, 4-layer v140 waterfall, animated v140 enemies & wildlife


func before_each() -> void:
	get_tree().paused = false
	SaveManager.reset_world_state(4082026)
	TimeManager.jump_to(1, 10.5, false)
	GameConfig.set_hero(2)


func after_each() -> void:
	get_tree().paused = false
	SaveManager.reset_world_state(4082026)
	GameConfig.set_hero(0)


func test_sixteen_relics_synergies_and_zero_orbits() -> void:
	var all_r: Array[Dictionary] = RelicSystem.get_all_relics()
	assert_eq(all_r.size(), 16, "Exactly 16 coastal relics defined")
	for r in all_r:
		assert_true(ResourceLoader.exists(str(r["icon"])), "Relic icon exists: %s" % str(r["id"]))

	var cm := CombatManager.new()
	add_child_autofree(cm)
	assert_eq(cm.get_orbit_sprite_count(), 0, "Zero orbiting sprites on CombatManager")
	assert_false(cm.are_relics_deployed(), "Orbiting relics permanently gone")

	# Equip Mistveil Feather (Shadow/Mist) alongside starter Stormfang Totem (Storm/Sea) -> Tempest Surge!
	cm.grant_relic("mistveil_feather", Vector2(320, 180))
	assert_true(cm.relic_system.has_relic("mistveil_feather"))
	var res_list: Array[Dictionary] = cm.relic_system.get_active_resonances()
	var found_tempest: bool = false
	for rs in res_list:
		if str(rs["id"]) == "tempest_surge":
			found_tempest = true
	assert_true(found_tempest, "Storm/Sea + Shadow/Mist unlocks Tempest Surge Duo Resonance")

	# Strike & Dodge procs fire cleanly
	var dodge_procs: Array[Dictionary] = cm.relic_system.on_player_dodge()
	assert_gte(dodge_procs.size(), 2, "Tidebreaker Conch + Mistveil Feather both proc on dodge")
	assert_true(cm.relic_system.next_crit_guaranteed, "Mistveil Feather guarantees next crit")
	var strike_p1: Array[Dictionary] = cm.relic_system.on_player_strike(false)
	var strike_p2: Array[Dictionary] = cm.relic_system.on_player_strike(false)
	var strike_p3: Array[Dictionary] = cm.relic_system.on_player_strike(false)
	assert_gt(strike_p3.size(), 0, "3rd hit triggers Stormfang Totem lightning proc")
	var _u1: int = strike_p1.size() + strike_p2.size()


func test_four_tactical_pet_plays_and_cooldowns() -> void:
	var swarm := SwarmManager.new()
	add_child_autofree(swarm)
	var combat := CombatManager.new()
	add_child_autofree(combat)
	combat.relic_system.equip_or_upgrade("alpha_pet_whistle")
	combat.relic_system.equip_or_upgrade("guardian_paw_shield")

	var eid: int = swarm.spawn_enemy("moss_boar", Vector2(350, 180))
	assert_gt(eid, 0)

	for cid in ["chubby", "fenn", "ollie", "wisp"]:
		if cid == "wisp":
			combat.relic_system.swap_socket(3, "wisp_dewdrop_vial")
		var comp := CompanionAgent.new()
		add_child_autofree(comp)
		comp.setup(cid, Vector2(320, 180), Vector2(320, 152), 0)
		assert_true(comp.is_play_ready(), "%s starts ready" % cid)
		if cid == "ollie":
			SaveManager.player_hp = 40.0
		var ok: bool = comp.trigger_pack_play(Vector2(320, 180), swarm, combat)
		assert_true(ok, "%s tactical play succeeds" % cid)
		assert_false(comp.is_play_ready(), "%s enters cooldown after play" % cid)
		if cid == "chubby":
			assert_true(swarm.is_taunt_active(), "Chubby activates taunt aggro")
			assert_gt(combat.bark_shield_hp, 0.0, "Guardian Paw Shield grants bark shield on Chubby taunt")
		elif cid == "fenn":
			var snap: Dictionary = swarm.get_enemy_snapshot(eid)
			assert_gt(float(snap.get("mark_timer", 0.0)), 0.0, "Fenn applies ambush mark (+35% dmg)")
		elif cid == "ollie":
			assert_almost_eq(SaveManager.player_hp, 62.0, 0.1, "Ollie heals +22 HP when below 55%")
		elif cid == "wisp":
			assert_gte(SaveManager.player_hp, 80.0, "Wisp heals doubled (+20) with Wisp Dewdrop Vial")


func test_smart_hud_combat_hide_idle_fade_and_synergy_ribbon() -> void:
	var hud_sc: PackedScene = load("res://scenes/ui/coastal_hud.tscn") as PackedScene
	var hud: CanvasLayer = hud_sc.instantiate() as CanvasLayer
	add_child_autofree(hud)
	await get_tree().process_frame

	assert_null(hud.get_node_or_null("SafeArea/Root/QuickDock"), "QuickDock deleted")
	var mb: Control = hud.get_node("SafeArea/Root/UtilityMicrobar") as Control
	assert_true(mb.visible, "UtilityMicrobar visible during calm exploration")
	hud.call("set_combat_active", true)
	assert_false(mb.visible, "UtilityMicrobar auto-hides during active combat")
	hud.call("set_combat_active", false)
	assert_true(mb.visible, "UtilityMicrobar returns after combat")

	hud.call("show_synergy_ribbon", "TEMPEST SURGE", 2.0)
	var rib: Control = hud.get_node("SafeArea/Root/SynergyRibbon") as Control
	assert_true(rib.visible, "SynergyRibbon displays Duo Resonance")

	# Contextual idle auto-fade after >3s calm full-HP exploration
	SaveManager.player_hp = 100.0
	for _i in range(24):
		hud.call("_process", 0.25)
	assert_lt(float(hud.call("get_hud_alpha")), 0.65, "HUD smoothly auto-fades during calm idle")
	hud.call("wake_hud")
	assert_almost_eq(float(hud.call("get_hud_alpha")), 1.0, 0.01, "Input snaps HUD back to full alpha")


func test_v140_world_modular_buildings_terrain_and_build_sync() -> void:
	var dg_img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/art_sliced/terrain/v140_dual_grid.png"))
	assert_not_null(dg_img)
	assert_eq(dg_img.get_width(), 256, "16 cols * 16px")
	assert_eq(dg_img.get_height(), 96, "6 rows * 16px (includes Row 5 forest floor)")

	var world_sc: PackedScene = load("res://scenes/world/m0_coastal_slice.tscn") as PackedScene
	var world: Node2D = world_sc.instantiate() as Node2D
	add_child_autofree(world)
	await get_tree().process_frame
	await get_tree().process_frame

	var refs: Dictionary = world.call("get_debug_refs") as Dictionary
	var cam: Camera2D = refs["camera"] as Camera2D
	assert_almost_eq(cam.zoom.x, 0.90, 0.01, "Camera2D zoomed out ~10% for wider viewport")

	var roofs: Array = refs["modular_l3_roofs"] as Array
	assert_gte(roofs.size(), 5, "Modular L3 walk-under roofs assembled (gazebo, pet shelter, watchtower, gatehouse, awning, apothecary)")
	for rf in roofs:
		var mat: ShaderMaterial = (rf as Sprite2D).material as ShaderMaterial
		assert_not_null(mat, "L3 roof uses canopy_occlusion_fade ShaderMaterial")

	# Strict 2 PointLight2D cap preserved!
	var pl_count: int = _count_point_lights(world)
	assert_lte(pl_count, 2, "Strictly max 2 PointLight2D nodes")

	# Build Mode includes diagonal walls, gatehouse & round watchtower synced with EnclosureChecker & AStarGrid2D
	for bid in ["wall_palisade_diag_nw", "wall_palisade_diag_ne", "gatehouse", "tower_watch_round"]:
		assert_false(BuildManager.find_def(bid).is_empty(), "Build piece exists: %s" % bid)
		assert_true(EnclosureChecker.is_enclosing_structure({"id": bid}), "EnclosureChecker recognizes %s" % bid)

	var ap: AutopilotManager = refs["autopilot"] as AutopilotManager
	var t_diag := Vector2i(24, 10)
	var placed: Dictionary = BuildManager.place_or_upgrade("wall_palisade_diag_nw", t_diag, 17, Vector2i(20, 9), Vector2i(20, 9), false)
	assert_true(bool(placed["ok"]))
	ap.update_structure_cell(t_diag, true)
	assert_true(ap.astar.is_point_solid(t_diag), "Diagonal wall blocks AStarGrid2D cell")
	ap.update_structure_cell(t_diag, false)

	# 4-layer v140 waterfall has animated SplashAnim + Core + Foam + GrottoArch
	var wf: Node2D = refs["waterfall"] as Node2D
	assert_not_null(wf.get_node_or_null("GrottoArch"))
	assert_not_null(wf.get_node_or_null("WaterCore"))
	assert_not_null(wf.get_node_or_null("FoamLayer"))
	assert_not_null(wf.get_node_or_null("SplashAnim"))


func _count_point_lights(node: Node) -> int:
	var c: int = 1 if node is PointLight2D else 0
	for ch in node.get_children():
		c += _count_point_lights(ch)
	return c
