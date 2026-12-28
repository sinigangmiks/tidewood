extends GutTest

## Headless GUT tests for Tidewood v0.4.0 (Milestone 3):
## SpatialHash queries, Wet+Lightning synergy, turret targeting, wall damage+repair,
## XP level-up relic choices, and Crimson Tide Boss phase/HP transitions.


func before_each() -> void:
	SaveManager.reset_world_state(4082026)
	TimeManager.reset_clock(1, 10.5)


func test_spatial_hash_queries_and_nearest() -> void:
	var sh := SpatialHash.new(32.0)
	sh.insert(10, Vector2(100, 100), 8.0)
	sh.insert(20, Vector2(124, 100), 8.0)
	sh.insert(30, Vector2(300, 300), 8.0)

	assert_eq(sh.size(), 3, "Three entities inserted")
	assert_eq(sh.find_nearest(Vector2(102, 100), 40.0), 10, "Nearest should be id 10")
	assert_eq(sh.find_nearest(Vector2(102, 100), 40.0, 10), 20, "Excluding 10 returns 20")
	assert_eq(sh.find_nearest(Vector2(0, 0), 30.0), -1, "No entity within 30px of origin")

	var hits: PackedInt32Array = sh.query_radius(Vector2(110, 100), 28.0)
	assert_eq(hits.size(), 2, "Radius query should return ids 10 and 20")
	assert_true(hits.has(10) and hits.has(20) and not hits.has(30))

	sh.clear()
	assert_eq(sh.size(), 0, "Cleared hash should be empty")


func test_elemental_relic_synergies() -> void:
	var chain: Dictionary = RelicCatalog.compute_synergy(true, true, false, false)
	assert_true(bool(chain["triggered"]), "Wet + Storm Fang triggers synergy")
	assert_eq(str(chain["synergy"]), "chain_lightning")
	assert_almost_eq(float(chain["multiplier"]), 2.2, 0.01)
	assert_eq(int(chain["chains"]), 3)

	var vortex: Dictionary = RelicCatalog.compute_synergy(false, false, true, true)
	assert_true(bool(vortex["triggered"]), "Ember + Wind triggers Firestorm Vortex")
	assert_eq(str(vortex["synergy"]), "firestorm_vortex")
	assert_almost_eq(float(vortex["multiplier"]), 1.85, 0.01)

	var none_res: Dictionary = RelicCatalog.compute_synergy(false, true, false, false)
	assert_false(bool(none_res["triggered"]), "Dry target without wind does not trigger synergy")


func test_turret_targeting_and_canonical_drum() -> void:
	var sh := SpatialHash.new(32.0)
	sh.insert(5, Vector2(200, 150), 10.0)
	sh.insert(9, Vector2(240, 150), 10.0)
	sh.insert(12, Vector2(600, 150), 10.0)

	assert_eq(DefenseManager.pick_target_id(sh, Vector2(180, 150), 120.0), 5, "Ballista locks closest in range")
	assert_eq(DefenseManager.pick_target_id(sh, Vector2(50, 50), 60.0), -1, "Out of range returns -1")

	var drum_def: Dictionary = BuildManager.find_def("rolling_drum")
	assert_false(drum_def.is_empty(), "rolling_drum exists in Defenses category")
	assert_eq(str(drum_def["cat"]), "Defenses")
	assert_true(str(drum_def["icon"]).contains("m3_09b"), "Uses canonical M3-09B sheet")


func test_wall_damage_cracks_and_repair() -> void:
	var tile := Vector2i(18, 10)
	var place_res: Dictionary = BuildManager.place_or_upgrade("wall", tile, 16, Vector2i(20, 9), Vector2i(20, 9), false)
	assert_true(bool(place_res["ok"]))

	# Full HP -> no crack
	var st_full: Dictionary = SaveManager.get_structure(tile)
	assert_eq(BuildManager.get_damage_crack_path(false, float(st_full["hp"]), float(st_full["max_hp"])), "")

	# Light damage -> light crack
	var dmg1: Dictionary = BuildManager.damage_structure(tile, 25.0)
	assert_true(bool(dmg1["ok"]) and not bool(dmg1["destroyed"]))
	var st_mid: Dictionary = SaveManager.get_structure(tile)
	assert_true(BuildManager.get_damage_crack_path(false, float(st_mid["hp"]), float(st_mid["max_hp"])).ends_with("r1_c0.png"))

	# Heavy damage -> heavy crack
	BuildManager.damage_structure(tile, 25.0)
	var st_low: Dictionary = SaveManager.get_structure(tile)
	assert_true(BuildManager.get_damage_crack_path(false, float(st_low["hp"]), float(st_low["max_hp"])).ends_with("r1_c1.png"))

	# Repair restores cleanly
	var rep: Dictionary = BuildManager.repair_structure(tile, 60.0)
	assert_true(bool(rep["ok"]))
	var st_rep: Dictionary = SaveManager.get_structure(tile)
	assert_almost_eq(float(st_rep["hp"]), float(st_rep["max_hp"]), 0.01)

	# Lethal damage destroys wall
	var dmg_kill: Dictionary = BuildManager.damage_structure(tile, 500.0)
	assert_true(bool(dmg_kill["destroyed"]))
	assert_false(SaveManager.has_structure(tile))


func test_xp_level_up_relic_choices() -> void:
	var cm := CombatManager.new()
	add_child_autofree(cm)

	var got_choices: Array[Array] = []
	cm.level_up_ready.connect(func(ch: Array[Dictionary]) -> void:
		got_choices.append(ch)
	)

	var leveled: bool = cm.gain_xp(45)
	assert_true(leveled, "45 XP levels up from Lv 1 (40 XP needed)")
	assert_eq(cm.level, 2)
	assert_eq(got_choices.size(), 1)
	var choices: Array = got_choices[0]
	assert_eq(choices.size(), 3, "Presents 3 Relic Upgrade choices")

	var rarities: Array[String] = []
	for c_var in choices:
		rarities.append(str((c_var as Dictionary)["rarity"]))
	assert_true(rarities.has("common") and rarities.has("rare") and rarities.has("boss"), "Includes Common, Rare, and Boss Relic cards on Lv 2")

	cm.grant_relic("stormfang_totem", Vector2(320, 180))
	assert_gte(int(cm.owned_relics.get("stormfang_totem", 0)), 1)


func test_crimson_boss_phases_and_defeat() -> void:
	var boss := CrimsonBoss.new()
	add_child_autofree(boss)

	var defeated_flag: Array[bool] = [false]
	var last_hp: Array[float] = [0.0]
	boss.hp_changed.connect(func(hv: float, _mv: float, _nm: String) -> void:
		last_hp[0] = hv
	)
	boss.defeated.connect(func(_p: Vector2) -> void:
		defeated_flag[0] = true
	)

	boss.spawn_boss(Vector2(400, 160), 600.0)
	assert_true(boss.is_alive())
	assert_eq(boss.phase, 1)
	assert_almost_eq(last_hp[0], 600.0, 0.01)

	boss.take_damage(320.0)
	assert_eq(boss.phase, 2, "Phase shifts to 2 at <= 50% HP")
	assert_almost_eq(boss.hp, 280.0, 0.01)
	assert_false(defeated_flag[0])

	boss.take_damage(300.0)
	assert_false(boss.is_alive())
	assert_true(defeated_flag[0], "Defeated signal fires cleanly")
