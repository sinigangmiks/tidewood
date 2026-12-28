extends Node2D

## Tidewood v1.0.0 — 6-Layer Cinematic 2D Open World + Milestone 5 Endgame.
## Shaders active (all gl_compatibility safe):
##   1. world_ground_variation_fast.gdshader (ground mottling, PNW emerald-olive)
##   2. water_caustics_scroll.gdshader       (scrolling coastal water caustics)
##   3. directional_shadow_skew.gdshader     (dynamic sun / Hearth shadows)
##   4. foliage_wind_sway.gdshader           (gentle breeze on bushes/trees)
##   5. hit_flash_squash.gdshader            (tactile hit juice)
##   6. canopy_occlusion_fade.gdshader       (split redwood overhead canopies fade to 0.34)
##   7. cloud_shadows_overlay.gdshader       (soft drifting daytime clouds)
##   8. additive_night_glow.gdshader         (cabin windows, rune arch, lighthouse, beacons)
##   9. survivor_palette_swap.gdshader       (default Coastal Survivor HSV customization)
## Also wires 4 playable heroes & skills, smooth M4-11..M4-15 pets + Whistle,
## enterable M2-12/M2-13 Homestead Cabin, M2-11 camp automation props, M5-08 landmark
## restorations, M2-10 Tier 3 Coastal Lighthouse, Sea Cave Grotto mobs (M5-05),
## all 3 Apex Bosses (Reef Leviathan, Elder Treant, Abyssal Monarch) with M5-07 telegraphs,
## M1-11 lightning/whirlpools, BGM/Ambience switching, and UI-12 Victory Sunrise!

const TILE_PX: int = 16
const ATLAS_WATER_PATH: String = "res://assets/art_sliced/terrain/m0_01_tiles/m0_01_seamless_atlas.png"
const ATLAS_GROUND_PATH: String = "res://assets/art_sliced/terrain/m0_02_clean_atlas.png"
const ATLAS_M407_PATH: String = "res://assets/art_sliced/terrain/m4_07_atlas.png"
const ATLAS_M502_PATH: String = "res://assets/art_sliced/terrain/m5_02_atlas.png"
const ATLAS_M509_PATH: String = "res://assets/art_sliced/terrain/m5_09_clean_atlas.png"
const ATLAS_DUAL_GRID_PATH: String = "res://assets/art_sliced/terrain/v140_dual_grid.png"
const OCEAN_FIELD_MIN_X: int = -64
const OCEAN_FIELD_MIN_Y: int = -48
const OCEAN_FIELD_W: int = 192
const OCEAN_FIELD_H: int = 96

const HEARTH_POS: Vector2 = Vector2(320.0, 152.0)
const HEARTH_TILE: Vector2i = Vector2i(20, 9)
const HOMESTEAD_POS: Vector2 = Vector2(204.0, 134.0)
const RELIC_ALTAR_POS: Vector2 = Vector2(394.0, 154.0)
const GAZEBO_POS: Vector2 = Vector2(268.0, 114.0)
const GATEHOUSE_POS: Vector2 = Vector2(312.0, 62.0)
const FORGE_POS: Vector2 = Vector2(246.0, 184.0)
const PET_SHELTER_POS: Vector2 = Vector2(168.0, 192.0)
const WATCHTOWER_POS: Vector2 = Vector2(552.0, 124.0)
const STARTER_CHEST_TILE: Vector2i = Vector2i(15, 9)
const STARTER_CHEST_POS: Vector2 = Vector2(248.0, 156.0)
const LIGHTHOUSE_POS: Vector2 = Vector2(584.0, 148.0)
const CAMP_WAYSTONE_TILE: Vector2i = Vector2i(15, 11)
const NORTH_WAYSTONE_TILE: Vector2i = Vector2i(22, -7)
const TRADER_MERCHANT_POS: Vector2 = Vector2(492.0, 196.0)
const TRADER_HERBALIST_POS: Vector2 = Vector2(520.0, 196.0)
const TRADER_STALL_POS: Vector2 = Vector2(506.0, 178.0)
const SEA_CAVE_ENTRANCE_POS: Vector2 = Vector2(424.0, -390.0)
const CRIMSON_BOSS_ARENA_POS: Vector2 = Vector2(692.0, 214.0)
const TREANT_BOSS_ARENA_POS: Vector2 = Vector2(312.0, -210.0)
const ABYSSAL_BOSS_ARENA_POS: Vector2 = Vector2(424.0, -366.0)
const PROP_MUTE: Color = Color(0.93, 0.92, 0.90, 1.0)
const CHUNKS_PER_FRAME: int = 2

const FLOOR_IDS: Array[String] = ["floor_redwood", "floor_driftwood", "floor_cobble", "floor_reed"]
const STATION_TO_PILLAR: Dictionary = {
	"workbench": "Tools",
	"furnace": "Refine",
	"cooking_pot": "Cooking",
	"alchemy_table": "Alchemy",
	"rune_anvil": "Refine",
}
const PROMPT_TEXTURES: Dictionary = {
	"gather": "res://assets/art_sliced/vfx/m4_09/r2_c0.png",
	"talk": "res://assets/art_sliced/vfx/m4_09/r2_c1.png",
	"boat": "res://assets/art_sliced/vfx/m4_09/r2_c2.png",
	"travel": "res://assets/art_sliced/vfx/m4_09/r2_c3.png",
}

@onready var water_layer: TileMapLayer = $WaterLayer
@onready var ground_layer: TileMapLayer = $GroundLayer
@onready var cliff_layer: TileMapLayer = $CliffLayer
@onready var floor_layer: TileMapLayer = $FloorLayer
@onready var clutter_layer: TileMapLayer = $ClutterLayer
@onready var entities: Node2D = $Entities
@onready var survivor: CharacterBody2D = $Entities/Survivor
@onready var hearth: StaticBody2D = $Entities/CampfireHearth
@onready var sunbeams_group: Node2D = $Sunbeams
@onready var atmosphere: Node2D = $Atmosphere
@onready var fireflies: CPUParticles2D = $Atmosphere/Fireflies
@onready var storm_rain: CPUParticles2D = $Atmosphere/StormRain
@onready var storm_embers: CPUParticles2D = $Atmosphere/StormEmbers
@onready var coastal_mist: CPUParticles2D = $Atmosphere/CoastalMist
@onready var pine_needles: CPUParticles2D = $Atmosphere/PineNeedles
@onready var world_modulate: CanvasModulate = $WorldModulate
@onready var vignette_rect: TextureRect = $VignetteLayer/Vignette
@onready var camera: Camera2D = $Entities/Survivor/Camera2D
@onready var hud: CanvasLayer = $CoastalHUD

var _chunk_manager: ChunkManager = ChunkManager.new()
var _autopilot: AutopilotManager = AutopilotManager.new()
var _swarm_manager: SwarmManager = null
var _combat_manager: CombatManager = null
var _defense_manager: DefenseManager = null
var _hitbox_system: HitboxSystem = null
var _hit_feel: HitFeel = null
var _waterfall_node: Node2D = null
var _crimson_boss: CrimsonBoss = null
var _treant_boss: ElderTreantBoss = null
var _abyssal_boss: AbyssalMonarchBoss = null
var _boss_spawned_for_day: int = -1
var _wave_spawned_for_day: int = -1

# 6-Layer Cinematic Shader Materials & Nodes
var _ground_var_mat: ShaderMaterial = null
var _caustics_mat: ShaderMaterial = null
var _ocean_25d_mat: ShaderMaterial = null
var _ocean_field_sprite: Sprite2D = null
var _ocean_depth_tex: ImageTexture = null
var _dg_grass_layer: TileMapLayer = null
var _dg_riverbank_layer: TileMapLayer = null
var _dg_dirt_layer: TileMapLayer = null
var _dg_forest_layer: TileMapLayer = null
var _dg_tileset: TileSet = null
var _modular_l3_roofs: Array[Sprite2D] = []
var _relic_crystal_sprite: Sprite2D = null
var _swaying_lanterns: Array[Sprite2D] = []
var _lantern_sway_tex: Array[Texture2D] = []
var _lantern_sway_t: float = 0.0
var _north_gate_open: bool = false
var _north_gate_door: Sprite2D = null
var _north_gate_col: CollisionShape2D = null
var _north_gate_tex: Array[Texture2D] = []
var _forge_smoke_spr: Sprite2D = null
var _forge_smoke_tex: Array[Texture2D] = []
var _forge_smoke_t: float = 0.0
var _world_clock_t: float = 0.0
var _in_combat_flag: bool = false
var _cam_lookahead: Vector2 = Vector2.ZERO
var _shadow_skew_mat: ShaderMaterial = null
var _foliage_sway_mat: ShaderMaterial = null
var _canopy_fade_mat: ShaderMaterial = null
var _cloud_shadow_mat: ShaderMaterial = null
var _glow_warm_mat: ShaderMaterial = null
var _glow_cyan_mat: ShaderMaterial = null
var _trader_lantern_glow: Sprite2D = null
var _prompt_tex_cache: Dictionary = {}
var _temp_vfx_cache: Dictionary = {}
var _homestead_tex_cache: Array[Texture2D] = []
var _homestead_emit_cache: Array[Texture2D] = []
var _lighthouse_tex_cache: Array[Texture2D] = []
var _last_homestead_state_key: String = ""
var _chunk_load_queue: Array[Vector2i] = []
var _gated_camp_zones: Array[String] = []
var _last_near_hearth: bool = true
var _comfort_score: int = 25
var _overhead_canopies: Node2D = null
var _caustics_overlay: Sprite2D = null
var _cloud_overlay: ColorRect = null
var _horizon_parallax: Node2D = null
var _homestead_sprite: Sprite2D = null
var _homestead_emit: Sprite2D = null
var _lighthouse_sprite: Sprite2D = null
var _lighthouse_emit: Sprite2D = null
var _lightning_bolt: Sprite2D = null
var _lightning_timer: float = 0.0
var _whirlpool_sprite: AnimatedSprite2D = null
var _hero_projectiles: Array[Dictionary] = []
var _hazard_telegraphs: Array[Dictionary] = []

var _loaded_chunk_containers: Dictionary = {}
var _chunk_water_cells: Dictionary = {}
var _harvest_nodes: Array[HarvestNode] = []
var _structure_nodes: Dictionary = {}
var _gate_entries: Dictionary = {}
var _waystone_sprites: Dictionary = {}
var _camp_waystone_node: Node2D = null
var _gated_camp_props: Array[Node2D] = []
var _companions: Array[CompanionAgent] = []
var _prompt_badge: Sprite2D = null
var _focus_pill: PanelContainer = null
var _focus_pill_lbl: Label = null
var _focus_ring: Node2D = null
var _focus_pulse_t: float = 0.0
var _local_grid: Node2D = null
var _vfx_temp: Array[Dictionary] = []
var _last_center_chunk: Vector2i = Vector2i(999999, 999999)
var _last_tide: int = -1
var _autopilot_action_cd: float = 0.0
var _portrait_sync_timer: float = 0.0

var _enclosure_result: Dictionary = {"enclosed": false, "interior_tiles": [], "perimeter_tiles": [], "hit_bound": false}
var _enclosure_dirty: bool = true

var _build_item_id: String = "wall"
var _build_demolish: bool = false
var _build_dragging: bool = false
var _has_pending_tile: bool = false
var _last_drag_tile: Vector2i = Vector2i(-9999, -9999)
var _hover_tile: Vector2i = Vector2i(20, 10)
var _ghost_sprite: Sprite2D = null
var _ghost_piece_preview: Sprite2D = null
var _ghost_border: Line2D = null

var _water_anim_timer: float = 0.0
var _water_frame_idx: int = 0
const WATER_SEQ: Array[int] = [0, 1, 2, 1]
var _sunbeam_base_xs: Array[float] = []
var _sunbeam_time: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_chunk_manager.name = "ChunkManager"
	add_child(_chunk_manager)
	_cache_hot_textures()
	_init_cinematic_shaders()
	_setup_tilesets()
	_setup_layer_overlays()
	_populate_camp_props()
	_setup_homestead_and_camp_life()
	_spawn_islet_landmarks()
	_setup_sunbeams()
	_setup_build_ghost()
	_setup_combat_systems()
	_setup_world_prompt()
	_setup_traders_and_waystones()
	_setup_companions()

	# Sync active-zone AStarGrid2D once world, cliffs, rivers, & placed structures are initialized
	_autopilot.sync_world_grid(SaveManager.world_seed, TimeManager.current_tide, SaveManager.placed_structures, SaveManager.get_item_count("log_raft") > 0)

	# Register real StarterChest inside SaveManager so companions deposit & crafting pulls from it!
	if not SaveManager.has_structure(STARTER_CHEST_TILE):
		SaveManager.set_structure(STARTER_CHEST_TILE, {"id": "chest", "tier": 1, "hp": 100.0, "max_hp": 100.0, "items": {}, "starter": true})

	# True 2D All-Direction open camera (~10% zoomed out for >90% unobstructed framing!)
	camera.limit_left = -1000000
	camera.limit_top = -1000000
	camera.limit_right = 1000000
	camera.limit_bottom = 1000000
	camera.zoom = Vector2(0.90, 0.90)

	survivor.global_position = Vector2(320.0, 184.0)
	hearth.global_position = HEARTH_POS

	survivor.action_triggered.connect(_on_survivor_action)
	survivor.manual_input_detected.connect(_on_manual_input_override)
	survivor.hero_skill_triggered.connect(_on_hero_skill_triggered)
	survivor.hero_attack_vfx_requested.connect(_on_hero_attack_vfx)
	survivor.dodge_triggered.connect(_on_hero_dodge_triggered)
	TimeManager.tide_changed.connect(_on_tide_changed)
	TimeManager.hour_passed.connect(_on_hour_passed)
	TimeManager.phase_changed.connect(_on_phase_changed)
	TimeManager.crimson_tide_started.connect(_on_crimson_tide_started)
	SaveManager.structures_changed.connect(_on_structures_changed)
	SaveManager.map_updated.connect(_refresh_waystone_visuals)

	hud.connect("build_mode_toggled", _on_build_mode_toggled)
	hud.connect("build_selection_changed", _on_build_selection_changed)
	hud.connect("build_confirm_requested", _on_build_confirm_requested)
	hud.connect("build_cancel_requested", _on_build_cancel_requested)
	hud.connect("debug_boss_requested", _on_debug_boss_requested)
	hud.connect("relic_selected", _on_relic_selected)
	hud.connect("autopilot_toggled", _on_autopilot_toggled)
	hud.connect("waystone_travel_requested", _on_waystone_travel_requested)
	hud.connect("hero_skill_requested", func() -> void: survivor.call("trigger_hero_skill"))
	hud.connect("pack_assist_requested", _on_pack_assist_requested)
	hud.connect("whistle_pets_requested", _on_whistle_pets)
	hud.connect("enter_homestead_requested", _on_enter_homestead)
	var interior_node: Node = hud.get_node_or_null("HomesteadInterior")
	if interior_node != null and interior_node.has_signal("rest_requested"):
		interior_node.connect("rest_requested", func() -> void:
			if _swarm_manager != null:
				_swarm_manager.despawn_nocturnal()
		)

	hud.call("bind_world", survivor, hearth)
	hud.call("set_xp_state", _combat_manager.xp, _combat_manager.xp_to_next, _combat_manager.level)
	hud.call("set_relic_sockets", _combat_manager.relic_system.equipped_sockets)
	_update_streamed_chunks(true)
	_rebuild_all_placed_visuals()
	_recompute_enclosure_and_comfort()
	_refresh_homestead_visuals()
	_apply_lighting()
	AudioManager.start_ambience()
	AudioManager.play_bgm("night" if TimeManager.current_phase == TimeManager.Phase.NIGHT else "day")


func _exit_tree() -> void:
	if get_tree() != null:
		get_tree().paused = false
	if TimeManager.tide_changed.is_connected(_on_tide_changed):
		TimeManager.tide_changed.disconnect(_on_tide_changed)
	if TimeManager.hour_passed.is_connected(_on_hour_passed):
		TimeManager.hour_passed.disconnect(_on_hour_passed)
	if TimeManager.phase_changed.is_connected(_on_phase_changed):
		TimeManager.phase_changed.disconnect(_on_phase_changed)
	if TimeManager.crimson_tide_started.is_connected(_on_crimson_tide_started):
		TimeManager.crimson_tide_started.disconnect(_on_crimson_tide_started)
	if SaveManager.structures_changed.is_connected(_on_structures_changed):
		SaveManager.structures_changed.disconnect(_on_structures_changed)
	if SaveManager.map_updated.is_connected(_refresh_waystone_visuals):
		SaveManager.map_updated.disconnect(_refresh_waystone_visuals)
	AudioManager.stop_ambience()


func _cache_hot_textures() -> void:
	for k_var in PROMPT_TEXTURES.keys():
		var p: String = str(PROMPT_TEXTURES[k_var])
		if ResourceLoader.exists(p):
			_prompt_tex_cache[str(k_var)] = load(p) as Texture2D
	for i in range(4):
		var m4_p: String = "res://assets/art_sliced/vfx/m4_09/r1_c%d.png" % i
		if ResourceLoader.exists(m4_p):
			_temp_vfx_cache["m4_09:1:%d" % i] = load(m4_p) as Texture2D
		var m11_p: String = "res://assets/art_sliced/vfx/m1_11/r0_c%d.png" % i
		if ResourceLoader.exists(m11_p):
			_temp_vfx_cache["m1_11:0:%d" % i] = load(m11_p) as Texture2D
	for i in range(3):
		_homestead_tex_cache.append(load("res://assets/art_sliced/base/m2_12/cabin_%d.png" % i) as Texture2D)
		_homestead_emit_cache.append(load("res://assets/art_sliced/base/m2_12/cabin_%d_emit.png" % i) as Texture2D)
	_lighthouse_tex_cache.append(load("res://assets/art_sliced/base/m2_10/r2_c0.png") as Texture2D)
	_lighthouse_tex_cache.append(load("res://assets/art_sliced/base/m2_10/r2_c1.png") as Texture2D)


func _init_cinematic_shaders() -> void:
	# 1. Ground variation mottling (calm Layer 0 stage: saturation ~0.78, soft tile contrast)
	_ground_var_mat = ShaderMaterial.new()
	_ground_var_mat.shader = load("res://shaders/world_ground_variation_fast.gdshader") as Shader
	var mottle_tex: Texture2D = load("res://assets/runtime/textures/ground_mottle_noise_seamless.png") as Texture2D
	_ground_var_mat.set_shader_parameter("mottle_tex", mottle_tex)
	_ground_var_mat.set_shader_parameter("tile_size_px", 16.0)
	_ground_var_mat.set_shader_parameter("mottle_scale", 0.008)
	_ground_var_mat.set_shader_parameter("mottle_strength", 0.06)
	_ground_var_mat.set_shader_parameter("block_variant_chance", 0.0)
	_ground_var_mat.set_shader_parameter("block_variant_strength", 0.0)
	_ground_var_mat.set_shader_parameter("saturation", 0.88)
	_ground_var_mat.set_shader_parameter("brightness_scale", 0.96)
	_ground_var_mat.set_shader_parameter("warm_patch_tint", Color(1.01, 0.99, 0.94, 1.0))
	_ground_var_mat.set_shader_parameter("cool_patch_tint", Color(0.92, 0.95, 0.94, 1.0))
	ground_layer.material = _ground_var_mat
	water_layer.modulate = Color(0.94, 0.96, 0.98, 1.0)
	cliff_layer.modulate = Color(0.92, 0.92, 0.90, 1.0)

	# 2. Water caustics scroll (kept for shader ref compatibility) & 2.5D Coastal Ocean Shader
	_caustics_mat = ShaderMaterial.new()
	_caustics_mat.shader = load("res://shaders/water_caustics_scroll.gdshader") as Shader
	_caustics_mat.set_shader_parameter("caustic_color", Color(0.68, 0.92, 0.96, 1.0))
	_caustics_mat.set_shader_parameter("intensity", 0.28)
	_caustics_mat.set_shader_parameter("world_scale", 0.015)

	_ocean_25d_mat = ShaderMaterial.new()
	_ocean_25d_mat.shader = load("res://shaders/coastal_ocean_25d.gdshader") as Shader
	_ocean_25d_mat.set_shader_parameter("caustics_tex", load("res://assets/runtime/textures/water_caustics_seamless.png") as Texture2D)
	_ocean_25d_mat.set_shader_parameter("field_origin_world", Vector2(float(OCEAN_FIELD_MIN_X * TILE_PX), float(OCEAN_FIELD_MIN_Y * TILE_PX)))
	_ocean_25d_mat.set_shader_parameter("field_size_world", Vector2(float(OCEAN_FIELD_W * TILE_PX), float(OCEAN_FIELD_H * TILE_PX)))
	_rebuild_ocean_depth_texture(TimeManager.current_tide)

	# 3. Directional shadow skew
	_shadow_skew_mat = ShaderMaterial.new()
	_shadow_skew_mat.shader = load("res://shaders/directional_shadow_skew.gdshader") as Shader
	_shadow_skew_mat.set_shader_parameter("shadow_skew", Vector2(0.45, 0.14))
	_shadow_skew_mat.set_shader_parameter("shadow_strength", 0.36)

	# 4. Foliage wind sway
	_foliage_sway_mat = ShaderMaterial.new()
	_foliage_sway_mat.shader = load("res://shaders/foliage_wind_sway.gdshader") as Shader
	_foliage_sway_mat.set_shader_parameter("wind_speed", 1.55)
	_foliage_sway_mat.set_shader_parameter("wind_strength", 1.2)
	_foliage_sway_mat.set_shader_parameter("pixel_snap", true)

	# 5. Overhead canopy occlusion fade (0.32 alpha when hero stands behind)
	_canopy_fade_mat = ShaderMaterial.new()
	_canopy_fade_mat.shader = load("res://shaders/canopy_occlusion_fade.gdshader") as Shader
	_canopy_fade_mat.set_shader_parameter("fade_radius_px", 50.0)
	_canopy_fade_mat.set_shader_parameter("min_alpha", 0.32)
	_canopy_fade_mat.set_shader_parameter("wind_strength", 0.8)

	# 7. Cloud shadows overlay
	_cloud_shadow_mat = ShaderMaterial.new()
	_cloud_shadow_mat.shader = load("res://shaders/cloud_shadows_overlay.gdshader") as Shader
	_cloud_shadow_mat.set_shader_parameter("cloud_opacity", 0.12)
	_cloud_shadow_mat.set_shader_parameter("world_scale", 0.0028)

	# 8. Additive night glow (warm fire flicker + cyan rune breathing)
	_glow_warm_mat = ShaderMaterial.new()
	_glow_warm_mat.shader = load("res://shaders/additive_night_glow.gdshader") as Shader
	_glow_warm_mat.set_shader_parameter("glow_color", Color(1.0, 0.78, 0.42, 1.0))
	_glow_warm_mat.set_shader_parameter("pulse_mode", 0)
	_glow_warm_mat.set_shader_parameter("glow_intensity", 1.15)
	_glow_warm_mat.set_shader_parameter("night_ramp", 0.0)

	_glow_cyan_mat = ShaderMaterial.new()
	_glow_cyan_mat.shader = load("res://shaders/additive_night_glow.gdshader") as Shader
	_glow_cyan_mat.set_shader_parameter("glow_color", Color(0.32, 0.94, 0.96, 1.0))
	_glow_cyan_mat.set_shader_parameter("pulse_mode", 1)
	_glow_cyan_mat.set_shader_parameter("glow_intensity", 1.05)
	_glow_cyan_mat.set_shader_parameter("night_ramp", 0.45)


func _rebuild_ocean_depth_texture(tide: int) -> void:
	var img := Image.create(OCEAN_FIELD_W, OCEAN_FIELD_H, false, Image.FORMAT_RGBA8)
	var bseed: int = SaveManager.world_seed
	for py in range(OCEAN_FIELD_H):
		var ty: int = OCEAN_FIELD_MIN_Y + py
		for px in range(OCEAN_FIELD_W):
			var tx: int = OCEAN_FIELD_MIN_X + px
			var d: float = ChunkManager.get_water_depth_field(bseed, float(tx) + 0.5, float(ty) + 0.5, tide)
			var is_riv: bool = ChunkManager.is_river_tile(tx, ty, bseed) or (ty == 5 and (tx == 9 or tx == 10))
			img.set_pixel(px, py, Color(clampf(d, 0.0, 1.0), 1.0 if is_riv else 0.0, 0.0, 1.0))
	_ocean_depth_tex = ImageTexture.create_from_image(img)
	if _ocean_25d_mat != null:
		_ocean_25d_mat.set_shader_parameter("depth_tex", _ocean_depth_tex)
		_ocean_25d_mat.set_shader_parameter("tide_offset", 0.0)


func _setup_layer_overlays() -> void:
	# Layer 0: Smooth Mobile-Safe 2.5D Coastal Ocean, Wet Sand, Surf Foam & Flowing River!
	var white_img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	white_img.fill(Color.WHITE)
	var white_tex := ImageTexture.create_from_image(white_img)
	_ocean_field_sprite = Sprite2D.new()
	_ocean_field_sprite.name = "CoastalOcean25D"
	_ocean_field_sprite.texture = white_tex
	_ocean_field_sprite.material = _ocean_25d_mat
	_ocean_field_sprite.z_index = -6
	_ocean_field_sprite.centered = false
	_ocean_field_sprite.position = Vector2(float(OCEAN_FIELD_MIN_X * TILE_PX), float(OCEAN_FIELD_MIN_Y * TILE_PX))
	_ocean_field_sprite.scale = Vector2(float(OCEAN_FIELD_W * TILE_PX) / 4.0, float(OCEAN_FIELD_H * TILE_PX) / 4.0)
	add_child(_ocean_field_sprite)

	# Hide boxy legacy water_layer since CoastalOcean25D renders crisp curved water + rivers!
	water_layer.visible = false

	# Dual-Grid Half-Tile-Offset Layers (-8, -8) using painterly 6-row v140_dual_grid.png
	_dg_tileset = TileSet.new()
	_dg_tileset.tile_size = Vector2i(TILE_PX, TILE_PX)
	var dg_src := TileSetAtlasSource.new()
	dg_src.texture = load(ATLAS_DUAL_GRID_PATH) as Texture2D
	dg_src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	for r in range(6):
		for c in range(16):
			dg_src.create_tile(Vector2i(c, r))
	_dg_tileset.add_source(dg_src, 0)

	_dg_grass_layer = TileMapLayer.new()
	_dg_grass_layer.name = "DualGridGrass"
	_dg_grass_layer.tile_set = _dg_tileset
	_dg_grass_layer.material = _ground_var_mat
	_dg_grass_layer.position = Vector2(-8, -8)
	_dg_grass_layer.z_index = -5
	add_child(_dg_grass_layer)

	_dg_forest_layer = TileMapLayer.new()
	_dg_forest_layer.name = "DualGridForest"
	_dg_forest_layer.tile_set = _dg_tileset
	_dg_forest_layer.material = _ground_var_mat
	_dg_forest_layer.position = Vector2(-8, -8)
	_dg_forest_layer.z_index = -4
	add_child(_dg_forest_layer)

	_dg_riverbank_layer = TileMapLayer.new()
	_dg_riverbank_layer.name = "DualGridRiverbank"
	_dg_riverbank_layer.tile_set = _dg_tileset
	_dg_riverbank_layer.material = _ground_var_mat
	_dg_riverbank_layer.position = Vector2(-8, -8)
	_dg_riverbank_layer.z_index = -4
	add_child(_dg_riverbank_layer)

	_dg_dirt_layer = TileMapLayer.new()
	_dg_dirt_layer.name = "DualGridDirt"
	_dg_dirt_layer.tile_set = _dg_tileset
	_dg_dirt_layer.material = _ground_var_mat
	_dg_dirt_layer.position = Vector2(-8, -8)
	_dg_dirt_layer.z_index = -3
	add_child(_dg_dirt_layer)

	# Break up boxy camp grid with painterly circular clearings & diagonal trails (v140/round_paths/)!
	var round_accents: Array[Array] = [
		["clearing_dirt_round.png", HEARTH_POS + Vector2(0, 4), Vector2(1.42, 1.02), -2],
		["plaza_cobble_round.png", GAZEBO_POS + Vector2(0, 6), Vector2(0.92, 0.70), -2],
		["walkway_flagstone_s.png", Vector2(318, 198), Vector2(0.86, 0.78), -2],
		["trail_diag_nw_se.png", Vector2(266, 152), Vector2(0.86, 0.72), -2],
		["trail_diag_ne_sw.png", Vector2(368, 140), Vector2(0.88, 0.74), -2],
		["trail_diag_nw_se.png", Vector2(436, 174), Vector2(0.95, 0.78), -2],
		["dock_pier_curved.png", Vector2(512, 232), Vector2(1.12, 0.92), -2],
		["tidepool_cove_round.png", Vector2(198, 282), Vector2(0.92, 0.76), -2],
		["steps_stone_curved.png", Vector2(312, 54), Vector2(0.92, 0.85), -2],
		["stairs_cliff_diag.png", Vector2(236, 60), Vector2(0.88, 0.88), -2],
		["clearing_fairy_ring.png", Vector2(364, -182), Vector2(1.05, 0.84), -2],
	]
	for ra in round_accents:
		var rp: String = "res://assets/art_sliced/v140/round_paths/" + str(ra[0])
		if ResourceLoader.exists(rp):
			var rsp := Sprite2D.new()
			rsp.texture = load(rp) as Texture2D
			rsp.position = ra[1] as Vector2
			rsp.scale = ra[2] as Vector2
			rsp.z_index = int(ra[3])
			rsp.modulate = Color(0.96, 0.95, 0.92, 0.92)
			add_child(rsp)

	# Keep clutter_layer strictly BELOW Entities so characters walk visibly OVER raised bridges!
	clutter_layer.z_index = -1

	# Layer 3: Split Redwood Overhead Canopies
	_overhead_canopies = Node2D.new()
	_overhead_canopies.name = "OverheadCanopies"
	_overhead_canopies.z_index = 4
	add_child(_overhead_canopies)

	# Layer 3: 3-Band Misty Coastal Horizon Parallax (M1-14) north & distant south horizon
	_horizon_parallax = Node2D.new()
	_horizon_parallax.name = "HorizonParallax"
	_horizon_parallax.z_index = -4
	for i in range(3):
		var p: String = "res://assets/art_sliced/terrain/m1_14/r%d_c0.png" % i
		if ResourceLoader.exists(p):
			var tex_h: Texture2D = load(p) as Texture2D
			var sp := Sprite2D.new()
			sp.texture = tex_h
			sp.position = Vector2(320.0, -480.0 + float(i * 18))
			sp.scale = Vector2(3.2, 0.9)
			sp.modulate = Color(1, 1, 1, 0.42 + float(i) * 0.14)
			_horizon_parallax.add_child(sp)
			var sp_s := Sprite2D.new()
			sp_s.texture = tex_h
			sp_s.position = Vector2(320.0, 560.0 + float(i * 16))
			sp_s.scale = Vector2(3.4, 0.72)
			sp_s.modulate = Color(0.84, 0.94, 0.98, 0.24 + float(i) * 0.08)
			_horizon_parallax.add_child(sp_s)
	add_child(_horizon_parallax)

	# Layer 4: Drifting soft cloud shadows (hidden at night!)
	_cloud_overlay = ColorRect.new()
	_cloud_overlay.name = "CloudShadows"
	_cloud_overlay.material = _cloud_shadow_mat
	_cloud_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cloud_overlay.z_index = 3
	_cloud_overlay.size = Vector2(1800, 1200)
	_cloud_overlay.position = Vector2(-580, -420)
	add_child(_cloud_overlay)

	# M1-11 Lightning Bolt & Ocean Whirlpool Hazard
	_lightning_bolt = Sprite2D.new()
	_lightning_bolt.name = "StormLightning"
	_lightning_bolt.texture = load("res://assets/art_sliced/vfx/m1_11/r0_c0.png") as Texture2D
	_lightning_bolt.z_index = 6
	_lightning_bolt.visible = false
	var lmat := CanvasItemMaterial.new()
	lmat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	lmat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_lightning_bolt.material = lmat
	add_child(_lightning_bolt)

	var wp_fr := SpriteFrames.new()
	wp_fr.add_animation(&"spin")
	wp_fr.set_animation_loop(&"spin", true)
	wp_fr.set_animation_speed(&"spin", 8.0)
	for c in range(4):
		var wt: Texture2D = load("res://assets/art_sliced/vfx/m1_11/r1_c%d.png" % c) as Texture2D
		if wt != null:
			wp_fr.add_frame(&"spin", wt)
	_whirlpool_sprite = AnimatedSprite2D.new()
	_whirlpool_sprite.name = "OceanWhirlpool"
	_whirlpool_sprite.sprite_frames = wp_fr
	_whirlpool_sprite.position = Vector2(468.0, 326.0)
	_whirlpool_sprite.z_index = -2
	_whirlpool_sprite.scale = Vector2(1.15, 1.15)
	_whirlpool_sprite.play(&"spin")
	_whirlpool_sprite.visible = false
	add_child(_whirlpool_sprite)


func _setup_homestead_and_camp_life() -> void:
	var sh_lg: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_lg.png") as Texture2D
	var sh_md: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_md.png") as Texture2D
	var sh_sm: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_sm.png") as Texture2D

	# M2-12 Upgradable Homestead Cabin (Tier 1 Hut -> Tier 2 Cottage -> Tier 3 Lookout)
	var cabin_body := StaticBody2D.new()
	cabin_body.name = "HomesteadCabin"
	cabin_body.position = HOMESTEAD_POS
	var c_col := CollisionShape2D.new()
	var c_rect := RectangleShape2D.new()
	c_rect.size = Vector2(44.0, 18.0)
	c_col.shape = c_rect
	c_col.position = Vector2(0, -4)
	cabin_body.add_child(c_col)
	if sh_lg != null:
		var csh := Sprite2D.new()
		csh.texture = sh_lg
		csh.scale = Vector2(2.0, 1.1)
		csh.position = Vector2(4, 2)
		csh.material = _shadow_skew_mat
		csh.z_index = -1
		cabin_body.add_child(csh)
	_homestead_sprite = Sprite2D.new()
	_homestead_sprite.offset = Vector2(0, -24)
	_homestead_sprite.scale = Vector2(0.88, 0.88)
	_homestead_sprite.modulate = PROP_MUTE
	cabin_body.add_child(_homestead_sprite)
	_homestead_emit = Sprite2D.new()
	_homestead_emit.offset = Vector2(0, -24)
	_homestead_emit.scale = Vector2(0.88, 0.88)
	_homestead_emit.material = _glow_warm_mat
	cabin_body.add_child(_homestead_emit)
	entities.add_child(cabin_body)

	# Progressive Non-Overlapping Camp Utility Prop Zones (hidden Day 1! Unlock across milestones!)
	_gated_camp_props.clear()
	_gated_camp_zones.clear()
	for pair in [
		# Zone A: Cabin Porch Pets (unlocks Day 2+ or Homestead Tier 2+)
		["res://assets/art_sliced/base/m2_11/r1_c1.png", Vector2(162, 162), Vector2(0, -6), 0.62, false, "pets"],
		["res://assets/art_sliced/base/m2_11/r1_c2.png", Vector2(182, 166), Vector2(0, -6), 0.62, false, "pets"],
		["res://assets/art_sliced/base/m2_11/r1_c3.png", Vector2(142, 164), Vector2(0, -6), 0.62, false, "pets"],
		# Zone B: Side Storage Lane (unlocks Enclosed Camp 'fortifier' or Homestead Tier 2+)
		["res://assets/art_sliced/base/m2_11/r0_c0.png", Vector2(154, 122), Vector2(0, -10), 0.70, true, "storage"],
		["res://assets/art_sliced/base/m2_11/r0_c1.png", Vector2(174, 122), Vector2(0, -10), 0.70, true, "storage"],
		["res://assets/art_sliced/base/m2_11/r0_c2.png", Vector2(194, 122), Vector2(0, -10), 0.70, true, "storage"],
		["res://assets/art_sliced/base/m2_11/r0_c3.png", Vector2(214, 122), Vector2(0, -10), 0.70, true, "storage"],
		# Zone C: North Trail Logistics (unlocks monsters_slain >= 5 or Homestead Tier 3+)
		["res://assets/art_sliced/base/m2_11/r2_c0.png", Vector2(376, 114), Vector2(0, -18), 0.74, true, "logistics"],
		["res://assets/art_sliced/base/m2_11/r2_c1.png", Vector2(406, 116), Vector2(0, -16), 0.74, true, "logistics"],
	]:
		var gn: Node2D = _make_prop_node(load(str(pair[0])) as Texture2D, sh_sm, pair[1] as Vector2, pair[2] as Vector2, float(pair[3]), bool(pair[4]), 5.0)
		gn.visible = false
		entities.add_child(gn)
		_gated_camp_props.append(gn)
		_gated_camp_zones.append(str(pair[5]))

	# --- Modular 2.5D Buildings (Permanent Rule: L2 Base + Detached L3 Roof w/ canopy_occlusion_fade + Tiny Overlays!) ---
	_lantern_sway_tex = [
		load("res://assets/art_sliced/v140/building_fx_overlays/lantern_sway_left.png") as Texture2D,
		load("res://assets/art_sliced/v140/building_fx_overlays/lantern_sway_right.png") as Texture2D,
	]
	_forge_smoke_tex = [
		load("res://assets/art_sliced/v140/building_fx_overlays/smoke_0.png") as Texture2D,
		load("res://assets/art_sliced/v140/building_fx_overlays/smoke_1.png") as Texture2D,
	]
	_north_gate_tex = [
		load("res://assets/art_sliced/v140/modular_buildings_25d/gate_doors_closed_L2.png") as Texture2D,
		load("res://assets/art_sliced/v140/modular_buildings_25d/gate_doors_open_L2.png") as Texture2D,
	]
	# 1. Walk-Under Craft Gazebo
	_assemble_modular_building("CraftGazebo", GAZEBO_POS, "gazebo_base_L2.png", "gazebo_roof_L3.png", Vector2(0, -18), Vector2(0, -40), 0.72, true, Vector2(36, 14), sh_lg)
	# 2. Walk-Under Pet Shelter
	_assemble_modular_building("PetShelter", PET_SHELTER_POS, "pet_shelter_base_L2.png", "pet_shelter_roof_L3.png", Vector2(0, -14), Vector2(0, -34), 0.68, false, Vector2.ZERO, sh_md)
	# 3. Walk-Under Coastal Watchtower (East Headland — roof seated snugly!)
	_assemble_modular_building("EastWatchtower", WATCHTOWER_POS, "", "watchtower_roof_L3.png", Vector2.ZERO, Vector2(0, -34), 0.76, true, Vector2(22, 16), sh_lg, "res://assets/art_sliced/v140/diag_cliffs_wf/tower_watch_round.png")
	# 4. Modular North Trail Gatehouse (pillars L2 + swinging doors L2 + walk-under arch L3!)
	var gh_node := StaticBody2D.new()
	gh_node.name = "NorthGatehouse"
	gh_node.position = GATEHOUSE_POS
	_north_gate_col = CollisionShape2D.new()
	var gh_box := RectangleShape2D.new()
	gh_box.size = Vector2(36, 12)
	_north_gate_col.shape = gh_box
	_north_gate_col.position = Vector2(0, -4)
	gh_node.add_child(_north_gate_col)
	var gh_pillars := Sprite2D.new()
	gh_pillars.texture = load("res://assets/art_sliced/v140/modular_buildings_25d/gatehouse_pillars_L2.png") as Texture2D
	gh_pillars.scale = Vector2(0.76, 0.76)
	gh_pillars.offset = Vector2(0, -24)
	gh_pillars.modulate = PROP_MUTE
	gh_node.add_child(gh_pillars)
	_north_gate_door = Sprite2D.new()
	_north_gate_door.texture = _north_gate_tex[0]
	_north_gate_door.scale = Vector2(0.72, 0.72)
	_north_gate_door.offset = Vector2(0, -24)
	gh_node.add_child(_north_gate_door)
	entities.add_child(gh_node)
	var gh_arch := Sprite2D.new()
	gh_arch.texture = load("res://assets/art_sliced/v140/modular_buildings_25d/gatehouse_arch_L3.png") as Texture2D
	gh_arch.position = GATEHOUSE_POS + Vector2(0, -34)
	gh_arch.scale = Vector2(0.78, 0.78)
	gh_arch.material = _canopy_fade_mat
	_overhead_canopies.add_child(gh_arch)
	_modular_l3_roofs.append(gh_arch)

	# 5. Modular Cold Forge Base + Glowing Coals + Rising Smoke
	var fg_node := StaticBody2D.new()
	fg_node.name = "CampForge"
	fg_node.position = FORGE_POS
	var fg_col := CollisionShape2D.new()
	var fg_box := RectangleShape2D.new()
	fg_box.size = Vector2(26, 12)
	fg_col.shape = fg_box
	fg_col.position = Vector2(0, -4)
	fg_node.add_child(fg_col)
	var fg_sh := Sprite2D.new()
	fg_sh.texture = sh_md
	fg_sh.material = _shadow_skew_mat
	fg_sh.z_index = -1
	fg_node.add_child(fg_sh)
	var fg_base := Sprite2D.new()
	fg_base.texture = load("res://assets/art_sliced/v140/modular_buildings_25d/forge_cold_base_L2.png") as Texture2D
	fg_base.scale = Vector2(0.62, 0.62)
	fg_base.offset = Vector2(0, -28)
	fg_base.modulate = PROP_MUTE
	fg_node.add_child(fg_base)
	var fg_glow := Sprite2D.new()
	fg_glow.texture = load("res://assets/art_sliced/v140/building_fx_overlays/forge_coals_glow.png") as Texture2D
	fg_glow.scale = Vector2(0.56, 0.56)
	fg_glow.position = Vector2(0, -10)
	fg_glow.material = _glow_warm_mat
	fg_node.add_child(fg_glow)
	_forge_smoke_spr = Sprite2D.new()
	_forge_smoke_spr.texture = _forge_smoke_tex[0]
	_forge_smoke_spr.scale = Vector2(0.52, 0.52)
	_forge_smoke_spr.position = Vector2(2, -34)
	_forge_smoke_spr.modulate = Color(0.92, 0.94, 0.96, 0.62)
	fg_node.add_child(_forge_smoke_spr)
	entities.add_child(fg_node)

	# 6. Ancient Relic Pedestal Altar (empty L2 base + glowing ring + code-bobbed crystal!)
	var alt_node := StaticBody2D.new()
	alt_node.name = "RelicAltar"
	alt_node.position = RELIC_ALTAR_POS
	var alt_col := CollisionShape2D.new()
	var alt_circ := CircleShape2D.new()
	alt_circ.radius = 12.0
	alt_col.shape = alt_circ
	alt_col.position = Vector2(0, -2)
	alt_node.add_child(alt_col)
	var alt_sh := Sprite2D.new()
	alt_sh.texture = sh_md
	alt_sh.material = _shadow_skew_mat
	alt_sh.z_index = -1
	alt_node.add_child(alt_sh)
	var alt_base := Sprite2D.new()
	alt_base.texture = load("res://assets/art_sliced/v140/modular_buildings_25d/relic_altar_empty_base_L2.png") as Texture2D
	alt_base.scale = Vector2(0.60, 0.60)
	alt_base.offset = Vector2(0, -22)
	alt_node.add_child(alt_base)
	var alt_ring := Sprite2D.new()
	alt_ring.texture = load("res://assets/art_sliced/v140/building_fx_overlays/relic_altar_ring_emit.png") as Texture2D
	alt_ring.scale = Vector2(0.58, 0.58)
	alt_ring.position = Vector2(0, -6)
	alt_ring.material = _glow_cyan_mat
	alt_node.add_child(alt_ring)
	_relic_crystal_sprite = Sprite2D.new()
	_relic_crystal_sprite.texture = load("res://assets/art_sliced/v140/building_fx_overlays/relic_crystal_float.png") as Texture2D
	_relic_crystal_sprite.scale = Vector2(0.54, 0.54)
	_relic_crystal_sprite.position = Vector2(0, -28)
	_relic_crystal_sprite.material = _glow_cyan_mat
	alt_node.add_child(_relic_crystal_sprite)
	entities.add_child(alt_node)

	# 7. 4-Layer Recessed Moving Waterfall Assembly (v140/diag_cliffs_wf/)
	var wf_root := _build_layered_waterfall(Vector2(152.0, 66.0))
	_waterfall_node = wf_root
	entities.add_child(wf_root)

	# Painterly perimeter edge flora + rocks (v140/cliffs_trees/ + v140/diag_cliffs_wf/) OUTSIDE walking lanes
	for fp in [
		["res://assets/art_sliced/v140/cliffs_trees/bush_fern_lavender.png", Vector2(146, 168), 0.50, true],
		["res://assets/art_sliced/v140/cliffs_trees/bush_heather_bloom.png", Vector2(446, 128), 0.48, true],
		["res://assets/art_sliced/v140/cliffs_trees/prop_mossy_log_shrooms.png", Vector2(458, 168), 0.52, false],
		["res://assets/art_sliced/v140/cliffs_trees/rock_mossy_cluster.png", Vector2(276, 78), 0.44, false],
		["res://assets/art_sliced/v140/cliffs_trees/prop_driftwood_rocks.png", Vector2(368, 224), 0.48, false],
		["res://assets/art_sliced/v140/diag_cliffs_wf/cliff_promontory_round.png", Vector2(598, 108), 0.85, false],
		["res://assets/art_sliced/v140/diag_cliffs_wf/cliff_cove_concave.png", Vector2(124, 62), 0.80, false],
		["res://assets/art_sliced/v140/diag_cliffs_wf/arch_stone_sea.png", Vector2(616, 286), 0.92, false],
		["res://assets/art_sliced/v140/diag_cliffs_wf/seastacks_cluster.png", Vector2(102, 294), 0.86, false],
		["res://assets/art_sliced/v140/diag_cliffs_wf/cliff_diag_nw_se.png", Vector2(438, 62), 0.72, false],
		["res://assets/art_sliced/v140/diag_cliffs_wf/cliff_diag_ne_sw.png", Vector2(198, 60), 0.72, false],
	]:
		var sp := Sprite2D.new()
		sp.texture = load(str(fp[0])) as Texture2D
		sp.position = fp[1] as Vector2
		sp.offset = Vector2(0, -18)
		sp.scale = Vector2.ONE * float(fp[2])
		sp.modulate = PROP_MUTE
		if bool(fp[3]):
			sp.material = _foliage_sway_mat
		entities.add_child(sp)

	# M2-10 Tier 3 Coastal Rune Lighthouse (East Headland — interact to restore & trigger Victory!)
	var lh_node := StaticBody2D.new()
	lh_node.name = "CoastalLighthouse"
	lh_node.position = LIGHTHOUSE_POS
	var lh_col := CollisionShape2D.new()
	var lh_circ := CircleShape2D.new()
	lh_circ.radius = 12.0
	lh_col.shape = lh_circ
	lh_node.add_child(lh_col)
	# Grounded mossy stone base skirt + oval shadow so Lighthouse blends organically into grass!
	var lh_skirt := Sprite2D.new()
	var dg_tex_lh: Texture2D = load(ATLAS_DUAL_GRID_PATH) as Texture2D
	if dg_tex_lh != null:
		var skirt_atlas := AtlasTexture.new()
		skirt_atlas.atlas = dg_tex_lh
		skirt_atlas.region = Rect2(8 * TILE_PX, 4 * TILE_PX, TILE_PX, TILE_PX)
		lh_skirt.texture = skirt_atlas
		lh_skirt.scale = Vector2(2.6, 1.55)
		lh_skirt.position = Vector2(0, 2)
		lh_skirt.z_index = -1
		lh_node.add_child(lh_skirt)
	var lh_sh := Sprite2D.new()
	lh_sh.texture = sh_lg
	lh_sh.scale = Vector2(1.45, 0.85)
	lh_sh.position = Vector2(2, 2)
	lh_sh.material = _shadow_skew_mat
	lh_sh.z_index = -1
	lh_node.add_child(lh_sh)
	_lighthouse_sprite = Sprite2D.new()
	_lighthouse_sprite.offset = Vector2(0, -34)
	_lighthouse_sprite.scale = Vector2(0.92, 0.92)
	_lighthouse_sprite.modulate = PROP_MUTE
	lh_node.add_child(_lighthouse_sprite)
	_lighthouse_emit = Sprite2D.new()
	_lighthouse_emit.texture = load("res://assets/art_sliced/base/m2_10/r2_c2.png") as Texture2D
	_lighthouse_emit.offset = Vector2(0, -34)
	_lighthouse_emit.scale = Vector2(0.92, 0.92)
	_lighthouse_emit.material = _glow_cyan_mat
	lh_node.add_child(_lighthouse_emit)
	entities.add_child(lh_node)


func _refresh_homestead_visuals() -> void:
	var tier_idx: int = clampi(SaveManager.homestead_tier - 1, 0, 2)
	var pets_unlocked: bool = (SaveManager.homestead_tier >= 2) or (TimeManager.day >= 2)
	var storage_unlocked: bool = (SaveManager.homestead_tier >= 2) or bool(SaveManager.achievements.get("fortifier", false))
	var logistics_unlocked: bool = (SaveManager.homestead_tier >= 3) or (SaveManager.monsters_slain >= 5)
	var remote_lit: bool = SaveManager.is_waystone_lit(NORTH_WAYSTONE_TILE)
	var lh_lit: bool = bool(SaveManager.landmarks_restored.get("lighthouse", false))

	var state_key: String = "%d:%d:%d:%d:%d:%d" % [tier_idx, int(pets_unlocked), int(storage_unlocked), int(logistics_unlocked), int(remote_lit), int(lh_lit)]
	if state_key == _last_homestead_state_key:
		return
	_last_homestead_state_key = state_key

	if _homestead_sprite != null and tier_idx < _homestead_tex_cache.size():
		_homestead_sprite.texture = _homestead_tex_cache[tier_idx]
	if _homestead_emit != null and tier_idx < _homestead_emit_cache.size():
		_homestead_emit.texture = _homestead_emit_cache[tier_idx]

	for i in range(_gated_camp_props.size()):
		var gn: Node2D = _gated_camp_props[i]
		if not is_instance_valid(gn):
			continue
		var z: String = _gated_camp_zones[i] if i < _gated_camp_zones.size() else "storage"
		gn.visible = pets_unlocked if z == "pets" else (logistics_unlocked if z == "logistics" else storage_unlocked)

	if _camp_waystone_node != null and is_instance_valid(_camp_waystone_node):
		_camp_waystone_node.visible = (SaveManager.homestead_tier >= 2) or remote_lit
	if _lighthouse_sprite != null and _lighthouse_tex_cache.size() >= 2:
		_lighthouse_sprite.texture = _lighthouse_tex_cache[1 if lh_lit else 0]
	if _lighthouse_emit != null:
		_lighthouse_emit.visible = lh_lit


func _process(delta: float) -> void:
	_update_streamed_chunks(false)
	_pump_chunk_queue(CHUNKS_PER_FRAME)
	_update_smart_gates()
	var near_h: bool = survivor.global_position.distance_to(HEARTH_POS) <= 84.0
	if _enclosure_dirty or near_h != _last_near_hearth:
		_last_near_hearth = near_h
		_update_comfort_hud()
	_apply_lighting()
	_animate_water(delta)
	_animate_sunbeams(delta)
	_update_water_travel_mode()
	_update_world_prompt()
	_tick_temp_vfx(delta)
	_tick_hero_projectiles(delta)
	_tick_hazard_telegraphs(delta)
	_tick_storm_hazards(delta)
	_tick_modular_animations(delta)
	_check_landmark_discovery()
	_refresh_homestead_visuals()
	atmosphere.position = survivor.global_position - Vector2(320.0, 135.0)
	# Subtle 2.5D Camera look-ahead (~14px toward movement direction) + light HitFeel trauma shake
	var move_dir: Vector2 = survivor.velocity.normalized() if survivor.velocity.length_squared() > 16.0 else Vector2.ZERO
	_cam_lookahead = _cam_lookahead.lerp(move_dir * 14.0, clampf(delta * 4.5, 0.0, 1.0))
	var shake_off: Vector2 = _hit_feel.get_shake_offset() if _hit_feel != null else Vector2.ZERO
	camera.offset = _cam_lookahead + shake_off
	# Subtle parallax drift on distant coastal horizon ridges/sea mist
	if _horizon_parallax != null:
		_horizon_parallax.position.x = (camera.get_screen_center_position().x - 320.0) * 0.25
	# Smooth Cabin roof fade when hero walks behind the Homestead Cabin!
	if _homestead_sprite != null:
		var behind_cabin: bool = (survivor.global_position.y < HOMESTEAD_POS.y - 2.0 and survivor.global_position.y > HOMESTEAD_POS.y - 54.0 and absf(survivor.global_position.x - HOMESTEAD_POS.x) < 34.0)
		var target_a: float = 0.44 if behind_cabin else 1.0
		_homestead_sprite.modulate.a = lerpf(_homestead_sprite.modulate.a, target_a, clampf(delta * 9.0, 0.0, 1.0))
		if _homestead_emit != null:
			_homestead_emit.modulate.a = _homestead_sprite.modulate.a
	if _ocean_25d_mat != null:
		var night_f: bool = (TimeManager.current_phase == TimeManager.Phase.NIGHT or TimeManager.crimson_tide_active)
		_ocean_25d_mat.set_shader_parameter("glint_col", Color(0.84, 0.90, 1.0) if night_f else (Color(1.0, 0.80, 0.56) if TimeManager.current_phase == TimeManager.Phase.DUSK else Color(1.0, 0.96, 0.82)))
		_ocean_25d_mat.set_shader_parameter("glint_strength", 0.26 if night_f else 0.44)
	if _cloud_overlay != null:
		_cloud_overlay.position = survivor.global_position - Vector2(900.0, 600.0)
		_cloud_overlay.visible = (TimeManager.current_phase == TimeManager.Phase.DAY and not TimeManager.crimson_tide_active)
	if _canopy_fade_mat != null:
		_canopy_fade_mat.set_shader_parameter("player_world_pos", survivor.global_position)

	# Update survivor ground surface for multi-variation footsteps (matching ocean depth field!)
	var t_cur: Vector2i = _world_to_tile(survivor.global_position)
	var wd_cur: float = ChunkManager.get_water_depth_field(SaveManager.world_seed, survivor.global_position.x / float(TILE_PX), survivor.global_position.y / float(TILE_PX), TimeManager.current_tide)
	if not SaveManager.get_floor(t_cur).is_empty() or ChunkManager.is_bridge_tile(t_cur.x, t_cur.y, SaveManager.world_seed):
		survivor.set("current_surface", "wood")
	elif wd_cur >= 0.41 or (ChunkManager.is_river_tile(t_cur.x, t_cur.y, SaveManager.world_seed) and not ChunkManager.is_ford_tile(t_cur.x, t_cur.y, SaveManager.world_seed)):
		survivor.set("current_surface", "water")
	elif ChunkManager.get_biome(SaveManager.world_seed, t_cur.x, t_cur.y, TimeManager.current_tide) == ChunkManager.Biome.BEACH or wd_cur >= 0.26:
		survivor.set("current_surface", "sand")
	else:
		survivor.set("current_surface", "grass")

	var is_night_or_crimson: bool = (TimeManager.current_phase == TimeManager.Phase.NIGHT or TimeManager.crimson_tide_active)
	if _swarm_manager != null and _combat_manager != null and _defense_manager != null and _crimson_boss != null:
		survivor.set("speed_multiplier", _combat_manager.get_move_speed_multiplier())
		_swarm_manager.step_swarm(delta, survivor.global_position, is_night_or_crimson, true)
		if _hitbox_system != null:
			_hitbox_system.sync_enemy_hurtboxes(_swarm_manager.get_enemies_raw(), survivor.global_position)
			_hitbox_system.step_swings(delta)
		_combat_manager.step_combat(delta, survivor.global_position, _swarm_manager)
		_defense_manager.step_defenses(delta, _swarm_manager, _crimson_boss.global_position, _crimson_boss.is_alive(), _combat_manager, _combat_manager.get_turret_rate_multiplier())
		_crimson_boss.step_boss(delta, survivor.global_position)
	if _treant_boss != null:
		_treant_boss.step_boss(delta, survivor.global_position)
	if _abyssal_boss != null:
		_abyssal_boss.step_boss(delta, survivor.global_position)

	for comp in _companions:
		if is_instance_valid(comp):
			comp.step_companion(delta, survivor.global_position, _swarm_manager, is_night_or_crimson, _companions)

	_portrait_sync_timer += delta
	if _portrait_sync_timer >= 0.4:
		_portrait_sync_timer = 0.0
		var st_map: Dictionary = {}
		var ready_map: Dictionary = {}
		for comp in _companions:
			if is_instance_valid(comp):
				st_map[comp.companion_id] = comp.get_state_label()
				ready_map[comp.companion_id] = comp.is_play_ready()
		hud.call("update_companion_portraits", st_map, ready_map)
		if _combat_manager != null:
			hud.call("set_relic_sockets", _combat_manager.relic_system.equipped_sockets)
	hud.call("set_combat_active", _in_combat_flag)

	_step_autopilot(delta)

	var surf_y: float = float(ChunkManager.get_curved_shore_row(t_cur.x, TimeManager.current_tide, SaveManager.world_seed) * TILE_PX)
	var beach_dist: float = maxf(0.0, surf_y - survivor.global_position.y)
	var hearth_dist: float = survivor.global_position.distance_to(HEARTH_POS)
	var cur_b: int = ChunkManager.get_biome(SaveManager.world_seed, t_cur.x, t_cur.y, TimeManager.current_tide)
	var in_forest: bool = (cur_b == ChunkManager.Biome.DEEP_REDWOOD)
	var in_cave: bool = (survivor.global_position.distance_to(SEA_CAVE_ENTRANCE_POS) < 120.0)
	var near_river: bool = absf(survivor.global_position.y - float(ChunkManager.get_river_center_y(t_cur.x, SaveManager.world_seed) * TILE_PX)) < 88.0
	AudioManager.update_proximity(beach_dist, hearth_dist, in_forest, in_cave, near_river)


func _tick_storm_hazards(delta: float) -> void:
	var stormy: bool = (TimeManager.current_weather == TimeManager.WeatherState.STORM or TimeManager.crimson_tide_active)
	if _whirlpool_sprite != null:
		_whirlpool_sprite.visible = stormy
	if not stormy:
		if _lightning_bolt != null:
			_lightning_bolt.visible = false
		return
	_lightning_timer -= delta
	if _lightning_timer <= 0.0:
		_lightning_timer = randf_range(3.5, 6.5)
		if _lightning_bolt != null:
			_lightning_bolt.position = survivor.global_position + Vector2(randf_range(-110, 110), -28)
			_lightning_bolt.visible = true
			AudioManager.play_sfx("thunder", -11.0, true)
			_vfx_temp.append({"node": _lightning_bolt, "t": 0.0, "dur": 0.35, "dir": "m1_11", "row": 0, "keep": true})


func _on_hero_attack_vfx(hero_id: String, start_pos: Vector2, aim_dir: Vector2) -> void:
	# Always emit visible directional combat VFX on every swing/shot even with no target nearby!
	var dir: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 0.01 else Vector2.RIGHT
	if _combat_manager != null and _swarm_manager != null:
		var near_t: int = _swarm_manager.spatial_hash.find_nearest(start_pos, 120.0)
		var proc_pt: Vector2 = _swarm_manager.spatial_hash.get_position_of(near_t) if near_t >= 0 else (start_pos + dir * 28.0)
		_combat_manager.trigger_strike_procs(proc_pt, _swarm_manager, false)
	if hero_id == "fox_spy" or hero_id == "witch":
		_on_hero_skill_triggered(hero_id, start_pos, dir)
		return
	var tex_path: String = "res://assets/art_sliced/vfx/h0_04/r2_c0.png" if hero_id == "red_panda" else "res://assets/art_sliced/vfx/m3_16/r0_c0.png"
	var sp := Sprite2D.new()
	if ResourceLoader.exists(tex_path):
		sp.texture = load(tex_path) as Texture2D
	sp.position = start_pos + dir * 16.0
	sp.rotation = dir.angle()
	sp.scale = Vector2(0.88, 0.88)
	sp.z_index = 6
	sp.material = _glow_cyan_mat if hero_id == "red_panda" else _glow_warm_mat
	add_child(sp)
	var tw: Tween = sp.create_tween()
	tw.tween_property(sp, "position", start_pos + dir * 24.0, 0.18)
	tw.parallel().tween_property(sp, "modulate:a", 0.0, 0.18)
	tw.tween_callback(sp.queue_free)


func _on_hero_dodge_triggered(start_pos: Vector2) -> void:
	if _combat_manager != null:
		_combat_manager.trigger_dodge_procs(start_pos, _swarm_manager)


func _on_pack_assist_requested(companion_id: String) -> void:
	for comp in _companions:
		if not is_instance_valid(comp):
			continue
		if companion_id.is_empty() or comp.companion_id == companion_id:
			if comp.trigger_pack_play(survivor.global_position, _swarm_manager, _combat_manager):
				if companion_id.is_empty():
					return
	if not companion_id.is_empty():
		hud.call("show_toast", "%s Play cooling down..." % companion_id.capitalize())


func _tick_modular_animations(delta: float) -> void:
	_world_clock_t += delta
	if _relic_crystal_sprite != null:
		_relic_crystal_sprite.position.y = -28.0 + sin(_world_clock_t * 2.4) * 2.5
	_lantern_sway_t += delta
	if _lantern_sway_t >= 0.75 and _lantern_sway_tex.size() >= 2:
		_lantern_sway_t = 0.0
		var idx: int = int(floor(_world_clock_t / 0.75)) % 2
		for ls in _swaying_lanterns:
			if is_instance_valid(ls):
				ls.texture = _lantern_sway_tex[idx]
	_forge_smoke_t += delta
	if _forge_smoke_t >= 0.65 and _forge_smoke_spr != null and _forge_smoke_tex.size() >= 2:
		_forge_smoke_t = 0.0
		var sidx: int = int(floor(_world_clock_t / 0.65)) % 2
		_forge_smoke_spr.texture = _forge_smoke_tex[sidx]
		_forge_smoke_spr.position.y = -34.0 - float(sidx) * 3.0
	# Modular North Gatehouse auto-swing on approach
	if _north_gate_door != null and _north_gate_col != null and _north_gate_tex.size() >= 2:
		var d_gh: float = survivor.global_position.distance_to(GATEHOUSE_POS)
		var want_open: bool = (d_gh <= 38.0) if not _north_gate_open else (d_gh <= 48.0)
		if want_open != _north_gate_open:
			_north_gate_open = want_open
			_north_gate_door.texture = _north_gate_tex[1 if want_open else 0]
			_north_gate_col.disabled = want_open
			AudioManager.play_gate_toggle()


func _assemble_modular_building(node_name: String, pos: Vector2, base_png: String, roof_png: String, base_off: Vector2, roof_off: Vector2, sc: float, solid: bool, col_sz: Vector2, sh_tex: Texture2D, custom_base_path: String = "") -> Node2D:
	var root: Node2D
	if solid:
		var sb := StaticBody2D.new()
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = col_sz
		col.shape = rect
		col.position = Vector2(0, -4)
		sb.add_child(col)
		root = sb
	else:
		root = Node2D.new()
	root.name = node_name
	root.position = pos
	if sh_tex != null:
		var sh := Sprite2D.new()
		sh.texture = sh_tex
		sh.material = _shadow_skew_mat
		sh.z_index = -1
		sh.scale = Vector2(1.2, 0.9)
		root.add_child(sh)
	var bpath: String = custom_base_path if not custom_base_path.is_empty() else (("res://assets/art_sliced/v140/modular_buildings_25d/" + base_png) if not base_png.is_empty() else "")
	if not bpath.is_empty() and ResourceLoader.exists(bpath):
		var bsp := Sprite2D.new()
		bsp.texture = load(bpath) as Texture2D
		bsp.scale = Vector2.ONE * sc
		bsp.offset = base_off
		bsp.modulate = PROP_MUTE
		root.add_child(bsp)
	entities.add_child(root)
	if not roof_png.is_empty():
		var rpath: String = "res://assets/art_sliced/v140/modular_buildings_25d/" + roof_png
		if ResourceLoader.exists(rpath) and _overhead_canopies != null:
			var rsp := Sprite2D.new()
			rsp.texture = load(rpath) as Texture2D
			rsp.position = pos + roof_off
			rsp.scale = Vector2.ONE * sc
			rsp.modulate = PROP_MUTE
			rsp.material = _canopy_fade_mat
			_overhead_canopies.add_child(rsp)
			_modular_l3_roofs.append(rsp)
	return root


func _on_hero_skill_triggered(hero_id: String, start_pos: Vector2, aim_dir: Vector2) -> void:
	var dir: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 0.01 else Vector2.RIGHT
	var tex_path: String = "res://assets/art_sliced/vfx/m3_16/r1_c0.png"
	var spd: float = 165.0
	var dmg: float = 42.0
	var vfx_count: int = 1
	match hero_id:
		"witch":
			tex_path = "res://assets/art_sliced/vfx/h0_07/r0_c1.png"
			spd = 175.0
			dmg = 52.0
			vfx_count = 3
		"fox_spy":
			tex_path = "res://assets/art_sliced/vfx/h0_04/r0_c1.png"
			spd = 260.0
			dmg = 38.0
			vfx_count = 2
		"red_panda":
			tex_path = "res://assets/art_sliced/vfx/h0_04/r2_c1.png"
			spd = 210.0
			dmg = 56.0
			vfx_count = 2
	for i in range(vfx_count):
		var spread: float = (float(i) - float(vfx_count - 1) * 0.5) * 0.16
		var d: Vector2 = dir.rotated(spread)
		var sp := Sprite2D.new()
		if ResourceLoader.exists(tex_path):
			sp.texture = load(tex_path) as Texture2D
		sp.position = start_pos
		sp.rotation = d.angle()
		sp.scale = Vector2(0.92, 0.92)
		sp.z_index = 6
		sp.material = _glow_cyan_mat if hero_id == "witch" else _glow_warm_mat
		add_child(sp)
		_hero_projectiles.append({"node": sp, "pos": start_pos, "vel": d * spd, "dmg": dmg, "life": 1.1})


func _tick_hero_projectiles(delta: float) -> void:
	for i in range(_hero_projectiles.size() - 1, -1, -1):
		var p: Dictionary = _hero_projectiles[i]
		var sp: Sprite2D = p["node"] as Sprite2D
		var life: float = float(p["life"]) - delta
		p["life"] = life
		var pos: Vector2 = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
		p["pos"] = pos
		if is_instance_valid(sp):
			sp.position = pos
		var hit: bool = false
		var dmg: float = float(p["dmg"])
		if _swarm_manager != null:
			var eid: int = _swarm_manager.spatial_hash.find_nearest(pos, 18.0)
			if eid >= 0:
				_swarm_manager.apply_damage(eid, dmg, Vector2.ZERO, false, false, false)
				hit = true
		for boss in [_crimson_boss, _treant_boss, _abyssal_boss]:
			if not hit and boss != null and bool(boss.call("is_alive")) and pos.distance_to(boss.global_position + Vector2(0, -24)) <= 32.0:
				boss.call("take_damage", dmg)
				hit = true
		if hit or life <= 0.0:
			if hit and _hit_feel != null:
				_hit_feel.trigger_hitstop(0.032)
				_hit_feel.add_trauma(0.18)
				_hit_feel.spawn_damage_number(pos, dmg, Color("#FFE288"), dmg >= 48.0)
			if is_instance_valid(sp):
				sp.queue_free()
			_hero_projectiles.remove_at(i)


func _spawn_boss_telegraph(_row: int, _col: int, pos: Vector2, dur: float = 1.2) -> void:
	var p: String = "res://assets/art_sliced/v140/enemies_projectiles/telegraph_aoe_circle.png"
	if not ResourceLoader.exists(p):
		return
	var sp := Sprite2D.new()
	sp.texture = load(p) as Texture2D
	sp.position = pos
	sp.z_index = 1
	sp.scale = Vector2(1.25, 0.90)
	sp.modulate = Color(1, 0.92, 0.90, 0.88)
	add_child(sp)
	_hazard_telegraphs.append({"node": sp, "t": 0.0, "dur": dur})


func _tick_hazard_telegraphs(delta: float) -> void:
	for i in range(_hazard_telegraphs.size() - 1, -1, -1):
		var h: Dictionary = _hazard_telegraphs[i]
		var sp: Sprite2D = h["node"] as Sprite2D
		var t: float = float(h["t"]) + delta
		var dur: float = float(h["dur"])
		h["t"] = t
		if t >= dur or not is_instance_valid(sp):
			if is_instance_valid(sp):
				sp.queue_free()
			_hazard_telegraphs.remove_at(i)
		else:
			sp.modulate.a = 1.0 - maxf(0.0, (t / dur - 0.6) / 0.4)


func _on_whistle_pets() -> void:
	var offs: Array[Vector2] = [Vector2(-18, 8), Vector2(18, 8), Vector2(-6, 18), Vector2(14, -14)]
	for i in range(_companions.size()):
		if is_instance_valid(_companions[i]):
			_companions[i].summon_to(survivor.global_position + offs[i % offs.size()])
	hud.call("show_toast", "Whistled companions to your side!")


func _on_enter_homestead() -> void:
	hud.call("open_homestead_interior", _comfort_score)


func _step_autopilot(delta: float) -> void:
	_autopilot_action_cd = maxf(0.0, _autopilot_action_cd - delta)
	if not (_autopilot.auto_fight or _autopilot.auto_work or _autopilot.auto_home):
		survivor.call("set_autopilot_vector", Vector2.ZERO)
		return
	if bool(hud.call("is_modal_open")):
		survivor.call("set_autopilot_vector", Vector2.ZERO)
		return

	var ppos: Vector2 = survivor.global_position
	var hero_id: String = GameConfig.get_active_hero_id()
	var has_enemy: bool = false
	var epos: Vector2 = Vector2.ZERO
	var eid_str: String = ""
	var crowd_pts: Array[Vector2] = []
	if _swarm_manager != null:
		crowd_pts = _swarm_manager.get_enemy_positions()
		var eid: int = _swarm_manager.spatial_hash.find_nearest(ppos, 220.0)
		if eid >= 0:
			has_enemy = true
			epos = _swarm_manager.spatial_hash.get_position_of(eid)
			eid_str = "enemy_%d" % eid
	if not has_enemy and _crimson_boss != null and _crimson_boss.is_alive():
		has_enemy = true
		epos = _crimson_boss.global_position
		eid_str = "boss_crimson"

	var space_st: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state if is_inside_tree() and get_world_2d() != null else null
	var has_los: bool = (not has_enemy) or CombatProfiles.has_line_of_sight(space_st, ppos + Vector2(0, -10), epos + Vector2(0, -10), 1)

	var has_work: bool = false
	var wpos: Vector2 = Vector2.ZERO
	var wid_str: String = ""
	var best_wd: float = 200.0
	for hn in _harvest_nodes:
		if is_instance_valid(hn) and not hn.already_harvested and hn.visible:
			var cand_id: String = "node_%s" % str(hn.get_instance_id())
			if _autopilot.is_target_blacklisted(cand_id):
				continue
			var d: float = ppos.distance_to(hn.global_position)
			if d < best_wd:
				best_wd = d
				has_work = true
				wpos = hn.global_position
				wid_str = cand_id

	var hazard_pts: Array[Vector2] = []
	for hz in _hazard_telegraphs:
		var hs: Node2D = hz.get("node") as Node2D
		if is_instance_valid(hs):
			hazard_pts.append(hs.global_position)

	var dusk_or_low: bool = (TimeManager.current_phase == TimeManager.Phase.DUSK or TimeManager.current_phase == TimeManager.Phase.NIGHT or SaveManager.player_hp < 40.0)
	var has_heal: bool = (SaveManager.get_item_count("healing_tonic") > 0 or SaveManager.get_item_count("berries") > 0)
	var steer: Dictionary = _autopilot.step_utility(
		delta, ppos, HEARTH_POS, epos, eid_str, has_enemy, has_los,
		wpos, wid_str, has_work, dusk_or_low, hero_id, SaveManager.player_hp,
		crowd_pts, hazard_pts, has_heal
	)
	survivor.call("set_autopilot_vector", steer["dir"] as Vector2)
	var act: String = str(steer["action"])
	if not act.is_empty() and _autopilot_action_cd <= 0.0:
		if act == "heal":
			_autopilot_action_cd = 1.2
			var hres: Dictionary = RecipeCatalog.use_consumable("healing_tonic")
			if not bool(hres["ok"]):
				hres = RecipeCatalog.use_consumable("berries")
			if bool(hres["ok"]):
				hud.call("show_toast", "Auto-Healed +%d HP!" % int(hres["hp"]))
		elif act == "dodge":
			_autopilot_action_cd = 0.9
			survivor.call("trigger_dodge")
		else:
			_autopilot_action_cd = 0.62
			_on_survivor_action(act)


func _on_autopilot_toggled(flag_name: String) -> void:
	var enabled: bool = _autopilot.toggle_flag(flag_name)
	hud.call("set_autopilot_ui", _autopilot.auto_fight, _autopilot.auto_work, _autopilot.auto_home)
	hud.call("show_toast", "Auto-%s: %s" % [flag_name.capitalize(), "ON" if enabled else "OFF"])


func _on_manual_input_override() -> void:
	if _autopilot.clear_all_on_manual_input():
		survivor.call("set_autopilot_vector", Vector2.ZERO)
		hud.call("set_autopilot_ui", false, false, false)
		hud.call("show_toast", "Manual override — Autopilot paused")


func _update_water_travel_mode() -> void:
	var tx_f: float = survivor.global_position.x / float(TILE_PX)
	var ty_f: float = survivor.global_position.y / float(TILE_PX)
	var t := Vector2i(int(floor(tx_f)), int(floor(ty_f)))
	var bseed: int = SaveManager.world_seed
	var hero_id: String = GameConfig.get_active_hero_id()

	# Bridges & stepping-stone fords keep dry walking over water!
	if ChunkManager.is_bridge_tile(t.x, t.y, bseed) or ChunkManager.is_ford_tile(t.x, t.y, bseed):
		survivor.call("set_water_mode", "none")
		return

	var in_river: bool = ChunkManager.is_river_tile(t.x, t.y, bseed)
	var depth: float = ChunkManager.get_water_depth_field(bseed, tx_f, ty_f, TimeManager.current_tide)

	# Strictly dry land: NEVER trigger rafting or swimming on dry sand or shoreline edges!
	if not in_river and depth < 0.41:
		survivor.call("set_water_mode", "none")
		return

	# Shallow water (coastal shallows 0.41..0.56 or river channel):
	# Witch smoothly hovers low on broomstick with sparkle ripples; ground heroes wade!
	if in_river or depth < 0.56:
		if hero_id == "witch":
			survivor.call("set_water_mode", "hover")
		else:
			survivor.call("set_water_mode", "wade")
		return

	# Deep ocean (depth >= 0.56): rowboat / raft / swim (or Witch hover!)
	if hero_id == "witch" and SaveManager.get_item_count("rowboat") <= 0:
		survivor.call("set_water_mode", "hover")
	elif SaveManager.get_item_count("rowboat") > 0:
		survivor.call("set_water_mode", "rowboat")
	elif SaveManager.get_item_count("log_raft") > 0:
		survivor.call("set_water_mode", "raft")
	else:
		survivor.call("set_water_mode", "swim")


func _unhandled_input(event: InputEvent) -> void:
	if not bool(hud.call("is_build_mode_active")) or bool(hud.call("is_modal_open")):
		_build_dragging = false
		return

	var screen_pos := Vector2.ZERO
	var is_press: bool = false
	var is_release: bool = false
	var is_motion: bool = false

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		screen_pos = st.position
		is_press = st.pressed
		is_release = not st.pressed
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		screen_pos = sd.position
		is_motion = true
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		screen_pos = mb.position
		is_press = mb.pressed
		is_release = not mb.pressed
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		screen_pos = mm.position
		is_motion = true
	else:
		return

	var world_pos: Vector2 = get_canvas_transform().affine_inverse() * screen_pos
	var tile := Vector2i(int(floor(world_pos.x / float(TILE_PX))), int(floor(world_pos.y / float(TILE_PX))))

	if is_press:
		_build_dragging = true
		_last_drag_tile = Vector2i(-9999, -9999)
		_has_pending_tile = true
		set_build_preview_tile(tile)
		_sync_build_confirm_pill()
	elif is_release:
		_build_dragging = false
		_last_drag_tile = Vector2i(-9999, -9999)
	elif is_motion:
		set_build_preview_tile(tile)
		if _build_dragging:
			# Continuous drag paints walls/floors seamlessly while single tap uses Place/Cancel pill
			var def: Dictionary = BuildManager.find_def(_build_item_id)
			var kind: String = str(def.get("kind", ""))
			if _build_demolish or kind == "wall" or kind == "floor":
				_apply_build_at_tile(tile)
		_sync_build_confirm_pill()


func _sync_build_confirm_pill() -> void:
	if _ghost_sprite == null or hud == null:
		return
	var active: bool = bool(hud.call("is_build_mode_active")) and _has_pending_tile
	if not active:
		hud.call("update_build_confirm_pill", false, Vector2.ZERO, true)
		return
	var world_center := Vector2(float(_hover_tile.x * TILE_PX + 8), float(_hover_tile.y * TILE_PX + 8))
	var screen_pt: Vector2 = get_canvas_transform() * world_center
	var can_place: bool = _build_demolish
	if not _build_demolish:
		var surf_y: int = ChunkManager.get_curved_shore_row(_hover_tile.x, TimeManager.current_tide, SaveManager.world_seed)
		var check: Dictionary = BuildManager.check_placement(_build_item_id, _hover_tile, SaveManager.placed_structures, SaveManager.placed_floors, surf_y, HEARTH_TILE)
		can_place = (str(check["state"]) != "blocked")
	hud.call("update_build_confirm_pill", true, screen_pt, can_place)


func _on_build_confirm_requested() -> void:
	if not _has_pending_tile:
		return
	_last_drag_tile = Vector2i(-9999, -9999)
	_apply_build_at_tile(_hover_tile)
	_sync_build_confirm_pill()


func _on_build_cancel_requested() -> void:
	_has_pending_tile = false
	hud.call("update_build_confirm_pill", false, Vector2.ZERO, true)


func set_build_preview_tile(tile: Vector2i) -> void:
	_hover_tile = tile
	if _ghost_sprite == null:
		return
	var active: bool = bool(hud.call("is_build_mode_active"))
	_ghost_sprite.visible = active
	_ghost_piece_preview.visible = active and not _build_demolish
	if _ghost_border != null:
		_ghost_border.visible = active
	if _local_grid != null:
		_local_grid.visible = active
		_local_grid.queue_redraw()
	if not active:
		return

	var center := Vector2(float(tile.x * TILE_PX + 8), float(tile.y * TILE_PX + 8))
	_ghost_sprite.global_position = center
	_ghost_piece_preview.global_position = center
	if _ghost_border != null:
		_ghost_border.global_position = center
	if _local_grid != null:
		_local_grid.global_position = Vector2(float(tile.x * TILE_PX), float(tile.y * TILE_PX))

	if _build_demolish:
		var has_any: bool = SaveManager.has_structure(tile) or not SaveManager.get_floor(tile).is_empty()
		_ghost_sprite.texture = load(BuildManager.GHOST_BLOCKED if has_any else BuildManager.GHOST_VALID) as Texture2D
		_ghost_sprite.modulate = Color(1.0, 0.55, 0.5, 0.85)
		if _ghost_border != null:
			_ghost_border.default_color = Color("#FF5A52")
		return

	var surf_y: int = ChunkManager.get_curved_shore_row(tile.x, TimeManager.current_tide, SaveManager.world_seed)
	var check: Dictionary = BuildManager.check_placement(_build_item_id, tile, SaveManager.placed_structures, SaveManager.placed_floors, surf_y, HEARTH_TILE)
	var st_name: String = str(check["state"])
	_ghost_sprite.texture = load(str(check["ghost_tex"])) as Texture2D
	_ghost_sprite.modulate = Color(1.0, 1.0, 1.0, 0.85)
	if _ghost_border != null:
		_ghost_border.default_color = Color("#FFD859") if st_name == "upgrade" else (Color("#5CFF7A") if st_name == "valid" else Color("#FF5A52"))

	var def: Dictionary = BuildManager.find_def(_build_item_id)
	if not def.is_empty():
		_ghost_piece_preview.texture = load(str(def["icon"])) as Texture2D
		var kind: String = str(def["kind"])
		_ghost_piece_preview.scale = Vector2.ONE * (0.85 if (kind == "wall" or kind == "gate") else (0.95 if kind == "floor" else 0.65))
		_ghost_piece_preview.offset = Vector2.ZERO if (kind == "floor" or kind == "decor_flat") else Vector2(0, -6)
		_ghost_piece_preview.modulate = Color(1.0, 1.0, 1.0, 0.68 if st_name != "blocked" else 0.35)


func _apply_build_at_tile(tile: Vector2i) -> void:
	if tile == _last_drag_tile:
		return
	_last_drag_tile = tile
	if _build_demolish:
		var d_res: Dictionary = BuildManager.demolish(tile)
		if bool(d_res.get("ok", false)):
			_autopilot.update_structure_cell(tile, false)
			AudioManager.play_harvest_wood()
			hud.call("show_toast", "Removed %s (refunded)" % str(d_res["removed"]).replace("_", " ").capitalize())
		return
	var surf_y: int = ChunkManager.get_curved_shore_row(tile.x, TimeManager.current_tide, SaveManager.world_seed)
	var p_tile: Vector2i = _world_to_tile(survivor.global_position)
	var res: Dictionary = BuildManager.place_or_upgrade(_build_item_id, tile, surf_y, HEARTH_TILE, p_tile, true)
	if bool(res.get("ok", false)):
		var placed_st: Dictionary = SaveManager.get_structure(tile)
		var is_blk: bool = (not placed_st.is_empty()) and EnclosureChecker.is_enclosing_structure(placed_st) and str(placed_st.get("id", "")) != "gate"
		_autopilot.update_structure_cell(tile, is_blk)
		AudioManager.play_build_snap()
		if str(res.get("action", "")) == "upgrade":
			var tier_idx: int = clampi(int(res.get("tier", 2)) - 1, 0, 3)
			hud.call("show_toast", "Upgraded to %s!" % BuildManager.WALL_TIER_NAMES[tier_idx])
		set_build_preview_tile(tile)
	else:
		hud.call("show_toast", str(res.get("reason", "Cannot place here.")))


func _on_build_mode_toggled(active: bool) -> void:
	if _combat_manager != null:
		_combat_manager.build_mode_active = active
	if _ghost_sprite != null:
		_ghost_sprite.visible = active
	if _ghost_piece_preview != null:
		_ghost_piece_preview.visible = active and not _build_demolish
	if _ghost_border != null:
		_ghost_border.visible = active
	if _local_grid != null:
		_local_grid.visible = active
	if active:
		_has_pending_tile = true
		set_build_preview_tile(_world_to_tile(survivor.global_position) + Vector2i(2, 0))
		_sync_build_confirm_pill()
	else:
		_has_pending_tile = false
		hud.call("update_build_confirm_pill", false, Vector2.ZERO, true)


func _on_build_selection_changed(item_id: String, demolish_mode: bool) -> void:
	_build_item_id = item_id
	_build_demolish = demolish_mode
	set_build_preview_tile(_hover_tile)


func _on_structures_changed() -> void:
	_enclosure_dirty = true
	_rebuild_all_placed_visuals()
	_recompute_enclosure_and_comfort()


func _on_tide_changed(_new_tide: int) -> void:
	_refresh_all_chunk_tides()


func _on_hour_passed(hour: int, _day: int) -> void:
	var changed: bool = false
	for k_var in SaveManager.placed_structures.keys():
		var k: String = str(k_var)
		var st: Dictionary = SaveManager.placed_structures[k] as Dictionary
		var sid: String = str(st.get("id", ""))
		var def: Dictionary = BuildManager.find_def(sid)
		if def.is_empty():
			continue
		var kind: String = str(def["kind"])
		if kind == "crop":
			var stage: int = int(st.get("stage", 0))
			if stage < 3:
				var hg: int = int(st.get("hours_grown", 0)) + 1
				st["hours_grown"] = hg
				var next_stage: int = mini(3, int(floor(float(hg) / 3.0)))
				if next_stage != stage:
					st["stage"] = next_stage
					changed = true
		elif kind == "fish_trap":
			if not bool(st.get("filled", false)):
				var hrs: int = int(st.get("hours_grown", 0)) + 1
				st["hours_grown"] = hrs
				if hrs >= 4 or hour == 6:
					st["filled"] = true
					changed = true
	if SaveManager.well_rested_hours > 0:
		SaveManager.well_rested_hours = maxi(0, SaveManager.well_rested_hours - 1)
	if changed:
		_rebuild_all_placed_visuals()


func _rebuild_all_placed_visuals() -> void:
	floor_layer.clear()
	for k_var in SaveManager.placed_floors.keys():
		var tile: Vector2i = SaveManager.parse_tile_key(str(k_var))
		var fid: String = str(SaveManager.placed_floors[k_var])
		var idx: int = FLOOR_IDS.find(fid)
		if idx >= 0:
			floor_layer.set_cell(tile, idx, Vector2i.ZERO)

	for n_var in _structure_nodes.values():
		var n: Node = n_var as Node
		if is_instance_valid(n):
			n.queue_free()
	_structure_nodes.clear()
	_gate_entries.clear()

	for k_var in SaveManager.placed_structures.keys():
		var k: String = str(k_var)
		var tile: Vector2i = SaveManager.parse_tile_key(k)
		var st: Dictionary = SaveManager.placed_structures[k] as Dictionary
		var node: Node2D = _spawn_structure_node(k, tile, st)
		if node != null:
			entities.add_child(node)
			_structure_nodes[k] = node


func _spawn_structure_node(k: String, tile: Vector2i, st: Dictionary) -> Node2D:
	var sid: String = str(st.get("id", ""))
	var def: Dictionary = BuildManager.find_def(sid)
	if def.is_empty():
		return null

	var kind: String = str(def["kind"])
	var pos := Vector2(float(tile.x * TILE_PX + 8), float(tile.y * TILE_PX + 12))
	var tier: int = int(st.get("tier", 1))
	var hp: float = float(st.get("hp", 100.0))
	var max_hp: float = float(st.get("max_hp", 100.0))

	if kind == "wall" or kind == "gate":
		var is_gate: bool = (kind == "gate")
		var sb := StaticBody2D.new()
		sb.position = pos
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(16.0, 14.0)
		col.shape = rect
		col.position = Vector2(0, -5)
		sb.add_child(col)
		var spr := Sprite2D.new()
		var piece: int = 3 if is_gate else BuildManager.compute_wall_piece(tile, SaveManager.placed_structures)
		spr.texture = load(BuildManager.get_wall_texture_path(is_gate, tier, piece, false)) as Texture2D
		spr.scale = Vector2(0.84, 0.84)
		spr.offset = Vector2(0, -10)
		sb.add_child(spr)
		var crack_path: String = BuildManager.get_damage_crack_path(tier >= 3, hp, max_hp)
		if not crack_path.is_empty():
			var cr := Sprite2D.new()
			cr.texture = load(crack_path) as Texture2D
			cr.offset = Vector2(0, -8)
			cr.modulate = Color(1, 1, 1, 0.85)
			sb.add_child(cr)
		if is_gate:
			_gate_entries[k] = {"spr": spr, "col": col, "tier": tier, "open": false, "pos": pos}
		return sb

	var is_solid: bool = bool(def.get("solid", false))
	var root: Node2D
	if is_solid:
		var body := StaticBody2D.new()
		var cs := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(14.0, 10.0)
		cs.shape = box
		cs.position = Vector2(0, -3)
		body.add_child(cs)
		root = body
	else:
		root = Node2D.new()
	root.position = pos
	if kind == "decor_flat":
		root.z_index = -1

	if kind == "station_anim" or kind == "camp_anim":
		var sheet: String = str(def["sheet"])
		var row: int = int(def["row"])
		var c0: int = int(def.get("c0", 0))
		var fcnt: int = int(def.get("frames", 4))
		var frames := SpriteFrames.new()
		frames.add_animation(&"idle")
		frames.set_animation_loop(&"idle", true)
		frames.set_animation_speed(&"idle", 3.5)
		for i in range(fcnt):
			var tx: Texture2D = load("res://assets/art_sliced/base/%s/r%d_c%d.png" % [sheet, row, c0 + i]) as Texture2D
			if tx != null:
				frames.add_frame(&"idle", tx)
		var anim := AnimatedSprite2D.new()
		anim.sprite_frames = frames
		var anim_sc: float = 0.86 if sid == "windmill" else (0.72 if kind == "camp_anim" else 0.64)
		anim.scale = Vector2(anim_sc, anim_sc)
		anim.offset = Vector2(0, -16 if sid == "windmill" or sid == "camp_banner" else -11)
		anim.play(&"idle")
		root.add_child(anim)
		return root

	var spr := Sprite2D.new()
	if kind == "crop":
		var crow: int = int(def["row"])
		var stage: int = clampi(int(st.get("stage", 0)), 0, 3)
		spr.texture = load("res://assets/art_sliced/base/m2_08/r%d_c%d.png" % [crow, stage]) as Texture2D
		spr.scale = Vector2(0.76, 0.76)
		spr.offset = Vector2(0, -8)
		spr.material = _foliage_sway_mat
	elif kind == "fish_trap":
		var filled: bool = bool(st.get("filled", false))
		spr.texture = load("res://assets/art_sliced/base/m2_02b/%s.png" % ("r0_c2" if filled else "r0_c1")) as Texture2D
		spr.scale = Vector2(0.68, 0.68)
		spr.offset = Vector2(0, -6)
	elif kind == "wall_diag":
		spr.texture = load(str(def["icon"])) as Texture2D
		spr.scale = Vector2(0.56, 0.56)
		spr.offset = Vector2(0, -18)
	elif kind == "watchtower":
		spr.texture = load("res://assets/art_sliced/v140/diag_cliffs_wf/tower_watch_round.png") as Texture2D
		spr.scale = Vector2(0.66, 0.66)
		spr.offset = Vector2(0, -28)
		var wroof := Sprite2D.new()
		wroof.texture = load("res://assets/art_sliced/v140/modular_buildings_25d/watchtower_roof_L3.png") as Texture2D
		wroof.scale = Vector2(0.66, 0.66)
		wroof.position = Vector2(0, -44)
		wroof.z_index = 4
		wroof.material = _canopy_fade_mat
		root.add_child(wroof)
	elif kind == "gatehouse":
		spr.texture = load("res://assets/art_sliced/v140/modular_buildings_25d/gatehouse_pillars_L2.png") as Texture2D
		spr.scale = Vector2(0.70, 0.70)
		spr.offset = Vector2(0, -22)
		var garch := Sprite2D.new()
		garch.texture = load("res://assets/art_sliced/v140/modular_buildings_25d/gatehouse_arch_L3.png") as Texture2D
		garch.scale = Vector2(0.70, 0.70)
		garch.position = Vector2(0, -32)
		garch.z_index = 4
		garch.material = _canopy_fade_mat
		root.add_child(garch)
	elif kind == "waystone":
		spr.texture = load("res://assets/art_sliced/v140/modular_buildings_25d/waystone_dormant_base_L2.png") as Texture2D
		spr.scale = Vector2(0.56, 0.56)
		spr.offset = Vector2(0, -24)
		var wem := Sprite2D.new()
		wem.texture = load("res://assets/art_sliced/v140/building_fx_overlays/waystone_rune_emit.png") as Texture2D
		wem.scale = Vector2(0.56, 0.56)
		wem.position = Vector2(0, -18)
		wem.material = _glow_cyan_mat
		root.add_child(wem)
	elif kind == "defense":
		var anim_def: AnimatedSprite2D = _make_defense_visual(sid)
		if anim_def != null:
			root.add_child(anim_def)
			return root
		spr.texture = load(str(def["icon"])) as Texture2D
		spr.scale = Vector2(0.84, 0.84)
		spr.offset = Vector2(0, -10)
	else:
		spr.texture = load(str(def["icon"])) as Texture2D
		var sc: float = 0.68 if kind == "decor_flat" else 0.64
		spr.scale = Vector2(sc, sc)
		spr.offset = Vector2.ZERO if kind == "decor_flat" else Vector2(0, -10)
	if sid == "chest" and bool(st.get("starter", false)):
		root.name = "StarterChest"
	root.add_child(spr)
	return root


func _make_defense_visual(sid: String) -> AnimatedSprite2D:
	var cfg: Dictionary = {
		"saw_trap": {"dir": "vfx/m3_06", "row": 0, "c0": 0, "cnt": 4, "sc": 0.78, "off": Vector2(0, -8)},
		"rolling_drum": {"dir": "base/m3_09b", "row": 0, "c0": 0, "cnt": 4, "sc": 0.72, "off": Vector2(0, -10)},
		"mist_totem": {"dir": "vfx/m3_06", "row": 1, "c0": 0, "cnt": 2, "sc": 0.82, "off": Vector2(0, -12)},
		"storm_totem": {"dir": "vfx/m3_06", "row": 1, "c0": 2, "cnt": 2, "sc": 0.82, "off": Vector2(0, -12)},
		"rune_post": {"dir": "vfx/m3_06", "row": 2, "c0": 0, "cnt": 2, "sc": 0.80, "off": Vector2(0, -12)},
		"ember_brazier": {"dir": "vfx/m3_06", "row": 2, "c0": 2, "cnt": 2, "sc": 0.80, "off": Vector2(0, -10)},
		"ballista": {"dir": "base/m3_08", "row": 0, "c0": 0, "cnt": 4, "sc": 0.72, "off": Vector2(0, -14)},
		"catapult": {"dir": "base/m3_08", "row": 2, "c0": 0, "cnt": 4, "sc": 0.74, "off": Vector2(0, -14)},
	}
	if not cfg.has(sid):
		return null
	var d: Dictionary = cfg[sid] as Dictionary
	var frames := SpriteFrames.new()
	frames.add_animation(&"loop")
	frames.set_animation_loop(&"loop", true)
	frames.set_animation_speed(&"loop", 4.5 if sid in ["saw_trap", "rolling_drum"] else 2.8)
	for i in range(int(d["cnt"])):
		var tex: Texture2D = load("res://assets/art_sliced/%s/r%d_c%d.png" % [str(d["dir"]), int(d["row"]), int(d["c0"]) + i]) as Texture2D
		if tex != null:
			frames.add_frame(&"loop", tex)
	var anim := AnimatedSprite2D.new()
	anim.sprite_frames = frames
	anim.scale = Vector2.ONE * float(d["sc"])
	anim.offset = d["off"] as Vector2
	anim.play(&"loop")
	return anim


func _update_smart_gates() -> void:
	for g_var in _gate_entries.values():
		var gd: Dictionary = g_var as Dictionary
		var d: float = survivor.global_position.distance_to(gd["pos"] as Vector2)
		var cur_open: bool = bool(gd["open"])
		var should_open: bool = (d <= 28.0) if not cur_open else (d <= 36.0)
		if should_open != cur_open:
			gd["open"] = should_open
			var spr: Sprite2D = gd["spr"] as Sprite2D
			var col: CollisionShape2D = gd["col"] as CollisionShape2D
			if is_instance_valid(spr):
				spr.texture = load(BuildManager.get_wall_texture_path(true, int(gd["tier"]), 3, should_open)) as Texture2D
			if is_instance_valid(col):
				col.disabled = should_open
			AudioManager.play_gate_toggle()


func _recompute_enclosure_and_comfort() -> void:
	var res: Dictionary = EnclosureChecker.check_enclosure(HEARTH_TILE, SaveManager.placed_structures)
	if not bool(res["enclosed"]):
		for k_var in SaveManager.placed_structures.keys():
			var st: Dictionary = SaveManager.placed_structures[k_var] as Dictionary
			if str(st.get("id", "")) == "bed":
				var bed_res: Dictionary = EnclosureChecker.check_enclosure(SaveManager.parse_tile_key(str(k_var)), SaveManager.placed_structures)
				if bool(bed_res["enclosed"]):
					res = bed_res
					break
	_enclosure_result = res
	_enclosure_dirty = false
	if bool(_enclosure_result.get("enclosed", false)):
		SaveManager.unlock_achievement("fortifier")
	_update_comfort_hud()


func _update_comfort_hud() -> void:
	if _enclosure_dirty:
		_recompute_enclosure_and_comfort()
	var near_hearth: bool = survivor.global_position.distance_to(HEARTH_POS) <= 84.0
	var enclosed: bool = bool(_enclosure_result.get("enclosed", false))
	_comfort_score = EnclosureChecker.compute_comfort_score(enclosed, near_hearth, SaveManager.placed_floors.size(), SaveManager.placed_structures)
	hud.call("set_comfort_state", _comfort_score, enclosed)


func _world_to_tile(world_pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(world_pos.x / float(TILE_PX))), int(floor(world_pos.y / float(TILE_PX))))


func _update_streamed_chunks(force: bool) -> void:
	var cc: Vector2i = ChunkManager.world_to_chunk(survivor.global_position)
	SaveManager.mark_chunk_discovered(cc.x, cc.y)
	if not force and cc == _last_center_chunk and _last_tide == TimeManager.current_tide:
		return
	_last_center_chunk = cc
	_last_tide = TimeManager.current_tide
	var wanted: Array[Vector2i] = _chunk_manager.get_active_chunk_coords_2d(survivor.global_position)
	for k_var in _loaded_chunk_containers.keys():
		var ck: Vector2i = k_var as Vector2i
		if not wanted.has(ck):
			_unload_chunk(ck)
	_chunk_load_queue.clear()
	for ck in wanted:
		if not _loaded_chunk_containers.has(ck):
			if ck == cc:
				_load_chunk(ck.x, ck.y)
			else:
				_chunk_load_queue.append(ck)
	_chunk_load_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.distance_squared_to(cc) < b.distance_squared_to(cc)
	)


func _pump_chunk_queue(budget: int) -> void:
	var loaded_now: int = 0
	while loaded_now < budget and not _chunk_load_queue.is_empty():
		var ck: Vector2i = _chunk_load_queue.pop_front()
		if not _loaded_chunk_containers.has(ck):
			_load_chunk(ck.x, ck.y)
			loaded_now += 1


func _load_chunk(cx: int, cy: int) -> void:
	var ck := Vector2i(cx, cy)
	var data: Dictionary = ChunkManager.generate_chunk_data(SaveManager.world_seed, cx, cy)
	var c_key: String = str(data["key"])
	var start_x: int = int(data["tile_start_x"])
	var start_y: int = int(data["tile_start_y"])

	var spawned: Array[Node] = []
	_loaded_chunk_containers[ck] = spawned
	_paint_chunk_terrain_2d(ck, start_x, start_y)

	var loot_exposed: bool = ChunkManager.is_low_tide_loot_exposed(TimeManager.current_tide)
	var shadow_md: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_md.png") as Texture2D

	for res_entry in (data["resources"] as Array):
		var rd: Dictionary = res_entry as Dictionary
		var r_id: String = str(rd["id"])
		if SaveManager.is_node_removed(c_key, r_id):
			continue
		var rtype: String = str(rd["type"])
		var def: Dictionary = ChunkManager.RESOURCE_DEFS[rtype] as Dictionary
		var tile: Vector2i = rd["tile"] as Vector2i
		var node := HarvestNode.new()
		node.setup_resource(c_key, r_id, rtype, def)
		node.position = Vector2(float(tile.x * TILE_PX + 8), float(tile.y * TILE_PX + 12))
		node.harvested.connect(_on_node_harvested)
		entities.add_child(node)
		spawned.append(node)
		_harvest_nodes.append(node)

	for loot_entry in (data["loot"] as Array):
		var ld: Dictionary = loot_entry as Dictionary
		var l_id: String = str(ld["id"])
		var ltype: String = str(ld["type"])
		var def: Dictionary = ChunkManager.LOW_TIDE_LOOT_DEFS[ltype] as Dictionary
		var tile: Vector2i = ld["tile"] as Vector2i
		var opened: bool = SaveManager.is_loot_harvested(c_key, l_id)
		var node := HarvestNode.new()
		node.setup_low_tide_loot(c_key, l_id, def, opened)
		node.position = Vector2(float(tile.x * TILE_PX + 8), float(tile.y * TILE_PX + 12))
		node.set_tide_exposed(loot_exposed)
		node.harvested.connect(_on_node_harvested)
		entities.add_child(node)
		spawned.append(node)
		_harvest_nodes.append(node)

	for sp_entry in (data["scenic_props"] as Array):
		var sd: Dictionary = sp_entry as Dictionary
		var tile: Vector2i = sd["tile"] as Vector2i
		var p_node: Node2D = _make_prop_node(load(str(sd["tex"])) as Texture2D, shadow_md, Vector2(float(tile.x * TILE_PX + 8), float(tile.y * TILE_PX + 12)), Vector2(0, -18), 0.9, bool(sd["solid"]), 7.0)
		entities.add_child(p_node)
		spawned.append(p_node)

	for lm_entry in (data["landmarks"] as Array):
		var lmd: Dictionary = lm_entry as Dictionary
		var tile: Vector2i = lmd["tile"] as Vector2i
		var lm_node: Node2D = _make_prop_node(load(str(lmd["tex"])) as Texture2D, shadow_md, Vector2(float(tile.x * TILE_PX + 8), float(tile.y * TILE_PX + 12)), Vector2(0, -40), 0.95, true, 16.0)
		entities.add_child(lm_node)
		spawned.append(lm_node)

	for w_idx in range((data["wildlife"] as Array).size()):
		var wd: Dictionary = (data["wildlife"] as Array)[w_idx] as Dictionary
		var tile: Vector2i = wd["tile"] as Vector2i
		var critter := WildlifeAgent.new()
		critter.setup(str(wd["type"]), Vector2(float(tile.x * TILE_PX + 8), float(tile.y * TILE_PX + 8)), float(cx * 3 + cy * 7 + w_idx))
		entities.add_child(critter)
		spawned.append(critter)

	for nl_entry in (data["nature_loops"] as Array):
		var nd: Dictionary = nl_entry as Dictionary
		var tile: Vector2i = nd["tile"] as Vector2i
		var loop_sprite: AnimatedSprite2D = _make_nature_loop(str(nd["type"]))
		loop_sprite.position = Vector2(float(tile.x * TILE_PX + 8), float(tile.y * TILE_PX + 10))
		entities.add_child(loop_sprite)
		spawned.append(loop_sprite)

	# Painterly split-layer redwoods (L2 cedar trunk + L3 overhead canopy w/ occlusion fade) on northern chunks!
	if cy <= -1:
		var r_rng := RandomNumberGenerator.new()
		r_rng.seed = ChunkManager.hash_chunk_seed(SaveManager.world_seed + 77, cx, cy)
		var rw_trunk: Texture2D = load("res://assets/art_sliced/v140/cliffs_trees/tree_cedar_trunk_L2.png") as Texture2D
		var rw_alder: Texture2D = load("res://assets/art_sliced/v140/cliffs_trees/tree_alder_broadleaf.png") as Texture2D
		var can_tex: Texture2D = load("res://assets/art_sliced/v140/cliffs_trees/tree_redwood_canopy_L3.png") as Texture2D
		var sh_lg: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_lg.png") as Texture2D
		for _i in range(4):
			var tx: int = start_x + r_rng.randi_range(1, ChunkManager.CHUNK_TILES - 2)
			var ty: int = start_y + r_rng.randi_range(1, ChunkManager.CHUNK_TILES - 2)
			if ChunkManager.is_river_tile(tx, ty, SaveManager.world_seed) or ChunkManager.is_main_trail_tile(tx, ty):
				continue
			var b: int = ChunkManager.get_biome(SaveManager.world_seed, tx, ty)
			if b == ChunkManager.Biome.DEEP_REDWOOD or b == ChunkManager.Biome.COASTAL_MEADOW:
				var wpos := Vector2(float(tx * TILE_PX + 8), float(ty * TILE_PX + 12))
				var use_split: bool = (r_rng.randi() % 3 != 0)
				var tr: Node2D = _make_prop_node(rw_trunk if use_split else rw_alder, sh_lg, wpos, Vector2(0, -28), r_rng.randf_range(0.68, 0.80) if use_split else r_rng.randf_range(0.60, 0.72), true, 6.0)
				entities.add_child(tr)
				spawned.append(tr)
				if use_split and can_tex != null and _overhead_canopies != null:
					var cap := Sprite2D.new()
					cap.texture = can_tex
					cap.position = wpos + Vector2(0, -44)
					cap.scale = Vector2(0.84, 0.84)
					cap.material = _canopy_fade_mat
					_overhead_canopies.add_child(cap)
					spawned.append(cap)


func _unload_chunk(ck: Vector2i) -> void:
	if _loaded_chunk_containers.has(ck):
		for n_var in (_loaded_chunk_containers[ck] as Array):
			var n: Node = n_var as Node
			if is_instance_valid(n):
				if n is HarvestNode:
					_harvest_nodes.erase(n as HarvestNode)
				n.queue_free()
		_loaded_chunk_containers.erase(ck)
	var start_x: int = ck.x * ChunkManager.CHUNK_TILES
	var start_y: int = ck.y * ChunkManager.CHUNK_TILES
	for y in range(start_y, start_y + ChunkManager.CHUNK_TILES):
		for x in range(start_x, start_x + ChunkManager.CHUNK_TILES):
			var cell := Vector2i(x, y)
			water_layer.erase_cell(cell)
			ground_layer.erase_cell(cell)
			cliff_layer.erase_cell(cell)
			clutter_layer.erase_cell(cell)
			if _dg_grass_layer != null:
				_dg_grass_layer.erase_cell(cell)
			if _dg_forest_layer != null:
				_dg_forest_layer.erase_cell(cell)
			if _dg_riverbank_layer != null:
				_dg_riverbank_layer.erase_cell(cell)
			if _dg_dirt_layer != null:
				_dg_dirt_layer.erase_cell(cell)
	_chunk_water_cells.erase(ck)


func _refresh_all_chunk_tides() -> void:
	_rebuild_ocean_depth_texture(TimeManager.current_tide)
	_autopilot.sync_world_grid(SaveManager.world_seed, TimeManager.current_tide, SaveManager.placed_structures, SaveManager.get_item_count("log_raft") > 0)
	var exposed: bool = ChunkManager.is_low_tide_loot_exposed(TimeManager.current_tide)
	for ck_var in _loaded_chunk_containers.keys():
		var ck: Vector2i = ck_var as Vector2i
		_paint_chunk_terrain_2d(ck, ck.x * ChunkManager.CHUNK_TILES, ck.y * ChunkManager.CHUNK_TILES)
	for hn in _harvest_nodes:
		if is_instance_valid(hn):
			hn.set_tide_exposed(exposed)


func _is_grass_corner(tx: int, ty: int, tide: int) -> bool:
	# Exclude the 2-tile-wide northern river & waterfall plunge pool so animated flowing water shines through!
	if ChunkManager.is_river_tile(tx, ty, SaveManager.world_seed):
		return false
	if ty == 5 and (tx == 9 or tx == 10):
		return false
	var b: int = ChunkManager.get_biome(SaveManager.world_seed, tx, ty, tide)
	if b == ChunkManager.Biome.BEACH or b == ChunkManager.Biome.OCEAN_SHALLOW or b == ChunkManager.Biome.OCEAN_DEEP:
		return false
	return true


func _is_dirt_corner(tx: int, ty: int) -> bool:
	if ChunkManager.is_camp_dirt_tile(tx, ty):
		return true
	if ChunkManager.is_main_trail_tile(tx, ty) and ty <= 11:
		if ChunkManager.is_river_tile(tx, ty, SaveManager.world_seed):
			return false
		return true
	return false


func _is_river_land_corner(tx: int, ty: int, tide: int) -> bool:
	if ChunkManager.is_river_tile(tx, ty, SaveManager.world_seed):
		return false
	if ty == 5 and (tx == 9 or tx == 10):
		return false
	return _is_grass_corner(tx, ty, tide)


func _paint_chunk_terrain_2d(ck: Vector2i, start_x: int, start_y: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = ChunkManager.hash_chunk_seed(SaveManager.world_seed, ck.x, ck.y)
	var is_camp_chunk: bool = (ck.x == ChunkManager.CAMP_CHUNK_X and ck.y == ChunkManager.CAMP_CHUNK_Y)
	var tide: int = TimeManager.current_tide
	var bseed: int = SaveManager.world_seed

	var deep_cells: Array[Vector2i] = []
	var shallow_cells: Array[Vector2i] = []
	var surf_cells: Array[Vector2i] = []

	for y in range(start_y, start_y + ChunkManager.CHUNK_TILES):
		for x in range(start_x, start_x + ChunkManager.CHUNK_TILES):
			var cell := Vector2i(x, y)
			water_layer.erase_cell(cell)
			ground_layer.erase_cell(cell)
			cliff_layer.erase_cell(cell)
			clutter_layer.erase_cell(cell)

			# --- TRUE DUAL-GRID TRANSITIONS (half-tile offset -8,-8 -> ZERO stair-steps, ZERO dark green glitches!) ---
			if _dg_grass_layer != null:
				var g_tl: int = 1 if _is_grass_corner(x, y, tide) else 0
				var g_tr: int = 2 if _is_grass_corner(x + 1, y, tide) else 0
				var g_br: int = 4 if _is_grass_corner(x + 1, y + 1, tide) else 0
				var g_bl: int = 8 if _is_grass_corner(x, y + 1, tide) else 0
				var gmask: int = g_tl | g_tr | g_br | g_bl
				if gmask > 0:
					_dg_grass_layer.set_cell(cell, 0, Vector2i(gmask, 0))
				else:
					_dg_grass_layer.erase_cell(cell)

			if _dg_riverbank_layer != null:
				var in_riv_zone: bool = (y >= -8 and y <= 6)
				if in_riv_zone:
					var r_tl: int = 1 if _is_river_land_corner(x, y, tide) else 0
					var r_tr: int = 2 if _is_river_land_corner(x + 1, y, tide) else 0
					var r_br: int = 4 if _is_river_land_corner(x + 1, y + 1, tide) else 0
					var r_bl: int = 8 if _is_river_land_corner(x, y + 1, tide) else 0
					var rmask: int = r_tl | r_tr | r_br | r_bl
					if rmask > 0 and rmask < 15:
						_dg_riverbank_layer.set_cell(cell, 0, Vector2i(rmask, 3))
					else:
						_dg_riverbank_layer.erase_cell(cell)
				else:
					_dg_riverbank_layer.erase_cell(cell)

			if _dg_forest_layer != null:
				# Smooth low-frequency woodland moss strictly deep north (y <= -8) — zero checkerboard patches!
				var f_tl: int = 1 if (y <= -8 and sin(float(x) * 0.14 + float(y) * 0.08) + cos(float(y) * 0.16) > 0.35) else 0
				var f_tr: int = 2 if (y <= -8 and sin(float(x + 1) * 0.14 + float(y) * 0.08) + cos(float(y) * 0.16) > 0.35) else 0
				var f_br: int = 4 if (y + 1 <= -8 and sin(float(x + 1) * 0.14 + float(y + 1) * 0.08) + cos(float(y + 1) * 0.16) > 0.35) else 0
				var f_bl: int = 8 if (y + 1 <= -8 and sin(float(x) * 0.14 + float(y + 1) * 0.08) + cos(float(y + 1) * 0.16) > 0.35) else 0
				var fmask: int = f_tl | f_tr | f_br | f_bl
				if fmask > 0:
					_dg_forest_layer.set_cell(cell, 0, Vector2i(fmask, 5))
				else:
					_dg_forest_layer.erase_cell(cell)

			if _dg_dirt_layer != null:
				var d_tl: int = 1 if _is_dirt_corner(x, y) else 0
				var d_tr: int = 2 if _is_dirt_corner(x + 1, y) else 0
				var d_br: int = 4 if _is_dirt_corner(x + 1, y + 1) else 0
				var d_bl: int = 8 if _is_dirt_corner(x, y + 1) else 0
				var dmask: int = d_tl | d_tr | d_br | d_bl
				if dmask > 0:
					_dg_dirt_layer.set_cell(cell, 0, Vector2i(dmask, 1))
				else:
					_dg_dirt_layer.erase_cell(cell)

			# --- Subtle ground biome accents (ZERO square m4_07 (0,3) patches, ZERO ladder rungs!) ---
			var b: int = ChunkManager.get_biome(bseed, x, y, tide)
			if b == ChunkManager.Biome.DEEP_REDWOOD:
				var alt_f: int = posmod(x * 7 + y * 13, 4)
				if rng.randf() < 0.22:
					ground_layer.set_cell(cell, 0, Vector2i(9 + posmod(x + y, 3), 1), alt_f)
			elif b == ChunkManager.Biome.WILDFLOWER_HIGHLAND:
				if rng.randf() < 0.36:
					ground_layer.set_cell(cell, 4, Vector2i(0, 4))
			elif b == ChunkManager.Biome.COASTAL_MEADOW:
				if not ChunkManager.is_camp_dirt_tile(x, y) and not ChunkManager.is_main_trail_tile(x, y) and not (is_camp_chunk and x >= 12 and x <= 34 and y >= 6 and y <= 13):
					var roll: float = rng.randf()
					if roll < 0.04:
						ground_layer.set_cell(cell, 4, Vector2i(0, 4)) # Calm transparent-edge flowers!
					elif roll < 0.08:
						ground_layer.set_cell(cell, 4, Vector2i(1, 4)) # Subtle clover tuft!
			elif b == ChunkManager.Biome.SLATE_HIGHLAND:
				# Soft transparent-edge stone/clover accents instead of jarring opaque black tiles!
				var sh_roll: float = rng.randf()
				if sh_roll < 0.24:
					ground_layer.set_cell(cell, 4, Vector2i(1, 4))
				elif sh_roll < 0.34:
					ground_layer.set_cell(cell, 4, Vector2i(8, 4))
			elif b == ChunkManager.Biome.RUIN_GROVE:
				# Soft mossy stone skirts & wildflower accents so zero dark square blocks interrupt the forest!
				var rg_roll: float = rng.randf()
				if rg_roll < 0.26:
					ground_layer.set_cell(cell, 4, Vector2i(8, 4))
				elif rg_roll < 0.42:
					ground_layer.set_cell(cell, 4, Vector2i(0, 4))

			# --- Recessed 2-Tile River Bridges (with side rails & drop shadow!) & Stepping-Stone Fords ---
			if y < 2 and ChunkManager.is_river_tile(x, y, bseed):
				if ChunkManager.is_ford_tile(x, y, bseed):
					ground_layer.set_cell(cell, 4, Vector2i(6, 4))
				elif ChunkManager.is_bridge_tile(x, y, bseed):
					var left_br: bool = ChunkManager.is_bridge_tile(x - 1, y, bseed)
					var right_br: bool = ChunkManager.is_bridge_tile(x + 1, y, bseed)
					var br_col: int = 2 if not left_br else (3 if not right_br else 4)
					clutter_layer.set_cell(cell, 10, Vector2i(br_col, 4))
					# Dark drop shadow on water directly below south edge of bridge!
					if not ChunkManager.is_bridge_tile(x, y + 1, bseed) and ChunkManager.is_river_tile(x, y + 1, bseed):
						ground_layer.set_cell(Vector2i(x, y + 1), 4, Vector2i(5, 4))

			# --- Curved 2-Tile-Tall Northern Cliffline: grassy lip on cr, pure slate rock strata on cr+1! ---
			var cr: int = ChunkManager.get_cliff_row(x, bseed)
			if y == cr:
				if x >= 18 and x <= 20:
					ground_layer.set_cell(cell, 2, Vector2i(3, 3)) # Stone stair pass!
				elif x < 8 or x > 10:
					cliff_layer.set_cell(cell, 0, Vector2i(4 + (abs(x) % 5), 3))
			elif y == cr + 1:
				if x >= 18 and x <= 20:
					pass # Seamless Dual-Grid dirt pass straight through!
				elif x < 8 or x > 10:
					cliff_layer.set_cell(cell, 4, Vector2i(9, 4)) # Pure lower rock face — zero middle grass stripe!
			elif y == cr + 2 and not (x >= 18 and x <= 20) and not (x >= 8 and x <= 10):
				# Soft curved 2.5D cliff-base drop shadow hugging the meadow directly below cliff wall!
				ground_layer.set_cell(cell, 4, Vector2i(7, 4))

	# Scatter subtle dry-land beach/forest clutter strictly OFF walking lanes, water, wet sand, islets & cliff faces
	for _i in range(4 if is_camp_chunk else 6):
		var sx: int = rng.randi_range(start_x + 1, start_x + ChunkManager.CHUNK_TILES - 2)
		var sy: int = rng.randi_range(start_y + 1, start_y + ChunkManager.CHUNK_TILES - 2)
		if ChunkManager.is_main_trail_tile(sx, sy) or ChunkManager.is_camp_dirt_tile(sx, sy) or (sy < 2 and ChunkManager.is_river_tile(sx, sy, bseed)):
			continue
		var scr: int = ChunkManager.get_cliff_row(sx, bseed)
		if sy == scr or sy == scr + 1:
			continue
		var wd_c: float = ChunkManager.get_water_depth_field(bseed, float(sx) + 0.5, float(sy) + 0.5, tide)
		if wd_c >= 0.30:
			continue
		if ChunkManager.is_offshore_islet(sx, sy, ChunkManager.get_curved_shore_row(sx, tide, bseed), bseed):
			continue
		if is_camp_chunk and sx >= 12 and sx <= 35 and sy >= 6 and sy <= 13:
			continue
		var sb: int = ChunkManager.get_biome(bseed, sx, sy, tide)
		if sb == ChunkManager.Biome.BEACH:
			clutter_layer.set_cell(Vector2i(sx, sy), [0, 1, 2, 6][rng.randi_range(0, 3)], Vector2i.ZERO)
		elif sb == ChunkManager.Biome.COASTAL_MEADOW or sb == ChunkManager.Biome.DEEP_REDWOOD:
			clutter_layer.set_cell(Vector2i(sx, sy), [3, 4, 5, 7, 8][rng.randi_range(0, 4)], Vector2i.ZERO)

	_chunk_water_cells[ck] = {"deep": deep_cells, "shallow": shallow_cells, "surf": surf_cells}


func _make_nature_loop(loop_type: String) -> AnimatedSprite2D:
	var spr := AnimatedSprite2D.new()
	var frames := SpriteFrames.new()
	frames.add_animation(&"loop")
	frames.set_animation_loop(&"loop", true)
	var row: int = 0
	var fps: float = 3.2
	match loop_type:
		"sway_pine":
			row = 0
			fps = 2.6
			spr.offset = Vector2(0, -16)
			spr.material = _foliage_sway_mat
		"rustle_bush":
			row = 1
			fps = 3.0
			spr.offset = Vector2(0, -14)
			spr.material = _foliage_sway_mat
		"tide_pool":
			row = 2
			fps = 2.8
			spr.offset = Vector2(0, -10)
			spr.z_index = -1
		_:
			row = 3
			fps = 4.0
			spr.offset = Vector2(0, -14)
			spr.z_index = -1
	frames.set_animation_speed(&"loop", fps)
	for c in range(4):
		var tex: Texture2D = load("res://assets/art_sliced/props/m1_09/r%d_c%d.png" % [row, c]) as Texture2D
		if tex != null:
			frames.add_frame(&"loop", tex)
	spr.sprite_frames = frames
	spr.play(&"loop")
	return spr


func _apply_lighting() -> void:
	world_modulate.color = TimeManager.get_ambient_color()
	vignette_rect.modulate.a = TimeManager.get_vignette_alpha()

	var is_night: bool = (TimeManager.current_phase == TimeManager.Phase.NIGHT or TimeManager.crimson_tide_active)
	var nr: float = 1.0 if is_night else (0.55 if TimeManager.current_phase == TimeManager.Phase.DUSK else 0.0)
	if _glow_warm_mat != null:
		_glow_warm_mat.set_shader_parameter("night_ramp", nr)
	if _glow_cyan_mat != null:
		_glow_cyan_mat.set_shader_parameter("night_ramp", maxf(0.35, nr))

	if _shadow_skew_mat != null:
		var t: float = TimeManager.get_normalized_time()
		var use_rad: bool = is_night or TimeManager.current_phase == TimeManager.Phase.DUSK
		_shadow_skew_mat.set_shader_parameter("use_radial_light", use_rad)
		_shadow_skew_mat.set_shader_parameter("light_world_pos", HEARTH_POS)
		_shadow_skew_mat.set_shader_parameter("shadow_strength", 0.56 if use_rad else 0.42)
		var skew_x: float = lerpf(-0.52, 0.52, clampf((t - 0.25) / 0.5, 0.0, 1.0)) if not use_rad else 0.28
		_shadow_skew_mat.set_shader_parameter("shadow_skew", Vector2(skew_x, 0.14))

	if _trader_lantern_glow != null:
		var show_stall_glow: bool = is_night or TimeManager.current_phase == TimeManager.Phase.DUSK
		_trader_lantern_glow.visible = show_stall_glow
		_trader_lantern_glow.modulate.a = 0.62 if is_night else 0.36

	# Cap sunbeams gently so zero milky daytime haze occurs!
	var sb_alpha: float = minf(0.14, TimeManager.get_sunbeam_alpha())
	sunbeams_group.visible = sb_alpha > 0.01
	if sunbeams_group.visible:
		for child in sunbeams_group.get_children():
			var s: Sprite2D = child as Sprite2D
			if s != null:
				s.modulate.a = sb_alpha

	var ff_int: float = TimeManager.get_firefly_intensity()
	fireflies.emitting = ff_int > 0.08
	fireflies.modulate.a = ff_int

	var is_wet: bool = TimeManager.is_wet_weather()
	storm_rain.emitting = is_wet
	storm_embers.emitting = TimeManager.crimson_tide_active
	coastal_mist.emitting = (TimeManager.current_weather == TimeManager.WeatherState.FOG or TimeManager.current_phase == TimeManager.Phase.DAWN)
	pine_needles.emitting = (TimeManager.current_phase == TimeManager.Phase.DAY and not is_wet)


func _animate_water(delta: float) -> void:
	_water_anim_timer += delta
	if _water_anim_timer < 0.45:
		return
	_water_anim_timer = 0.0
	_water_frame_idx = (_water_frame_idx + 1) % WATER_SEQ.size()
	var col: int = WATER_SEQ[_water_frame_idx]
	for data_var in _chunk_water_cells.values():
		var d: Dictionary = data_var as Dictionary
		for cell in (d["deep"] as Array):
			water_layer.set_cell(cell as Vector2i, 0, Vector2i(col, 0))
		for cell in (d["shallow"] as Array):
			water_layer.set_cell(cell as Vector2i, 0, Vector2i(col, 1))
		for cell in (d["surf"] as Array):
			water_layer.set_cell(cell as Vector2i, 0, Vector2i(col, 2))


func _animate_sunbeams(delta: float) -> void:
	if not sunbeams_group.visible:
		return
	_sunbeam_time += delta
	var children: Array[Node] = sunbeams_group.get_children()
	for i in range(children.size()):
		var s: Sprite2D = children[i] as Sprite2D
		if s != null and i < _sunbeam_base_xs.size():
			s.position.x = _sunbeam_base_xs[i] + sin(_sunbeam_time * 0.42 + float(i) * 1.9) * 8.0


func _setup_tilesets() -> void:
	var water_ts := TileSet.new()
	water_ts.tile_size = Vector2i(TILE_PX, TILE_PX)
	var water_src := TileSetAtlasSource.new()
	water_src.texture = load(ATLAS_WATER_PATH) as Texture2D
	water_src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	for y in range(3):
		for x in range(3):
			water_src.create_tile(Vector2i(x, y))
	water_ts.add_source(water_src, 0)
	water_layer.tile_set = water_ts

	var ground_ts := TileSet.new()
	ground_ts.tile_size = Vector2i(TILE_PX, TILE_PX)
	# Real solid physics collision layer for cliff walls so players cannot walk on cliffs!
	ground_ts.add_physics_layer(0)
	ground_ts.set_physics_layer_collision_layer(0, 1)
	ground_ts.set_physics_layer_collision_mask(0, 1)
	var cliff_poly := PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)])
	var ground_src := TileSetAtlasSource.new()
	ground_src.texture = load(ATLAS_GROUND_PATH) as Texture2D
	ground_src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	# Must add source to TileSet BEFORE creating TileData physics polygons so layer 0 exists!
	ground_ts.add_source(ground_src, 0)
	for y in range(7):
		for x in range(12):
			var coords := Vector2i(x, y)
			ground_src.create_tile(coords)
			# Solid collision on slate cliff rock face tiles (row 3 cols 4..11)
			if y == 3 and x >= 4:
				var td: TileData = ground_src.get_tile_data(coords, 0)
				if td != null:
					td.add_collision_polygon(0)
					td.set_collision_polygon_points(0, 0, cliff_poly)
			# Add deterministic H/V flip alternatives on smooth sand (4..7, 0) & calm meadow (9..11, 1)
			if (y == 0 and x >= 4 and x <= 7) or (y == 1 and x >= 9 and x <= 11):
				for alt_i in range(1, 4):
					ground_src.create_alternative_tile(coords, alt_i)
					var atd: TileData = ground_src.get_tile_data(coords, alt_i)
					if atd != null:
						atd.flip_h = ((alt_i & 1) != 0)
						atd.flip_v = ((alt_i & 2) != 0)

	var m407_src := TileSetAtlasSource.new()
	m407_src.texture = load(ATLAS_M407_PATH) as Texture2D
	m407_src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	for y in range(4):
		for x in range(4):
			m407_src.create_tile(Vector2i(x, y))
	ground_ts.add_source(m407_src, 1)

	var m502_src := TileSetAtlasSource.new()
	m502_src.texture = load(ATLAS_M502_PATH) as Texture2D
	m502_src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	for y in range(4):
		for x in range(4):
			m502_src.create_tile(Vector2i(x, y))
	ground_ts.add_source(m502_src, 2)

	# Source 3: M5-09 Seamless 2D Curved Corners (kept registered for compatibility)
	var m509_src := TileSetAtlasSource.new()
	m509_src.texture = load(ATLAS_M509_PATH) as Texture2D
	m509_src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	for y in range(4):
		for x in range(4):
			m509_src.create_tile(Vector2i(x, y))
	ground_ts.add_source(m509_src, 3)

	# Source 4: v1.2.0 Seam-Free Dual-Grid Utility Row (calm flowers, clover, ford, bridge shadow, cliff shadow, pure lower cliff strata!)
	var dg_util_src := TileSetAtlasSource.new()
	dg_util_src.texture = load(ATLAS_DUAL_GRID_PATH) as Texture2D
	dg_util_src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	ground_ts.add_source(dg_util_src, 4)
	for x in range(16):
		dg_util_src.create_tile(Vector2i(x, 4))
		if x == 9:
			var ctd: TileData = dg_util_src.get_tile_data(Vector2i(x, 4), 0)
			if ctd != null:
				ctd.add_collision_polygon(0)
				ctd.set_collision_polygon_points(0, 0, cliff_poly)

	ground_layer.tile_set = ground_ts
	cliff_layer.tile_set = ground_ts

	var floor_ts := TileSet.new()
	floor_ts.tile_size = Vector2i(TILE_PX, TILE_PX)
	for i in range(FLOOR_IDS.size()):
		var f_tex: Texture2D = load(str(BuildManager.FLOOR_TEXTURES[FLOOR_IDS[i]])) as Texture2D
		if f_tex == null:
			continue
		var f_src := TileSetAtlasSource.new()
		f_src.texture = f_tex
		f_src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
		f_src.create_tile(Vector2i(0, 0))
		floor_ts.add_source(f_src, i)
	floor_layer.tile_set = floor_ts

	var clutter_ts := TileSet.new()
	clutter_ts.tile_size = Vector2i(TILE_PX, TILE_PX)
	var src_id: int = 0
	for r in range(3):
		for c in range(3):
			var c_tex: Texture2D = load("res://assets/art_sliced/props/m0_03/r%d_c%d.png" % [r, c]) as Texture2D
			if c_tex == null:
				continue
			var c_src := TileSetAtlasSource.new()
			c_src.texture = c_tex
			c_src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
			c_src.create_tile(Vector2i(0, 0))
			clutter_ts.add_source(c_src, src_id)
			src_id += 1
	var br_src := TileSetAtlasSource.new()
	br_src.texture = load("res://assets/art_sliced/terrain/m5_02/r3_c1.png") as Texture2D
	br_src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	br_src.create_tile(Vector2i(0, 0))
	clutter_ts.add_source(br_src, 9)
	# Source 10: v1.2.0 Raised Wooden Bridge with Side Rails (Row 4 cols 2, 3, 4)
	var br_v120_src := TileSetAtlasSource.new()
	br_v120_src.texture = load(ATLAS_DUAL_GRID_PATH) as Texture2D
	br_v120_src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	for bx in range(2, 6):
		br_v120_src.create_tile(Vector2i(bx, 4))
	clutter_ts.add_source(br_v120_src, 10)
	clutter_layer.tile_set = clutter_ts


func _setup_build_ghost() -> void:
	_local_grid = _LocalGridOverlay.new()
	_local_grid.z_index = 5
	_local_grid.visible = false
	add_child(_local_grid)
	_ghost_sprite = Sprite2D.new()
	_ghost_sprite.z_index = 6
	_ghost_sprite.scale = Vector2(1.08, 1.08)
	_ghost_sprite.visible = false
	add_child(_ghost_sprite)
	_ghost_piece_preview = Sprite2D.new()
	_ghost_piece_preview.z_index = 7
	_ghost_piece_preview.visible = false
	add_child(_ghost_piece_preview)
	_ghost_border = Line2D.new()
	_ghost_border.z_index = 8
	_ghost_border.width = 1.5
	_ghost_border.closed = true
	_ghost_border.points = PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)])
	_ghost_border.visible = false
	add_child(_ghost_border)


class _LocalGridOverlay extends Node2D:
	# Draws faint local snap-to-grid lines strictly within 4 tiles around cursor
	func _draw() -> void:
		var c := Color(1.0, 0.96, 0.84, 0.21)
		for i in range(-4, 6):
			var p: float = float(i * 16)
			draw_line(Vector2(p, -64.0), Vector2(p, 80.0), c, 1.0)
			draw_line(Vector2(-64.0, p), Vector2(80.0, p), c, 1.0)


class _FocusRing extends Node2D:
	var pulse: float = 0.0
	func _draw() -> void:
		var rx: float = 12.0 + sin(pulse) * 1.6
		var ry: float = 6.0 + sin(pulse) * 0.8
		var pts := PackedVector2Array()
		for i in range(25):
			var a: float = TAU * float(i) / 24.0
			pts.append(Vector2(cos(a) * rx, sin(a) * ry))
		draw_polyline(pts, Color(1.0, 0.89, 0.58, 0.72 + 0.18 * sin(pulse)), 1.5)


func _setup_world_prompt() -> void:
	# Crisp v1.4.0 brass focus bracket strictly at z_index = -1 (under feet!)
	var ring_root := Node2D.new()
	ring_root.z_index = -1
	ring_root.visible = false
	var br := Sprite2D.new()
	br.name = "BracketSprite"
	var br_path: String = "res://assets/art_sliced/v140/vfx_static/focus_brass_bracket.png"
	if ResourceLoader.exists(br_path):
		br.texture = load(br_path) as Texture2D
	br.scale = Vector2(0.56, 0.36)
	br.modulate = Color(1.0, 0.96, 0.80, 0.92)
	ring_root.add_child(br)
	_focus_ring = ring_root
	add_child(_focus_ring)

	_prompt_badge = Sprite2D.new()
	_prompt_badge.scale = Vector2(0.36, 0.36)
	_prompt_badge.z_index = 9
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_prompt_badge.material = mat
	_prompt_badge.visible = false
	add_child(_prompt_badge)

	_focus_pill = PanelContainer.new()
	_focus_pill.z_index = 10
	_focus_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_pill.add_theme_stylebox_override("panel", TidewoodUITheme.make_strip_style(6.0, 2.0, Color(0.18, 0.14, 0.12, 0.92)))
	_focus_pill_lbl = Label.new()
	TidewoodUITheme.style_label(_focus_pill_lbl, 6, TidewoodUITheme.COL_GOLD, 2)
	_focus_pill.add_child(_focus_pill_lbl)
	_focus_pill.visible = false
	add_child(_focus_pill)


func _update_world_prompt() -> void:
	if _prompt_badge == null:
		return
	if bool(hud.call("is_build_mode_active")) or bool(hud.call("is_modal_open")):
		_prompt_badge.visible = false
		_focus_ring.visible = false
		_focus_pill.visible = false
		return

	# Hide world interact prompts cleanly during active combat & auto-hide utility microbar!
	var in_combat: bool = (_swarm_manager != null and _swarm_manager.spatial_hash.find_nearest(survivor.global_position, 96.0) >= 0) or (_crimson_boss != null and _crimson_boss.is_alive()) or (_treant_boss != null and _treant_boss.is_alive()) or (_abyssal_boss != null and _abyssal_boss.is_alive())
	_in_combat_flag = in_combat
	if in_combat:
		_prompt_badge.visible = false
		_focus_ring.visible = false
		_focus_pill.visible = false
		return

	_focus_pulse_t += get_process_delta_time() * 4.2
	var ppos: Vector2 = survivor.global_position
	var best_pos := Vector2.ZERO
	var best_ring := Vector2.ZERO
	var best_key: String = ""
	var best_label: String = ""
	var best_d: float = 48.0

	# Single-target highlighting: ONLY the 1 closest interactable inside range!
	var d_altar: float = ppos.distance_to(RELIC_ALTAR_POS)
	if d_altar < best_d:
		best_d = d_altar
		best_pos = RELIC_ALTAR_POS + Vector2(0, -38)
		best_ring = RELIC_ALTAR_POS + Vector2(0, 2)
		best_key = "travel"
		best_label = "Relics"
	var d_gazebo: float = ppos.distance_to(GAZEBO_POS + Vector2(0, 10))
	if d_gazebo < best_d:
		best_d = d_gazebo
		best_pos = GAZEBO_POS + Vector2(0, -38)
		best_ring = GAZEBO_POS + Vector2(0, 8)
		best_key = "gather"
		best_label = "Craft"
	var d_cabin: float = ppos.distance_to(HOMESTEAD_POS + Vector2(0, 12))
	if d_cabin < best_d:
		best_d = d_cabin
		best_pos = HOMESTEAD_POS + Vector2(0, -40)
		best_ring = HOMESTEAD_POS + Vector2(0, 10)
		best_key = "travel"
		best_label = "Cabin"
	var d_chest: float = ppos.distance_to(STARTER_CHEST_POS)
	if d_chest < best_d:
		best_d = d_chest
		best_pos = STARTER_CHEST_POS + Vector2(0, -24)
		best_ring = STARTER_CHEST_POS + Vector2(0, 2)
		best_key = "gather"
		best_label = "Chest"
	var d_lh: float = ppos.distance_to(LIGHTHOUSE_POS)
	if d_lh < best_d:
		best_d = d_lh
		best_pos = LIGHTHOUSE_POS + Vector2(0, -52)
		best_ring = LIGHTHOUSE_POS + Vector2(0, 4)
		best_key = "travel"
		best_label = "Beacon"
	for tpos in [TRADER_MERCHANT_POS, TRADER_HERBALIST_POS]:
		var d: float = ppos.distance_to(tpos)
		if d < best_d:
			best_d = d
			best_pos = tpos + Vector2(0, -34)
			best_ring = tpos + Vector2(0, 2)
			best_key = "talk"
			best_label = "Trade"
	for ws in SaveManager.get_waystones_list():
		var wt: Vector2i = ws["tile"] as Vector2i
		if wt == CAMP_WAYSTONE_TILE and _camp_waystone_node != null and not _camp_waystone_node.visible:
			continue
		var wp := Vector2(float(wt.x * TILE_PX + 8), float(wt.y * TILE_PX + 10))
		var d: float = ppos.distance_to(wp)
		if d < best_d:
			best_d = d
			best_pos = wp + Vector2(0, -36)
			best_ring = wp + Vector2(0, 2)
			best_key = "travel"
			best_label = "Waystone"
	var in_water_now: bool = (str(survivor.call("get_water_mode")) != "none")
	if not in_water_now:
		for hn in _harvest_nodes:
			if is_instance_valid(hn) and not hn.already_harvested and hn.visible:
				var d: float = ppos.distance_to(hn.global_position)
				if d < best_d:
					best_d = d
					best_pos = hn.global_position + Vector2(0, -28)
					best_ring = hn.global_position + Vector2(0, 2)
					best_key = "gather"
					best_label = "Gather"
	var d_hearth: float = ppos.distance_to(HEARTH_POS)
	if best_key.is_empty() and not in_water_now and d_hearth <= 52.0:
		best_pos = HEARTH_POS + Vector2(0, -28)
		best_ring = HEARTH_POS + Vector2(0, 1)
		best_key = "travel"
		best_label = "Hearth"
	if best_key.is_empty() and not in_water_now:
		var t: Vector2i = _world_to_tile(ppos)
		var sy: int = ChunkManager.get_curved_shore_row(t.x, TimeManager.current_tide, SaveManager.world_seed)
		if t.y == sy - 1 or ChunkManager.is_bridge_tile(t.x, t.y, SaveManager.world_seed):
			best_pos = ppos + Vector2(0, -34)
			best_ring = ppos
			best_key = "boat"
			best_label = "Fish"

	var show_focus: bool = not best_key.is_empty()
	_prompt_badge.visible = show_focus
	_focus_ring.visible = show_focus
	_focus_pill.visible = show_focus
	if show_focus:
		_prompt_badge.texture = _prompt_tex_cache.get(best_key) as Texture2D
		_prompt_badge.global_position = best_pos + Vector2(-18.0, 0.0)
		_focus_pill_lbl.text = best_label
		_focus_pill.global_position = best_pos + Vector2(-8.0, -9.0)
		_focus_ring.global_position = best_ring
		var bsp: Sprite2D = _focus_ring.get_node_or_null("BracketSprite") as Sprite2D
		if bsp != null:
			var psc: float = 1.0 + sin(_focus_pulse_t) * 0.08
			bsp.scale = Vector2(0.56 * psc, 0.36 * psc)


func _setup_traders_and_waystones() -> void:
	var sh_sm: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_sm.png") as Texture2D
	var sh_md: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_md.png") as Texture2D
	# Isolated East Coastal Dock Alcove — Modular Trader Counter (L2) + Awning (L3) + Swaying Lantern + Apothecary Tent (L3)!
	_assemble_modular_building("TraderStallModular", TRADER_STALL_POS, "trader_counter_L2.png", "trader_awning_L3.png", Vector2(0, -14), Vector2(0, -24), 0.72, true, Vector2(36, 12), sh_md)
	var ap_roof := Sprite2D.new()
	ap_roof.texture = load("res://assets/art_sliced/v140/modular_buildings_25d/apothecary_tent_roof_L3.png") as Texture2D
	ap_roof.position = TRADER_HERBALIST_POS + Vector2(24, -18)
	ap_roof.scale = Vector2(0.58, 0.58)
	ap_roof.material = _canopy_fade_mat
	_overhead_canopies.add_child(ap_roof)
	_modular_l3_roofs.append(ap_roof)

	# Swaying lantern overlay attached beside Trader awning
	var lant := Sprite2D.new()
	lant.texture = _lantern_sway_tex[0] if not _lantern_sway_tex.is_empty() else null
	lant.position = TRADER_STALL_POS + Vector2(-24, -18)
	lant.scale = Vector2(0.45, 0.45)
	lant.z_index = 5
	entities.add_child(lant)
	_swaying_lanterns.append(lant)

	# Lightweight unshaded additive lantern glow sprite at Trader stall (ZERO extra PointLight2D!)
	_trader_lantern_glow = Sprite2D.new()
	_trader_lantern_glow.name = "TraderStallGlow"
	_trader_lantern_glow.texture = load("res://assets/runtime/textures/pointlight_lantern_warm.png") as Texture2D
	_trader_lantern_glow.position = TRADER_STALL_POS + Vector2(0, -8)
	_trader_lantern_glow.scale = Vector2(0.76, 0.56)
	_trader_lantern_glow.z_index = 2
	var stall_mat := CanvasItemMaterial.new()
	stall_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	stall_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_trader_lantern_glow.material = stall_mat
	_trader_lantern_glow.modulate = Color(1.0, 0.82, 0.48, 0.58)
	_trader_lantern_glow.visible = false
	entities.add_child(_trader_lantern_glow)

	for pair in [[TRADER_MERCHANT_POS, 0], [TRADER_HERBALIST_POS, 1]]:
		var npc := Node2D.new()
		npc.position = pair[0] as Vector2
		var sh := Sprite2D.new()
		sh.texture = sh_sm
		sh.material = _shadow_skew_mat
		sh.modulate = Color(1, 1, 1, 0.72)
		sh.z_index = -1
		npc.add_child(sh)
		var anim := AnimatedSprite2D.new()
		var fr := SpriteFrames.new()
		fr.add_animation(&"idle")
		fr.set_animation_loop(&"idle", true)
		fr.set_animation_speed(&"idle", 1.2)
		var ri: int = int(pair[1])
		fr.add_frame(&"idle", load("res://assets/art_sliced/characters/m4_04/r%d_c0.png" % ri) as Texture2D)
		fr.add_frame(&"idle", load("res://assets/art_sliced/characters/m4_04/r%d_c2.png" % ri) as Texture2D)
		anim.sprite_frames = fr
		anim.offset = Vector2(0, -16)
		anim.play(&"idle")
		npc.add_child(anim)
		entities.add_child(npc)

	SaveManager.register_waystone(CAMP_WAYSTONE_TILE, "Camp Hearth", true)
	SaveManager.register_waystone(NORTH_WAYSTONE_TILE, "Redwood Bridge", false)
	for ws in SaveManager.get_waystones_list():
		var wt: Vector2i = ws["tile"] as Vector2i
		var wpos := Vector2(float(wt.x * TILE_PX + 8), float(wt.y * TILE_PX + 12))
		var wp_node := Node2D.new()
		wp_node.position = wpos
		var sh := Sprite2D.new()
		sh.texture = sh_md
		sh.material = _shadow_skew_mat
		sh.z_index = -1
		wp_node.add_child(sh)
		# Modular Waystone: dormant L2 stone base + additive glowing rune emit overlay!
		var sp := Sprite2D.new()
		sp.texture = load("res://assets/art_sliced/v140/modular_buildings_25d/waystone_dormant_base_L2.png") as Texture2D
		sp.offset = Vector2(0, -24)
		sp.scale = Vector2(0.56, 0.56)
		sp.modulate = PROP_MUTE
		wp_node.add_child(sp)
		var emit := Sprite2D.new()
		emit.name = "GlowEmit"
		emit.texture = load("res://assets/art_sliced/v140/building_fx_overlays/waystone_rune_emit.png") as Texture2D
		emit.position = Vector2(0, -18)
		emit.scale = Vector2(0.56, 0.56)
		emit.visible = bool(ws["lit"])
		emit.material = _glow_cyan_mat
		wp_node.add_child(emit)
		entities.add_child(wp_node)
		_waystone_sprites[str(ws["key"])] = sp
		if wt == CAMP_WAYSTONE_TILE:
			_camp_waystone_node = wp_node
			wp_node.visible = (SaveManager.homestead_tier >= 2)


func _refresh_waystone_visuals() -> void:
	for ws in SaveManager.get_waystones_list():
		var k: String = str(ws["key"])
		if _waystone_sprites.has(k):
			var sp: Sprite2D = _waystone_sprites[k] as Sprite2D
			if is_instance_valid(sp):
				var glow: Node = sp.get_parent().get_node_or_null("GlowEmit")
				if glow != null:
					(glow as Sprite2D).visible = bool(ws["lit"])


func _setup_companions() -> void:
	var starts: Array[Array] = [
		["ollie", HEARTH_POS + Vector2(-28, 22)],
		["fenn", HEARTH_POS + Vector2(26, 18)],
		["chubby", HEARTH_POS + Vector2(-10, 38)],
		["wisp", HEARTH_POS + Vector2(18, -14)],
	]
	for i in range(starts.size()):
		var entry: Array = starts[i]
		var comp := CompanionAgent.new()
		comp.setup(str(entry[0]), entry[1] as Vector2, HEARTH_POS, i)
		comp.chore_deposited.connect(func(cid: String, iid: String, qty: int) -> void:
			hud.call("show_toast", "%s stored +%d %s!" % [cid.capitalize(), qty, RecipeCatalog.get_item_name(iid)])
		)
		comp.threat_alerted.connect(func(cid: String, _epos: Vector2) -> void:
			hud.call("show_toast", "%s alerts: Beasts near camp!" % cid.capitalize())
		)
		comp.healed_player.connect(func(amt: float) -> void:
			hud.call("show_toast", "Wisp healed +%d HP!" % int(amt))
		)
		comp.pet_play_triggered.connect(func(_cid: String, play_lbl: String, _p: Vector2) -> void:
			hud.call("show_toast", play_lbl)
		)
		entities.add_child(comp)
		_companions.append(comp)
	if _companions.size() >= 2:
		_companions[0].set_play_partner(_companions[1])
		_companions[1].set_play_partner(_companions[0])


func _spawn_teleport_vfx(pos: Vector2) -> void:
	var sp := Sprite2D.new()
	sp.texture = load("res://assets/art_sliced/vfx/m4_09/r1_c0.png") as Texture2D
	sp.position = pos + Vector2(0, -14)
	sp.scale = Vector2(1.2, 1.2)
	sp.z_index = 8
	sp.material = _glow_cyan_mat
	add_child(sp)
	_vfx_temp.append({"node": sp, "t": 0.0, "dur": 0.65, "dir": "m4_09", "row": 1, "keep": false})


func _tick_temp_vfx(delta: float) -> void:
	for i in range(_vfx_temp.size() - 1, -1, -1):
		var v: Dictionary = _vfx_temp[i]
		var sp: Sprite2D = v["node"] as Sprite2D
		var t: float = float(v["t"]) + delta
		var dur: float = float(v["dur"])
		v["t"] = t
		if t >= dur or not is_instance_valid(sp):
			if is_instance_valid(sp):
				if bool(v.get("keep", false)):
					sp.visible = false
				else:
					sp.queue_free()
			_vfx_temp.remove_at(i)
			continue
		var fi: int = clampi(int(floor((t / dur) * 4.0)), 0, 3)
		var ck: String = "%s:%d:%d" % [str(v.get("dir", "m4_09")), int(v.get("row", 1)), fi]
		if _temp_vfx_cache.has(ck):
			sp.texture = _temp_vfx_cache[ck] as Texture2D


func _on_waystone_travel_requested(tile: Vector2i, label: String) -> void:
	SaveManager.light_waystone(tile)
	_spawn_teleport_vfx(survivor.global_position)
	var dest := Vector2(float(tile.x * TILE_PX + 8), float(tile.y * TILE_PX + 22))
	survivor.global_position = dest
	_update_streamed_chunks(true)
	_spawn_teleport_vfx(dest)
	AudioManager.play_teleport()
	hud.call("show_toast", "Fast-traveled to %s!" % label)


func _check_landmark_discovery() -> void:
	var ppos: Vector2 = survivor.global_position
	for lm in ChunkManager.LANDMARK_PLACEMENTS:
		var lt := Vector2i(int(lm["cx"]) * 16 + (lm["local"] as Vector2i).x, int(lm["cy"]) * 16 + (lm["local"] as Vector2i).y)
		var wp := Vector2(float(lt.x * TILE_PX + 8), float(lt.y * TILE_PX + 8))
		if ppos.distance_to(wp) <= 84.0:
			var lid: String = str(lm["id"])
			if SaveManager.mark_landmark_found(lid, str(lm["type"]), lt, str(lm["name"])):
				hud.call("show_toast", "Discovered: %s!" % str(lm["name"]))
				AudioManager.play_sfx("shrine", -9.0)


func _populate_camp_props() -> void:
	var rw_trunk: Texture2D = load("res://assets/art_sliced/v140/cliffs_trees/tree_cedar_trunk_L2.png") as Texture2D
	var rw_alder: Texture2D = load("res://assets/art_sliced/v140/cliffs_trees/tree_alder_broadleaf.png") as Texture2D
	var rw_full: Texture2D = load("res://assets/art_sliced/v140/cliffs_trees/tree_redwood_full.png") as Texture2D
	var shadow_lg: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_lg.png") as Texture2D
	var shadow_md: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_md.png") as Texture2D
	var can_tex: Texture2D = load("res://assets/art_sliced/v140/cliffs_trees/tree_redwood_canopy_L3.png") as Texture2D

	var tree_spots: Array[Array] = [
		[Vector2(126, 48), 1, 0.78],
		[Vector2(218, 44), 0, 0.74],
		[Vector2(428, 46), 1, 0.78],
		[Vector2(506, 50), 2, 0.72],
		[Vector2(114, 134), 1, 0.76],
		[Vector2(552, 118), 0, 0.72],
	]
	for t in tree_spots:
		var tpos: Vector2 = t[0] as Vector2
		var kind_t: int = int(t[1])
		var sc: float = float(t[2])
		var tex_use: Texture2D = rw_trunk if kind_t == 1 else (rw_alder if kind_t == 2 else rw_full)
		entities.add_child(_make_prop_node(tex_use, shadow_lg, tpos, Vector2(0, -32), sc, true, 6.0))
		if kind_t == 1 and can_tex != null and _overhead_canopies != null:
			var cap := Sprite2D.new()
			cap.texture = can_tex
			cap.position = tpos + Vector2(0, -48)
			cap.scale = Vector2(0.86, 0.86)
			cap.modulate = PROP_MUTE
			cap.material = _canopy_fade_mat
			_overhead_canopies.add_child(cap)

	var boulder: Texture2D = load("res://assets/art_sliced/v140/cliffs_trees/rock_mossy_cluster.png") as Texture2D
	var log_tex: Texture2D = load("res://assets/art_sliced/v140/cliffs_trees/prop_mossy_log_shrooms.png") as Texture2D
	for p in [
		[boulder, shadow_md, Vector2(168, 92), 0.56, true, 8.0],
		[boulder, shadow_md, Vector2(442, 92), 0.58, true, 9.0],
		[log_tex, shadow_md, Vector2(156, 184), 0.58, true, 6.0],
	]:
		var pn: Node2D = _make_prop_node(p[0] as Texture2D, p[1] as Texture2D, p[2] as Vector2, Vector2(0, -18), float(p[3]), bool(p[4]), float(p[5]))
		entities.add_child(pn)


func _make_prop_node(tex: Texture2D, shadow_tex: Texture2D, pos: Vector2, offset: Vector2, sc: float, solid: bool, col_radius: float) -> Node2D:
	var body: Node2D
	if solid:
		var sb := StaticBody2D.new()
		var col := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = col_radius
		col.shape = circle
		col.position = Vector2(0, -2)
		sb.add_child(col)
		body = sb
	else:
		body = Node2D.new()
	body.position = pos
	if shadow_tex != null:
		var sh := Sprite2D.new()
		sh.texture = shadow_tex
		sh.material = _shadow_skew_mat
		sh.position = Vector2(0, -1)
		sh.scale = Vector2.ONE * sc
		sh.z_index = -1
		body.add_child(sh)
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.offset = offset
	spr.scale = Vector2.ONE * sc
	# Layer 2A: mute static props slightly relative to Layer 2B heroes/enemies/loot
	spr.modulate = PROP_MUTE
	body.add_child(spr)
	return body


func _setup_sunbeams() -> void:
	_sunbeam_base_xs.clear()
	for child in sunbeams_group.get_children():
		var s: Sprite2D = child as Sprite2D
		if s != null:
			_sunbeam_base_xs.append(s.position.x)


func _try_interact_homestead_or_lighthouse() -> bool:
	if survivor.global_position.distance_to(RELIC_ALTAR_POS) <= 44.0:
		if _combat_manager != null:
			var choices: Array[Dictionary] = _combat_manager.relic_system.roll_upgrade_choices(3)
			hud.call("open_relic_upgrade", choices, _combat_manager.level)
			get_tree().paused = true
		return true
	if survivor.global_position.distance_to(GAZEBO_POS + Vector2(0, 12)) <= 44.0:
		hud.call("open_crafting", "Tools")
		return true
	if survivor.global_position.distance_to(HOMESTEAD_POS + Vector2(0, 14)) <= 46.0:
		hud.call("open_homestead_interior", _comfort_score)
		return true
	if survivor.global_position.distance_to(STARTER_CHEST_POS) <= 36.0:
		AudioManager.play_sfx("chest_open", -9.0)
		hud.call("open_inventory", false)
		return true
	if survivor.global_position.distance_to(LIGHTHOUSE_POS) <= 48.0:
		if not bool(SaveManager.landmarks_restored.get("lighthouse", false)):
			SaveManager.restore_landmark("lighthouse")
			_refresh_homestead_visuals()
			AudioManager.play_sfx("hearth_ignite", -6.0)
			hud.call("show_toast", "Coastal Lighthouse Ignited!")
			return true
	return false


func _try_interact_trader() -> bool:
	if survivor.global_position.distance_to(TRADER_MERCHANT_POS) <= 44.0:
		hud.call("open_trade_modal", "merchant", "buy")
		return true
	if survivor.global_position.distance_to(TRADER_HERBALIST_POS) <= 44.0:
		hud.call("open_trade_modal", "herbalist", "buy")
		return true
	return false


func _try_interact_waystone() -> bool:
	for ws in SaveManager.get_waystones_list():
		var wt: Vector2i = ws["tile"] as Vector2i
		var wp := Vector2(float(wt.x * TILE_PX + 8), float(wt.y * TILE_PX + 10))
		if survivor.global_position.distance_to(wp) <= 44.0:
			if not bool(ws["lit"]):
				SaveManager.light_waystone(wt)
				_spawn_teleport_vfx(wp)
				AudioManager.play_teleport()
				hud.call("show_toast", "Awakened %s Waystone!" % str(ws["name"]))
				return true
			var comp_pos: Array[Vector2] = []
			for c in _companions:
				if is_instance_valid(c):
					comp_pos.append(c.global_position)
			hud.call("open_world_map", _world_to_tile(survivor.global_position), comp_pos)
			return true
	return false


func _try_interact_structure() -> bool:
	var best_key: String = ""
	var best_dist: float = 42.0
	for k_var in SaveManager.placed_structures.keys():
		var k: String = str(k_var)
		var st: Dictionary = SaveManager.placed_structures[k] as Dictionary
		var sid: String = str(st.get("id", ""))
		var def: Dictionary = BuildManager.find_def(sid)
		if def.is_empty():
			continue
		var kind: String = str(def["kind"])
		var interactable: bool = (kind == "crop" and int(st.get("stage", 0)) >= 3) or (kind == "fish_trap" and bool(st.get("filled", false))) or sid == "chest" or sid == "bed" or STATION_TO_PILLAR.has(sid)
		if not interactable:
			continue
		var tile: Vector2i = SaveManager.parse_tile_key(k)
		var wp := Vector2(float(tile.x * TILE_PX + 8), float(tile.y * TILE_PX + 10))
		var d: float = survivor.global_position.distance_to(wp)
		if d < best_dist:
			best_dist = d
			best_key = k

	if best_key.is_empty():
		return false
	var st: Dictionary = SaveManager.placed_structures[best_key] as Dictionary
	var sid: String = str(st.get("id", ""))
	var def: Dictionary = BuildManager.find_def(sid)
	var kind: String = str(def["kind"])
	if kind == "crop":
		var yield_item: String = str(def["yield_item"])
		var yield_qty: int = int(def["yield_qty"])
		SaveManager.add_item(yield_item, yield_qty)
		st["stage"] = 0
		st["hours_grown"] = 0
		AudioManager.play_sfx("berries", -8.0)
		_rebuild_all_placed_visuals()
		hud.call("show_toast", "+%d %s harvested!" % [yield_qty, RecipeCatalog.get_item_name(yield_item)])
		return true
	if kind == "fish_trap":
		SaveManager.add_item("raw_fish", 2)
		st["filled"] = false
		st["hours_grown"] = 0
		AudioManager.play_sfx("fish_catch", -8.0)
		_rebuild_all_placed_visuals()
		hud.call("show_toast", "+2 Silver Fish from trap!")
		return true
	if sid == "chest":
		AudioManager.play_sfx("chest_open", -9.0)
		hud.call("open_inventory", false)
		return true
	if sid == "bed":
		_try_rest()
		return true
	if STATION_TO_PILLAR.has(sid):
		hud.call("open_crafting", str(STATION_TO_PILLAR[sid]))
		return true
	return false


func _try_fish_cast() -> bool:
	var t: Vector2i = _world_to_tile(survivor.global_position)
	var sy: int = ChunkManager.get_curved_shore_row(t.x, TimeManager.current_tide, SaveManager.world_seed)
	var near_water: bool = (t.y >= sy - 1 and t.y <= sy + 1) or ChunkManager.is_bridge_tile(t.x, t.y, SaveManager.world_seed)
	if not near_water:
		return false
	survivor.call("play_fishing_cast", 1.0)
	SaveManager.add_item("raw_fish", 1)
	AudioManager.play_sfx("fish_catch", -8.0)
	hud.call("show_toast", "Caught +1 Silver Fish!")
	return true


func _try_repair_nearest_wall() -> bool:
	var p_tile: Vector2i = _world_to_tile(survivor.global_position)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var t: Vector2i = p_tile + Vector2i(dx, dy)
			var st: Dictionary = SaveManager.get_structure(t)
			if st.is_empty() or not EnclosureChecker.is_enclosing_structure(st):
				continue
			if float(st.get("hp", 60.0)) < float(st.get("max_hp", 60.0)):
				var res: Dictionary = BuildManager.repair_structure(t, 45.0)
				if bool(res.get("ok", false)):
					if _defense_manager != null:
						_defense_manager.spawn_repair_sparkles(Vector2(float(t.x * TILE_PX + 8), float(t.y * TILE_PX + 6)))
					AudioManager.play_sfx("repair", -8.0)
					hud.call("show_toast", "Repaired wall (+%d HP)" % int(round(float(res["repaired"]))))
					return true
	return false


func _try_harvest_nearest() -> bool:
	var best: HarvestNode = null
	var best_dist: float = 42.0
	for hn in _harvest_nodes:
		if not is_instance_valid(hn) or hn.already_harvested or not hn.visible:
			continue
		var d: float = survivor.global_position.distance_to(hn.global_position)
		if d < best_dist:
			best_dist = d
			best = hn
	if best != null:
		survivor.call("play_gather_anim", best.is_stone_like)
		var finished: bool = best.interact()
		if not finished:
			hud.call("show_toast", "Hit %s (%d left)" % [best.display_name, best.hits_left])
		return true
	return false


func _try_rest() -> void:
	var near_bed: bool = false
	for k_var in SaveManager.placed_structures.keys():
		var st: Dictionary = SaveManager.placed_structures[k_var] as Dictionary
		if str(st.get("id", "")) == "bed":
			var bt: Vector2i = SaveManager.parse_tile_key(str(k_var))
			var wp := Vector2(float(bt.x * TILE_PX + 8), float(bt.y * TILE_PX + 10))
			if survivor.global_position.distance_to(wp) <= 56.0:
				near_bed = true
				break
	var near_hearth: bool = survivor.global_position.distance_to(HEARTH_POS) <= 78.0
	if not near_bed and not near_hearth:
		hud.call("show_toast", "Move near Homestead, Bed, or Hearth to rest.")
		return
	if not bool(_enclosure_result.get("enclosed", false)):
		hud.call("show_toast", "Enclose camp with walls & a Smart Gate for Safe Rest!")
		return
	var hrs: int = TimeManager.rest_fast_forward(6.0)
	if _swarm_manager != null:
		_swarm_manager.despawn_nocturnal()
	SaveManager.player_hp = 100.0
	SaveManager.player_stamina = 100.0
	SaveManager.well_rested_hours = 8
	AudioManager.play_dawn_chime()
	hud.call("show_toast", "Well-Rested %dh until 06:00 Dawn!" % hrs)


func _try_warm_by_hearth() -> bool:
	if survivor.global_position.distance_to(HEARTH_POS) > 56.0:
		return false
	SaveManager.player_hp = minf(100.0, SaveManager.player_hp + 8.0)
	SaveManager.player_stamina = minf(100.0, SaveManager.player_stamina + 18.0)
	AudioManager.play_sfx("hearth_ignite", -12.0)
	hud.call("show_toast", "Warmed by the Hearth! (+HP / Stamina)")
	return true


func _on_node_harvested(item_id: String, qty: int, display_name: String) -> void:
	AudioManager.play_sfx("ui_loot", -10.0)
	hud.call("show_toast", "+%d %s (%s)" % [qty, RecipeCatalog.get_item_name(item_id), display_name])


func _on_survivor_action(action_name: String) -> void:
	match action_name:
		"interact":
			if not _try_interact_homestead_or_lighthouse() and not _try_interact_trader() and not _try_interact_waystone() and not _try_repair_nearest_wall() and not _try_interact_structure() and not _try_harvest_nearest() and not _try_fish_cast() and not _try_warm_by_hearth():
				pass
		"attack":
			var hero_id: String = GameConfig.get_active_hero_id()
			var prof: Dictionary = CombatProfiles.get_hero_profile(hero_id)
			var fired_ranged: bool = false
			if bool(prof["ranged"]):
				var st_space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state if is_inside_tree() and get_world_2d() != null else null
				var aim_n: Vector2 = (survivor.call("get_aim_dir") as Vector2).normalized()
				if aim_n.length_squared() < 0.01:
					aim_n = Vector2.RIGHT
				var nearest_eid: int = _swarm_manager.spatial_hash.find_nearest(survivor.global_position, CombatProfiles.RANGED_MAX_RANGE + 20.0) if _swarm_manager != null else -1
				var los_ok: bool = true
				if nearest_eid >= 0:
					var epos_l: Vector2 = _swarm_manager.spatial_hash.get_position_of(nearest_eid)
					los_ok = CombatProfiles.has_line_of_sight(st_space, survivor.global_position + Vector2(0, -10), epos_l + Vector2(0, -10), 1)
				if los_ok:
					fired_ranged = bool(survivor.call("trigger_hero_skill"))
			if not fired_ranged:
				# Single authoritative melee hit detector via HitboxSystem (strictly 1 hit/target/swing!)
				var near_foe: bool = (_swarm_manager != null and _swarm_manager.spatial_hash.find_nearest(survivor.global_position, CombatProfiles.MELEE_STRIKE_RADIUS + 14.0) >= 0)
				if _combat_manager != null:
					_combat_manager.trigger_weapon_drawn(5.0)
				if _hitbox_system != null:
					var aim_m: Vector2 = (survivor.call("get_aim_dir") as Vector2)
					_hitbox_system.begin_swing("player", survivor.global_position, aim_m, CombatProfiles.MELEE_STRIKE_RADIUS, float(prof["damage"]), 0.18)
				elif _combat_manager != null and _swarm_manager != null:
					near_foe = _combat_manager.trigger_manual_strike(survivor.global_position, _swarm_manager)
				if not near_foe:
					_try_harvest_nearest()
		"rest":
			_try_rest()
		"build":
			hud.call("toggle_build_mode")
		"inventory":
			hud.call("open_inventory", false)
		"map":
			var comp_pos: Array[Vector2] = []
			for c in _companions:
				if is_instance_valid(c):
					comp_pos.append(c.global_position)
			hud.call("open_world_map", _world_to_tile(survivor.global_position), comp_pos)


func _build_layered_waterfall(pos: Vector2) -> StaticBody2D:
	# True 4-Layer Moving Waterfall Assembly (v1.4.0 assets from diag_cliffs_wf/ + building_fx_overlays/):
	#   1. wf_layer1_chute_backing + waterfall_grotto_arch framing
	#   2. Slow UV-scrolling wf_layer2_teal_core
	#   3. Fast UV-scrolling wf_layer3_foam_overlay
	#   4. Looping 4-frame wf_splash_0..3 plunge-pool overlay + CPUParticles2D mist + solid 52x48 collider
	var wf_root := StaticBody2D.new()
	wf_root.name = "CliffWaterfall"
	wf_root.position = pos
	wf_root.z_index = -1

	var wf_col := CollisionShape2D.new()
	var wf_box := RectangleShape2D.new()
	wf_box.size = Vector2(52.0, 48.0)
	wf_col.shape = wf_box
	wf_col.position = Vector2(0, -4)
	wf_root.add_child(wf_col)

	var wf_sh: Shader = load("res://shaders/waterfall_scroll.gdshader") as Shader

	# Layer 1: Dark recessed chute backing + painterly grotto stone arch
	var back_sp := Sprite2D.new()
	back_sp.name = "WetBacking"
	back_sp.texture = load("res://assets/art_sliced/v140/diag_cliffs_wf/wf_layer1_chute_backing.png") as Texture2D
	back_sp.position = Vector2(0, -4)
	back_sp.scale = Vector2(0.84, 0.72)
	wf_root.add_child(back_sp)

	var arch_sp := Sprite2D.new()
	arch_sp.name = "GrottoArch"
	arch_sp.texture = load("res://assets/art_sliced/v140/cliffs_trees/waterfall_grotto_arch.png") as Texture2D
	arch_sp.position = Vector2(0, -14)
	arch_sp.scale = Vector2(0.92, 0.80)
	wf_root.add_child(arch_sp)

	# Layer 2: Slow deep teal UV-scrolling core
	var core_mat := ShaderMaterial.new()
	core_mat.shader = wf_sh
	core_mat.set_shader_parameter("scroll_speed_y", -0.52)
	core_mat.set_shader_parameter("wobble_amp", 0.012)
	core_mat.set_shader_parameter("edge_soft", 0.14)
	core_mat.set_shader_parameter("top_fade", 0.06)
	core_mat.set_shader_parameter("bottom_fade", 0.08)
	core_mat.set_shader_parameter("alpha_mul", 0.96)
	var core_sp := Sprite2D.new()
	core_sp.name = "WaterCore"
	core_sp.texture = load("res://assets/art_sliced/v140/diag_cliffs_wf/wf_layer2_teal_core.png") as Texture2D
	core_sp.material = core_mat
	core_sp.position = Vector2(0, -3)
	core_sp.scale = Vector2(0.88, 0.62)
	wf_root.add_child(core_sp)

	# Layer 3: Faster UV-scrolling pixel whitewater foam overlay
	var foam_mat := ShaderMaterial.new()
	foam_mat.shader = wf_sh
	foam_mat.set_shader_parameter("scroll_speed_y", -1.18)
	foam_mat.set_shader_parameter("wobble_amp", 0.020)
	foam_mat.set_shader_parameter("edge_soft", 0.18)
	foam_mat.set_shader_parameter("top_fade", 0.08)
	foam_mat.set_shader_parameter("bottom_fade", 0.05)
	foam_mat.set_shader_parameter("alpha_mul", 0.88)
	var foam_sp := Sprite2D.new()
	foam_sp.name = "FoamLayer"
	foam_sp.texture = load("res://assets/art_sliced/v140/diag_cliffs_wf/wf_layer3_foam_overlay.png") as Texture2D
	foam_sp.material = foam_mat
	foam_sp.position = Vector2(0, -3)
	foam_sp.scale = Vector2(0.76, 0.62)
	wf_root.add_child(foam_sp)

	# Layer 4: Looping 4-frame plunge-pool splash + base ring + bubbling CPUParticles2D mist
	var ring_sp := Sprite2D.new()
	ring_sp.name = "BasinFoam"
	ring_sp.texture = load("res://assets/art_sliced/v140/diag_cliffs_wf/wf_layer4_plunge_ring.png") as Texture2D
	ring_sp.position = Vector2(0, 18)
	ring_sp.scale = Vector2(0.76, 0.56)
	wf_root.add_child(ring_sp)

	var splash_fr := SpriteFrames.new()
	splash_fr.add_animation(&"splash")
	splash_fr.set_animation_loop(&"splash", true)
	splash_fr.set_animation_speed(&"splash", 7.5)
	for i in range(4):
		var st: Texture2D = load("res://assets/art_sliced/v140/building_fx_overlays/wf_splash_%d.png" % i) as Texture2D
		if st != null:
			splash_fr.add_frame(&"splash", st)
	var splash_anim := AnimatedSprite2D.new()
	splash_anim.name = "SplashAnim"
	splash_anim.sprite_frames = splash_fr
	splash_anim.position = Vector2(0, 15)
	splash_anim.scale = Vector2(0.86, 0.72)
	splash_anim.play(&"splash")
	wf_root.add_child(splash_anim)

	var wf_spray := CPUParticles2D.new()
	wf_spray.texture = load("res://assets/art_sliced/vfx/add_01/r1_c1.png") as Texture2D
	wf_spray.position = Vector2(0, 15)
	wf_spray.amount = 18
	wf_spray.lifetime = 0.90
	wf_spray.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	wf_spray.emission_rect_extents = Vector2(18, 2)
	wf_spray.direction = Vector2(0, -1)
	wf_spray.spread = 42.0
	wf_spray.gravity = Vector2(0, 28)
	wf_spray.initial_velocity_min = 12.0
	wf_spray.initial_velocity_max = 26.0
	wf_spray.scale_amount_min = 0.28
	wf_spray.scale_amount_max = 0.58
	wf_spray.color = Color(0.90, 0.98, 1.0, 0.68)
	wf_root.add_child(wf_spray)

	return wf_root


func _spawn_islet_landmarks() -> void:
	var sh_md: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_md.png") as Texture2D
	for lm in ChunkManager.get_islet_landmarks(SaveManager.world_seed):
		var lt: Vector2i = lm["tile"] as Vector2i
		var wp := Vector2(float(lt.x * TILE_PX + 8), float(lt.y * TILE_PX + 10))
		if str(lm["kind"]) == "prop":
			var pnode: Node2D = _make_prop_node(load(str(lm["tex"])) as Texture2D, sh_md, wp, lm["offset"] as Vector2, float(lm["scale"]), bool(lm["solid"]), 6.0)
			pnode.name = str(lm["id"])
			entities.add_child(pnode)
		else:
			var hn := HarvestNode.new()
			var rdef: Dictionary = {
				"tex": str(lm["tex"]),
				"item": str(lm["item"]),
				"qty": int(lm["qty"]),
				"hp": 2,
				"solid": false,
				"label": str(lm["label"]),
			}
			hn.setup_resource("islets", str(lm["id"]), "salvage", rdef)
			hn.position = wp
			hn.harvested.connect(_on_node_harvested)
			entities.add_child(hn)
			_harvest_nodes.append(hn)


func _setup_combat_systems() -> void:
	_hitbox_system = HitboxSystem.new()
	_hitbox_system.name = "HitboxSystem"
	add_child(_hitbox_system)
	_hitbox_system.register_player_hurtbox(survivor)
	_hitbox_system.hitbox_connected.connect(_on_hitbox_connected)

	_hit_feel = HitFeel.new()
	_hit_feel.name = "HitFeel"
	add_child(_hit_feel)

	_swarm_manager = SwarmManager.new()
	_swarm_manager.name = "SwarmManager"
	_swarm_manager.camp_safe_center = HEARTH_POS
	_swarm_manager.camp_safe_radius = 132.0
	entities.add_child(_swarm_manager)

	_combat_manager = CombatManager.new()
	_combat_manager.name = "CombatManager"
	_combat_manager.camp_safe_center = HEARTH_POS
	_combat_manager.camp_safe_radius = 132.0
	add_child(_combat_manager)

	_defense_manager = DefenseManager.new()
	_defense_manager.name = "DefenseManager"
	add_child(_defense_manager)

	_crimson_boss = CrimsonBoss.new()
	_crimson_boss.name = "CrimsonBoss"
	entities.add_child(_crimson_boss)
	_combat_manager.bind_boss(_crimson_boss)

	_treant_boss = ElderTreantBoss.new()
	_treant_boss.name = "ElderTreantBoss"
	entities.add_child(_treant_boss)

	_abyssal_boss = AbyssalMonarchBoss.new()
	_abyssal_boss.name = "AbyssalMonarchBoss"
	entities.add_child(_abyssal_boss)
	_combat_manager.bind_extra_boss(_treant_boss)
	_combat_manager.bind_extra_boss(_abyssal_boss)

	_swarm_manager.enemy_defeated.connect(_on_enemy_defeated)
	_swarm_manager.enemy_hit_player.connect(_on_enemy_hit_player)
	_swarm_manager.wall_damaged.connect(_on_wall_damaged)
	_swarm_manager.enemy_fired_projectile.connect(_combat_manager.spawn_enemy_projectile)

	_combat_manager.xp_changed.connect(func(xv: int, xn: int, lv: int) -> void:
		hud.call("set_xp_state", xv, xn, lv)
	)
	_combat_manager.level_up_ready.connect(func(choices: Array[Dictionary]) -> void:
		hud.call("open_relic_upgrade", choices, _combat_manager.level)
		get_tree().paused = true
	)
	_combat_manager.boss_damaged.connect(func(dmg: float) -> void:
		if _crimson_boss.is_alive(): _crimson_boss.take_damage(dmg)
		elif _treant_boss.is_alive(): _treant_boss.take_damage(dmg)
		elif _abyssal_boss.is_alive(): _abyssal_boss.take_damage(dmg)
	)
	_combat_manager.synergy_triggered.connect(func(sname: String, _pos: Vector2) -> void:
		hud.call("show_synergy_ribbon", sname.replace("_", " ").to_upper())
	)
	_combat_manager.loot_picked_up.connect(func(lbl: String) -> void:
		hud.call("show_toast", lbl)
	)
	_combat_manager.player_damaged.connect(func(hp_left: float, absorbed: bool) -> void:
		if absorbed:
			hud.call("show_toast", "Rune Ward absorbed 35%!")
		if hp_left <= 0.0:
			SaveManager.player_hp = 100.0
			survivor.global_position = HEARTH_POS + Vector2(0, 26)
			_crimson_boss.dismiss()
			_treant_boss.dismiss()
			_abyssal_boss.dismiss()
			hud.call("set_boss_state", false, 0.0, 1.0)
			hud.call("show_banner", false, "FALLEN — CAMP RESPAWN")
			AudioManager.play_bgm("day")
	)

	# Unified single active boss HUD sync (with tiny secondary pill if two ever overlap!)
	_crimson_boss.hp_changed.connect(func(_hp_v: float, _max_v: float, _bname: String) -> void: _sync_boss_bars())
	_crimson_boss.fired_coral_spike.connect(func(sp: Vector2, dir: Vector2, dmg: float) -> void:
		_combat_manager.spawn_enemy_projectile(sp, dir, dmg, "res://assets/art_sliced/vfx/m3_10/r2_c3.png")
	)
	_crimson_boss.slam_shockwave.connect(func(pos: Vector2, rad: float, dmg: float) -> void:
		_spawn_boss_telegraph(0, 0, pos, 1.1)
		_spawn_boss_telegraph(0, 1, pos + Vector2(28, -4), 1.3)
		_combat_manager.trigger_spell_vfx(1, pos + Vector2(0, -10), 1.35)
		if survivor.global_position.distance_to(pos) <= rad:
			_combat_manager.apply_damage_to_player(dmg)
	)
	_crimson_boss.defeated.connect(func(bpos: Vector2) -> void: _handle_boss_victory(bpos, "REEF LEVIATHAN SLAIN"))

	# 2. Elder Redwood Treant (Day 10, strictly in Deep Redwood clearing!)
	_treant_boss.hp_changed.connect(func(_hp_v: float, _max_v: float, _bname: String) -> void: _sync_boss_bars())
	_treant_boss.fired_spore_orb.connect(func(sp: Vector2, dir: Vector2, dmg: float) -> void:
		_combat_manager.spawn_enemy_projectile(sp, dir, dmg, "res://assets/art_sliced/vfx/m3_16/r1_c1.png")
	)
	_treant_boss.root_slam.connect(func(pos: Vector2, rad: float, dmg: float) -> void:
		_spawn_boss_telegraph(1, 0, pos, 1.2)
		_spawn_boss_telegraph(1, 2, pos + Vector2(-24, 6), 1.2)
		if survivor.global_position.distance_to(pos) <= rad:
			_combat_manager.apply_damage_to_player(dmg)
	)
	_treant_boss.defeated.connect(func(bpos: Vector2) -> void: _handle_boss_victory(bpos, "ELDER TREANT SLAIN"))

	# 3. Abyssal Crystal Shell Monarch (strictly inside Sea Cave arena!)
	_abyssal_boss.hp_changed.connect(func(_hp_v: float, _max_v: float, _bname: String) -> void: _sync_boss_bars())
	_abyssal_boss.fired_crystal_lance.connect(func(sp: Vector2, dir: Vector2, dmg: float) -> void:
		_combat_manager.spawn_enemy_projectile(sp, dir, dmg, "res://assets/art_sliced/vfx/m3_16/r1_c2.png")
	)
	_abyssal_boss.crystal_shatter.connect(func(pos: Vector2, rad: float, dmg: float) -> void:
		_spawn_boss_telegraph(2, 0, pos, 1.1)
		_spawn_boss_telegraph(2, 1, pos + Vector2(22, -6), 1.3)
		if survivor.global_position.distance_to(pos) <= rad:
			_combat_manager.apply_damage_to_player(dmg)
	)
	_abyssal_boss.defeated.connect(func(bpos: Vector2) -> void: _handle_boss_victory(bpos, "ABYSSAL MONARCH SLAIN"))


func _sync_boss_bars() -> void:
	var alive: Array[Dictionary] = []
	if _crimson_boss != null and _crimson_boss.is_alive():
		alive.append({"name": "REEF LEVIATHAN", "hp": _crimson_boss.hp, "max": _crimson_boss.max_hp})
	if _treant_boss != null and _treant_boss.is_alive():
		alive.append({"name": "ELDER TREANT", "hp": _treant_boss.hp, "max": _treant_boss.max_hp})
	if _abyssal_boss != null and _abyssal_boss.is_alive():
		alive.append({"name": "ABYSSAL MONARCH", "hp": _abyssal_boss.hp, "max": _abyssal_boss.max_hp})
	if alive.is_empty():
		hud.call("set_boss_state", false, 0.0, 1.0)
		return
	var primary: Dictionary = alive[0]
	var secondary_text: String = ""
	if alive.size() >= 2:
		secondary_text = "+%s %d%%" % [str(alive[1]["name"]).split(" ")[0], int(round(100.0 * float(alive[1]["hp"]) / maxf(1.0, float(alive[1]["max"]))))]
	hud.call("set_boss_state", true, float(primary["hp"]), float(primary["max"]), str(primary["name"]), secondary_text)


func _handle_boss_victory(bpos: Vector2, banner_text: String) -> void:
	hud.call("set_boss_state", false, 0.0, 1.0)
	hud.call("show_banner", true, banner_text)
	_combat_manager.spawn_drop("xp_crystal", bpos, 55)
	_combat_manager.spawn_drop("blueprint", bpos + Vector2(12, 0), 1)
	_combat_manager.spawn_drop("coin_pouch", bpos + Vector2(-12, 0), 65)
	SaveManager.add_coins(65)
	AudioManager.play_dawn_chime()
	AudioManager.play_bgm("day")


func _on_enemy_defeated(_eid: int, _etype: String, pos: Vector2, is_elite: bool) -> void:
	SaveManager.monsters_slain += 1
	_combat_manager.spawn_drop("xp_crystal", pos, 22 if is_elite else 12)
	if randf() < (0.65 if is_elite else 0.30):
		var cval: int = 12 if is_elite else 5
		_combat_manager.spawn_drop("coin_pouch", pos, cval)
		SaveManager.add_coins(cval)
	if is_elite:
		_combat_manager.spawn_drop("beast_trophy", pos, 1)


func _on_hitbox_connected(_swing_id: int, team: String, target_id: int, damage: float, hit_pos: Vector2) -> void:
	if team == "player" and _swarm_manager != null:
		var kdir: Vector2 = hit_pos - survivor.global_position
		_swarm_manager.apply_damage(target_id, damage, kdir, false, false, false)
		if _combat_manager != null:
			_combat_manager.trigger_strike_procs(hit_pos, _swarm_manager, damage >= 30.0)
		if _hit_feel != null:
			_hit_feel.trigger_hitstop(CombatProfiles.HITSTOP_DURATION)
			_hit_feel.add_trauma(0.24)
			_hit_feel.spawn_damage_number(hit_pos, damage, Color.WHITE, damage >= 30.0)
	elif team == "enemy" and not bool(survivor.call("is_invulnerable")):
		_on_enemy_hit_player(damage, hit_pos)


func _on_enemy_hit_player(damage: float, pos: Vector2) -> void:
	if bool(survivor.call("is_invulnerable")):
		return
	var dealt: float = _combat_manager.apply_damage_to_player(damage)
	if _hit_feel != null:
		_hit_feel.trigger_hitstop(0.032)
		_hit_feel.add_trauma(0.32)
		_hit_feel.spawn_damage_number(survivor.global_position, dealt, Color("#FF7A6B"), false)
		_hit_feel.apply_node_flash_and_squash(survivor.get_node_or_null("Sprite") as CanvasItem)
	var _unused_p: Vector2 = pos


func _on_wall_damaged(tile: Vector2i, damage: float) -> void:
	var res: Dictionary = BuildManager.damage_structure(tile, damage)
	if bool(res.get("destroyed", false)):
		hud.call("show_toast", "A base wall was breached!")


func _on_phase_changed(new_phase: int) -> void:
	if new_phase == TimeManager.Phase.DAWN and _swarm_manager != null:
		var cleared: int = _swarm_manager.despawn_nocturnal()
		if cleared > 0:
			hud.call("show_toast", "Dawn breaks — nocturnal beasts retreat.")
	elif new_phase == TimeManager.Phase.NIGHT and _wave_spawned_for_day != TimeManager.day:
		_wave_spawned_for_day = TimeManager.day
		_swarm_manager.spawn_night_wave(survivor.global_position, TimeManager.day, TimeManager.crimson_tide_active)
		hud.call("show_toast", "Nocturnal beasts emerge from the pines & surf!")
		if TimeManager.day == 9 and not bool(SaveManager.bosses_defeated.get("elder_treant", false)) and not _crimson_boss.is_alive():
			spawn_elder_treant(TREANT_BOSS_ARENA_POS)


func _on_crimson_tide_started(day_num: int) -> void:
	if _boss_spawned_for_day == day_num:
		return
	_boss_spawned_for_day = day_num
	_spawn_crimson_boss()


func _on_debug_boss_requested() -> void:
	TimeManager.jump_to(5, 22.0, true)
	_spawn_crimson_boss()
	_swarm_manager.spawn_night_wave(survivor.global_position, 5, true)


func _spawn_crimson_boss() -> void:
	AudioManager.play_sfx("boss_roar", -7.0)
	AudioManager.play_bgm("boss")
	_crimson_boss.spawn_boss(CRIMSON_BOSS_ARENA_POS, CrimsonBoss.DEFAULT_MAX_HP)
	hud.call("show_toast", "CRIMSON TIDE: Reef Leviathan approaches the east shore!")


func spawn_elder_treant(pos: Vector2 = TREANT_BOSS_ARENA_POS) -> void:
	AudioManager.play_sfx("boss_roar", -7.0)
	AudioManager.play_bgm("boss")
	_treant_boss.spawn_boss(pos, ElderTreantBoss.DEFAULT_MAX_HP)
	_spawn_boss_telegraph(1, 0, pos, 1.8)
	hud.call("show_toast", "ELDER REDWOOD TREANT awakens in the northern woods!")


func spawn_abyssal_monarch(pos: Vector2 = ABYSSAL_BOSS_ARENA_POS) -> void:
	AudioManager.play_sfx("boss_roar", -7.0)
	AudioManager.play_bgm("boss")
	_abyssal_boss.spawn_boss(pos, AbyssalMonarchBoss.DEFAULT_MAX_HP)
	_spawn_boss_telegraph(2, 0, pos, 1.8)
	hud.call("show_toast", "ABYSSAL CRYSTAL MONARCH emerges in the Sea Cave!")


func _on_relic_selected(relic_id: String) -> void:
	_combat_manager.grant_relic(relic_id, survivor.global_position)
	hud.call("show_toast", "Equipped %s!" % str(RelicCatalog.find_relic(relic_id).get("name", relic_id)))


func get_debug_refs() -> Dictionary:
	return {
		"swarm": _swarm_manager,
		"combat": _combat_manager,
		"defense": _defense_manager,
		"hitbox": _hitbox_system,
		"hit_feel": _hit_feel,
		"waterfall": _waterfall_node,
		"boss": _crimson_boss,
		"treant_boss": _treant_boss,
		"abyssal_boss": _abyssal_boss,
		"companions": _companions,
		"autopilot": _autopilot,
		"camera": camera,
		"modular_l3_roofs": _modular_l3_roofs,
		"relic_altar_pos": RELIC_ALTAR_POS,
		"gatehouse_pos": GATEHOUSE_POS,
		"homestead_sprite": _homestead_sprite,
		"gated_camp_props": _gated_camp_props,
		"camp_waystone_node": _camp_waystone_node,
		"trader_merchant_pos": TRADER_MERCHANT_POS,
		"trader_stall_pos": TRADER_STALL_POS,
		"crimson_arena_pos": CRIMSON_BOSS_ARENA_POS,
		"treant_arena_pos": TREANT_BOSS_ARENA_POS,
		"abyssal_arena_pos": ABYSSAL_BOSS_ARENA_POS,
		"shaders": {
			"ground": _ground_var_mat,
			"caustics": _caustics_mat,
			"shadow": _shadow_skew_mat,
			"foliage": _foliage_sway_mat,
			"canopy": _canopy_fade_mat,
			"clouds": _cloud_shadow_mat,
			"glow_warm": _glow_warm_mat,
			"glow_cyan": _glow_cyan_mat,
		},
	}
