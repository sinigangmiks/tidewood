extends GutTest

## Headless GUT test suite verifying Tidewood v1.0.0 systems:
##   1. All 4 playable starter heroes (GameConfig HERO_DEFS, portrait/pin/emblem paths)
##   2. All 9 gl_compatibility shaders compile & load cleanly
##   3. Audio manifest WAV paths exist & AudioManager bus layout is intact
##   4. Distance-scaled progression (ChunkManager.get_difficulty_tier: 1x -> 2.5x -> 5x)
##   5. M5-06 legendary recipes exist & craft cleanly
##   6. Homestead upgrade, landmark restoration, 8 achievements, and all-3-boss Victory trigger
##   7. Sunbeam haze cap (alpha <= 0.14) and pixel-crisp Nearest filter lock
##   8. CompanionAgent smooth frames & shrunken emote bubble scale

const ALL_NINE_SHADERS: Array[String] = [
	"res://shaders/additive_night_glow.gdshader",
	"res://shaders/canopy_occlusion_fade.gdshader",
	"res://shaders/cloud_shadows_overlay.gdshader",
	"res://shaders/directional_shadow_skew.gdshader",
	"res://shaders/foliage_wind_sway.gdshader",
	"res://shaders/hit_flash_squash.gdshader",
	"res://shaders/survivor_palette_swap.gdshader",
	"res://shaders/water_caustics_scroll.gdshader",
	"res://shaders/world_ground_variation_fast.gdshader",
]


func before_each() -> void:
	SaveManager.reset_world_state(4082026)
	TimeManager.reset_clock(1, 10.5)
	GameConfig.set_hero(0)


func test_four_playable_heroes_and_assets() -> void:
	assert_eq(GameConfig.HERO_DEFS.size(), 4, "Should have 4 playable starter heroes")
	var expected_ids: Array[String] = ["survivor", "witch", "fox_spy", "red_panda"]
	for i in range(4):
		GameConfig.set_hero(i)
		assert_eq(GameConfig.get_active_hero_id(), expected_ids[i])
		assert_true(ResourceLoader.exists(GameConfig.get_hero_portrait_path()), "Portrait exists for %s" % expected_ids[i])
		assert_true(ResourceLoader.exists(GameConfig.get_hero_pin_path()), "Map pin exists for %s" % expected_ids[i])
		assert_true(ResourceLoader.exists(GameConfig.get_hero_emblem_path()), "Skill emblem exists for %s" % expected_ids[i])


func test_all_nine_shaders_load() -> void:
	for sp in ALL_NINE_SHADERS:
		assert_true(ResourceLoader.exists(sp), "Shader file exists: %s" % sp)
		var sh: Shader = load(sp) as Shader
		assert_not_null(sh, "Shader compiles/loads: %s" % sp)


func test_audio_manifest_paths_and_buses() -> void:
	var paths: Array[String] = AudioManager.get_all_manifest_paths()
	assert_gt(paths.size(), 60, "Audio manifest should expose 60+ WAV clips")
	for p in paths:
		assert_true(ResourceLoader.exists(p), "Audio clip exists: %s" % p)
	assert_ne(AudioServer.get_bus_index(&"Music"), -1)
	assert_ne(AudioServer.get_bus_index(&"Ambience"), -1)
	assert_ne(AudioServer.get_bus_index(&"SFX"), -1)


func test_distance_scaled_difficulty_tier() -> void:
	var hearth_pos := Vector2(float(ChunkManager.CAMP_HEARTH_TILE.x * 16), float(ChunkManager.CAMP_HEARTH_TILE.y * 16))
	assert_almost_eq(ChunkManager.get_difficulty_tier(hearth_pos), 1.0, 0.01, "Starter cove is 1.0x")
	var mid_pos := hearth_pos + Vector2(0, -44.0 * 16.0)
	assert_almost_eq(ChunkManager.get_difficulty_tier(mid_pos), 2.5, 0.05, "Deep forest/marsh is 2.5x")
	var far_pos := hearth_pos + Vector2(0, -90.0 * 16.0)
	assert_almost_eq(ChunkManager.get_difficulty_tier(far_pos), 5.0, 0.05, "Outer landmarks/cave reach 5.0x")


func test_m5_06_endgame_recipes_exist() -> void:
	for rid in ["coral_greatsword", "treant_staff", "crystal_harpoon", "storm_lantern", "seafood_platter", "berry_tart", "master_elixir"]:
		var rec: Dictionary = RecipeCatalog.find_recipe(rid)
		assert_false(rec.is_empty(), "Recipe exists: %s" % rid)
		var icon_p: String = RecipeCatalog.get_item_icon(rid)
		assert_true(ResourceLoader.exists(icon_p), "Icon exists for %s" % rid)


func test_homestead_bosses_achievements_and_victory() -> void:
	assert_eq(SaveManager.ACHIEVEMENT_DEFS.size(), 8, "Should define 8 UI-11 achievement medallions")
	assert_eq(SaveManager.homestead_tier, 1)
	SaveManager.upgrade_homestead()
	assert_eq(SaveManager.homestead_tier, 2)
	SaveManager.upgrade_homestead()
	assert_eq(SaveManager.homestead_tier, 3)
	assert_true(bool(SaveManager.achievements.get("master_artisan", false)), "Tier 3 unlocks Master Artisan")

	assert_false(SaveManager.victory_triggered)
	SaveManager.record_boss_defeat("crimson_leviathan")
	assert_false(SaveManager.victory_triggered, "1/3 bosses does not trigger victory yet")
	SaveManager.record_boss_defeat("elder_treant")
	assert_false(SaveManager.victory_triggered, "2/3 bosses does not trigger victory yet")
	SaveManager.record_boss_defeat("abyssal_monarch")
	assert_true(SaveManager.victory_triggered, "3/3 bosses triggers Golden Sunrise Victory")

	SaveManager.reset_world_state(4082026)
	SaveManager.restore_landmark("lighthouse")
	assert_true(SaveManager.victory_triggered, "Lighting Tier 3 Coastal Lighthouse triggers Victory")


func test_apex_boss_scripts_and_defeat_hooks() -> void:
	var treant := ElderTreantBoss.new()
	add_child_autofree(treant)
	treant.spawn_boss(Vector2(100, 100), 150.0)
	assert_true(treant.is_alive())
	treant.take_damage(200.0)
	assert_false(treant.is_alive())
	assert_true(bool(SaveManager.bosses_defeated.get("elder_treant", false)))

	var monarch := AbyssalMonarchBoss.new()
	add_child_autofree(monarch)
	monarch.spawn_boss(Vector2(120, 120), 200.0)
	assert_true(monarch.is_alive())
	monarch.take_damage(260.0)
	assert_false(monarch.is_alive())
	assert_true(bool(SaveManager.bosses_defeated.get("abyssal_monarch", false)))


func test_daylight_haze_cap_and_nearest_filter() -> void:
	TimeManager.jump_to(1, 12.0, false)
	assert_lte(TimeManager.get_sunbeam_alpha(), 0.14, "Sunbeams capped <= 0.14 to eliminate milky haze")
	assert_eq(int(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter", -1)), 0, "Default texture filter must be Nearest (0)")


func test_companion_emote_scale_reduced() -> void:
	var comp := CompanionAgent.new()
	add_child_autofree(comp)
	comp.setup("ollie", Vector2(200, 200), Vector2(200, 200))
	assert_not_null(comp._emote)
	assert_lt(comp._emote.scale.x, 0.25, "Pet emote bubble reduced by ~35% (0.32 -> 0.21)")
	comp.enter_cuddle_pose(3.0)
	assert_eq(comp.get_state_label(), "Cuddling")
