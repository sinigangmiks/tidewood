extends Node2D

## Tidewood v0.5.0 — True 2D All-Direction Open World + Milestone 4
## (Companions Ollie/Fenn/Chubby/Wisp, Traders M4-04/UI-09, Waystones M4-09,
## Smart Autopilot, Parchment World Map, Water Travel & Outfits M1-08/M0-18/M0-19).
## Keeps ALL v0.4.0 M2/M3 systems intact: base building, Smart Gates, enclosures,
## farming, fish traps, crafting, swarms, orbiting relics, defenses, Crimson Boss.

const TILE_PX: int = 16
const ATLAS_WATER_PATH: String = "res://assets/art_sliced/terrain/m0_01_tiles/m0_01_seamless_atlas.png"
const ATLAS_GROUND_PATH: String = "res://assets/art_sliced/terrain/m0_02_atlas.png"
const ATLAS_M407_PATH: String = "res://assets/art_sliced/terrain/m4_07_atlas.png"
const ATLAS_M502_PATH: String = "res://assets/art_sliced/terrain/m5_02_atlas.png"

const HEARTH_POS: Vector2 = Vector2(320.0, 152.0)
const HEARTH_TILE: Vector2i = Vector2i(20, 9)
const CAMP_WAYSTONE_TILE: Vector2i = Vector2i(16, 10)
const NORTH_WAYSTONE_TILE: Vector2i = Vector2i(22, -7)
const TRADER_MERCHANT_POS: Vector2 = Vector2(408.0, 198.0)
const TRADER_HERBALIST_POS: Vector2 = Vector2(436.0, 200.0)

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
var _crimson_boss: CrimsonBoss = null
var _boss_spawned_for_day: int = -1
var _wave_spawned_for_day: int = -1

var _loaded_chunk_containers: Dictionary = {}  # Vector2i(cx,cy) -> Array[Node]
var _chunk_water_cells: Dictionary = {}        # Vector2i(cx,cy) -> { deep, shallow, surf }
var _harvest_nodes: Array[HarvestNode] = []
var _structure_nodes: Dictionary = {}          # "tx,ty" -> Node2D
var _gate_entries: Dictionary = {}             # "tx,ty" -> { spr, col, tier, open, pos }
var _waystone_sprites: Dictionary = {}         # "tx,ty" -> Sprite2D
var _companions: Array[CompanionAgent] = []
var _prompt_badge: Sprite2D = null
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
	_setup_tilesets()
	_populate_camp_props()
	_setup_sunbeams()
	_setup_build_ghost()
	_setup_combat_systems()
	_setup_world_prompt()
	_setup_traders_and_waystones()
	_setup_companions()

	# True 2D All-Direction open camera — ZERO clamps blocking north/south/east/west!
	camera.limit_left = -1000000
	camera.limit_top = -1000000
	camera.limit_right = 1000000
	camera.limit_bottom = 1000000

	survivor.global_position = Vector2(320.0, 182.0)
	hearth.global_position = HEARTH_POS

	survivor.action_triggered.connect(_on_survivor_action)
	survivor.manual_input_detected.connect(_on_manual_input_override)
	TimeManager.tide_changed.connect(_on_tide_changed)
	TimeManager.hour_passed.connect(_on_hour_passed)
	TimeManager.phase_changed.connect(_on_phase_changed)
	TimeManager.crimson_tide_started.connect(_on_crimson_tide_started)
	SaveManager.structures_changed.connect(_on_structures_changed)
	SaveManager.map_updated.connect(_refresh_waystone_visuals)

	hud.connect("build_mode_toggled", _on_build_mode_toggled)
	hud.connect("build_selection_changed", _on_build_selection_changed)
	hud.connect("debug_boss_requested", _on_debug_boss_requested)
	hud.connect("relic_selected", _on_relic_selected)
	hud.connect("autopilot_toggled", _on_autopilot_toggled)
	hud.connect("waystone_travel_requested", _on_waystone_travel_requested)

	hud.call("bind_world", survivor, hearth)
	hud.call("set_xp_state", _combat_manager.xp, _combat_manager.xp_to_next, _combat_manager.level)
	_update_streamed_chunks(true)
	_rebuild_all_placed_visuals()
	_recompute_enclosure_and_comfort()
	_apply_lighting()
	AudioManager.start_ambience()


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
	if is_instance_valid(_chunk_manager):
		_chunk_manager.free()


func _process(delta: float) -> void:
	_update_streamed_chunks(false)
	_update_smart_gates()
	_update_comfort_hud()
	_apply_lighting()
	_animate_water(delta)
	_animate_sunbeams(delta)
	_update_water_travel_mode()
	_update_world_prompt()
	_tick_temp_vfx(delta)
	_check_landmark_discovery()
	atmosphere.position = survivor.global_position - Vector2(320.0, 135.0)

	var is_night_or_crimson: bool = (TimeManager.current_phase == TimeManager.Phase.NIGHT or TimeManager.crimson_tide_active)
	if _swarm_manager != null and _combat_manager != null and _defense_manager != null and _crimson_boss != null:
		survivor.set("speed_multiplier", _combat_manager.get_move_speed_multiplier())
		_swarm_manager.step_swarm(delta, survivor.global_position, is_night_or_crimson, true)
		_combat_manager.step_combat(delta, survivor.global_position, _swarm_manager)
		_defense_manager.step_defenses(delta, _swarm_manager, _crimson_boss.global_position, _crimson_boss.is_alive(), _combat_manager, _combat_manager.get_turret_rate_multiplier())
		_crimson_boss.step_boss(delta, survivor.global_position)

	for comp in _companions:
		if is_instance_valid(comp):
			comp.step_companion(delta, survivor.global_position, _swarm_manager, is_night_or_crimson)

	_portrait_sync_timer += delta
	if _portrait_sync_timer >= 0.4:
		_portrait_sync_timer = 0.0
		var st_map: Dictionary = {}
		for comp in _companions:
			if is_instance_valid(comp):
				st_map[comp.companion_id] = comp.get_state_label()
		hud.call("update_companion_portraits", st_map)

	_step_autopilot(delta)

	var surf_y: float = float(ChunkManager.get_curved_shore_row(_world_to_tile(survivor.global_position).x, TimeManager.current_tide, SaveManager.world_seed) * TILE_PX)
	var beach_dist: float = maxf(0.0, surf_y - survivor.global_position.y)
	var hearth_dist: float = survivor.global_position.distance_to(HEARTH_POS)
	AudioManager.update_proximity(beach_dist, hearth_dist)


func _step_autopilot(delta: float) -> void:
	_autopilot_action_cd = maxf(0.0, _autopilot_action_cd - delta)
	if not (_autopilot.auto_fight or _autopilot.auto_work or _autopilot.auto_home):
		survivor.call("set_autopilot_vector", Vector2.ZERO)
		return
	if bool(hud.call("is_modal_open")):
		survivor.call("set_autopilot_vector", Vector2.ZERO)
		return

	var ppos: Vector2 = survivor.global_position
	var has_enemy: bool = false
	var epos: Vector2 = Vector2.ZERO
	if _swarm_manager != null:
		var eid: int = _swarm_manager.spatial_hash.find_nearest(ppos, 180.0)
		if eid >= 0:
			has_enemy = true
			epos = _swarm_manager.spatial_hash.get_position_of(eid)
	if not has_enemy and _crimson_boss != null and _crimson_boss.is_alive():
		has_enemy = true
		epos = _crimson_boss.global_position

	var has_work: bool = false
	var wpos: Vector2 = Vector2.ZERO
	var best_wd: float = 160.0
	for hn in _harvest_nodes:
		if is_instance_valid(hn) and not hn.already_harvested and hn.visible:
			var d: float = ppos.distance_to(hn.global_position)
			if d < best_wd:
				best_wd = d
				has_work = true
				wpos = hn.global_position

	var dusk_or_low: bool = (TimeManager.current_phase == TimeManager.Phase.DUSK or TimeManager.current_phase == TimeManager.Phase.NIGHT or SaveManager.player_hp < 40.0)
	var steer: Dictionary = _autopilot.compute_steering(ppos, HEARTH_POS, epos, has_enemy, wpos, has_work, dusk_or_low)
	survivor.call("set_autopilot_vector", steer["dir"] as Vector2)
	var act: String = str(steer["action"])
	if not act.is_empty() and _autopilot_action_cd <= 0.0:
		_autopilot_action_cd = 0.65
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
	var t: Vector2i = _world_to_tile(survivor.global_position)
	if ChunkManager.is_bridge_tile(t.x, t.y, SaveManager.world_seed) or ChunkManager.is_ford_tile(t.x, t.y, SaveManager.world_seed):
		survivor.call("set_water_mode", "none")
		return
	var in_river: bool = ChunkManager.is_river_tile(t.x, t.y, SaveManager.world_seed)
	var b: int = ChunkManager.get_biome(SaveManager.world_seed, t.x, t.y, TimeManager.current_tide)
	var in_ocean: bool = ChunkManager.is_water_biome(b)
	if in_river or in_ocean:
		if SaveManager.get_item_count("rowboat") > 0:
			survivor.call("set_water_mode", "rowboat")
		elif SaveManager.get_item_count("log_raft") > 0:
			survivor.call("set_water_mode", "raft")
		else:
			survivor.call("set_water_mode", "swim")
	else:
		survivor.call("set_water_mode", "none")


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
	set_build_preview_tile(tile)

	if is_press:
		_build_dragging = true
		_last_drag_tile = Vector2i(-9999, -9999)
		_apply_build_at_tile(tile)
	elif is_release:
		_build_dragging = false
		_last_drag_tile = Vector2i(-9999, -9999)
	elif is_motion and _build_dragging:
		_apply_build_at_tile(tile)


func set_build_preview_tile(tile: Vector2i) -> void:
	_hover_tile = tile
	if _ghost_sprite == null:
		return
	var active: bool = bool(hud.call("is_build_mode_active"))
	_ghost_sprite.visible = active
	_ghost_piece_preview.visible = active and not _build_demolish
	if _ghost_border != null:
		_ghost_border.visible = active
	if not active:
		return

	var center := Vector2(float(tile.x * TILE_PX + 8), float(tile.y * TILE_PX + 8))
	_ghost_sprite.global_position = center
	_ghost_piece_preview.global_position = center
	if _ghost_border != null:
		_ghost_border.global_position = center

	if _build_demolish:
		var has_any: bool = SaveManager.has_structure(tile) or not SaveManager.get_floor(tile).is_empty()
		_ghost_sprite.texture = load(BuildManager.GHOST_BLOCKED if has_any else BuildManager.GHOST_VALID) as Texture2D
		_ghost_sprite.modulate = Color(1.0, 0.55, 0.5, 0.90)
		if _ghost_border != null:
			_ghost_border.default_color = Color("#FF5A52")
		return

	var surf_y: int = ChunkManager.get_curved_shore_row(tile.x, TimeManager.current_tide, SaveManager.world_seed)
	var check: Dictionary = BuildManager.check_placement(_build_item_id, tile, SaveManager.placed_structures, SaveManager.placed_floors, surf_y, HEARTH_TILE)
	var st_name: String = str(check["state"])
	_ghost_sprite.texture = load(str(check["ghost_tex"])) as Texture2D
	_ghost_sprite.modulate = Color(1.0, 1.0, 1.0, 0.92)
	if _ghost_border != null:
		_ghost_border.default_color = Color("#FFD859") if st_name == "upgrade" else (Color("#5CFF7A") if st_name == "valid" else Color("#FF5A52"))

	var def: Dictionary = BuildManager.find_def(_build_item_id)
	if not def.is_empty():
		_ghost_piece_preview.texture = load(str(def["icon"])) as Texture2D
		var kind: String = str(def["kind"])
		_ghost_piece_preview.scale = Vector2.ONE * (0.85 if (kind == "wall" or kind == "gate") else (0.95 if kind == "floor" else 0.65))
		_ghost_piece_preview.offset = Vector2.ZERO if (kind == "floor" or kind == "decor_flat") else Vector2(0, -6)
		_ghost_piece_preview.modulate = Color(1.0, 1.0, 1.0, 0.72 if st_name != "blocked" else 0.38)


func _apply_build_at_tile(tile: Vector2i) -> void:
	if tile == _last_drag_tile:
		return
	_last_drag_tile = tile

	if _build_demolish:
		var d_res: Dictionary = BuildManager.demolish(tile)
		if bool(d_res.get("ok", false)):
			AudioManager.play_harvest_wood()
			hud.call("show_toast", "Removed %s (refunded)" % str(d_res["removed"]).replace("_", " ").capitalize())
		return

	var surf_y: int = ChunkManager.get_curved_shore_row(tile.x, TimeManager.current_tide, SaveManager.world_seed)
	var p_tile: Vector2i = _world_to_tile(survivor.global_position)
	var res: Dictionary = BuildManager.place_or_upgrade(_build_item_id, tile, surf_y, HEARTH_TILE, p_tile, true)
	if bool(res.get("ok", false)):
		AudioManager.play_build_snap()
		if str(res.get("action", "")) == "upgrade":
			var tier_idx: int = clampi(int(res.get("tier", 2)) - 1, 0, 3)
			hud.call("show_toast", "Upgraded to %s!" % BuildManager.WALL_TIER_NAMES[tier_idx])
		set_build_preview_tile(tile)
	else:
		hud.call("show_toast", str(res.get("reason", "Cannot place here.")))


func _on_build_mode_toggled(active: bool) -> void:
	if _ghost_sprite != null:
		_ghost_sprite.visible = active
	if _ghost_piece_preview != null:
		_ghost_piece_preview.visible = active and not _build_demolish
	if _ghost_border != null:
		_ghost_border.visible = active
	if active:
		set_build_preview_tile(_world_to_tile(survivor.global_position) + Vector2i(1, 0))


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
		rect.size = Vector2(16.0, 12.0)
		col.shape = rect
		col.position = Vector2(0, -4)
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
	elif kind == "fish_trap":
		var filled: bool = bool(st.get("filled", false))
		spr.texture = load("res://assets/art_sliced/base/m2_02b/%s.png" % ("r0_c2" if filled else "r0_c1")) as Texture2D
		spr.scale = Vector2(0.68, 0.68)
		spr.offset = Vector2(0, -6)
	elif kind == "waystone":
		spr.texture = load("res://assets/art_sliced/vfx/m4_09/r0_c3.png") as Texture2D
		spr.scale = Vector2(0.92, 0.92)
		spr.offset = Vector2(0, -18)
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
	_update_comfort_hud()


func _update_comfort_hud() -> void:
	if _enclosure_dirty:
		_recompute_enclosure_and_comfort()
	var near_hearth: bool = survivor.global_position.distance_to(HEARTH_POS) <= 84.0
	var enclosed: bool = bool(_enclosure_result.get("enclosed", false))
	var score: int = EnclosureChecker.compute_comfort_score(enclosed, near_hearth, SaveManager.placed_floors.size(), SaveManager.placed_structures)
	hud.call("set_comfort_state", score, enclosed)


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
	var existing: Array = _loaded_chunk_containers.keys()
	for k_var in existing:
		var ck: Vector2i = k_var as Vector2i
		if not wanted.has(ck):
			_unload_chunk(ck)
	for ck in wanted:
		if not _loaded_chunk_containers.has(ck):
			_load_chunk(ck.x, ck.y)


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

	# Extra towering redwoods on Deep Redwood northern chunks for lush forest skyline!
	if cy <= -1:
		var r_rng := RandomNumberGenerator.new()
		r_rng.seed = ChunkManager.hash_chunk_seed(SaveManager.world_seed + 77, cx, cy)
		var rw0: Texture2D = load("res://assets/art_sliced/props/m0_04/r0_c0.png") as Texture2D
		var rw1: Texture2D = load("res://assets/art_sliced/props/m0_04/r0_c1.png") as Texture2D
		var sh_lg: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_lg.png") as Texture2D
		for _i in range(4):
			var tx: int = start_x + r_rng.randi_range(1, ChunkManager.CHUNK_TILES - 2)
			var ty: int = start_y + r_rng.randi_range(1, ChunkManager.CHUNK_TILES - 2)
			if ChunkManager.is_river_tile(tx, ty, SaveManager.world_seed) or ChunkManager.is_main_trail_tile(tx, ty):
				continue
			var b: int = ChunkManager.get_biome(SaveManager.world_seed, tx, ty)
			if b == ChunkManager.Biome.DEEP_REDWOOD or b == ChunkManager.Biome.COASTAL_MEADOW:
				var tr: Node2D = _make_prop_node(rw0 if r_rng.randi() % 2 == 0 else rw1, sh_lg, Vector2(float(tx * TILE_PX + 8), float(ty * TILE_PX + 12)), Vector2(0, -40), r_rng.randf_range(0.92, 1.08), true, 6.0)
				entities.add_child(tr)
				spawned.append(tr)


func _unload_chunk(ck: Vector2i) -> void:
	if _loaded_chunk_containers.has(ck):
		var nodes: Array = _loaded_chunk_containers[ck] as Array
		for n_var in nodes:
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
	_chunk_water_cells.erase(ck)


func _refresh_all_chunk_tides() -> void:
	var exposed: bool = ChunkManager.is_low_tide_loot_exposed(TimeManager.current_tide)
	for ck_var in _loaded_chunk_containers.keys():
		var ck: Vector2i = ck_var as Vector2i
		_paint_chunk_terrain_2d(ck, ck.x * ChunkManager.CHUNK_TILES, ck.y * ChunkManager.CHUNK_TILES)
	for hn in _harvest_nodes:
		if is_instance_valid(hn):
			hn.set_tide_exposed(exposed)


func _paint_chunk_terrain_2d(ck: Vector2i, start_x: int, start_y: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = ChunkManager.hash_chunk_seed(SaveManager.world_seed, ck.x, ck.y)
	var is_camp_chunk: bool = (ck.x == ChunkManager.CAMP_CHUNK_X and ck.y == ChunkManager.CAMP_CHUNK_Y)
	var tide: int = TimeManager.current_tide

	var deep_cells: Array[Vector2i] = []
	var shallow_cells: Array[Vector2i] = []
	var surf_cells: Array[Vector2i] = []

	for y in range(start_y, start_y + ChunkManager.CHUNK_TILES):
		for x in range(start_x, start_x + ChunkManager.CHUNK_TILES):
			var cell := Vector2i(x, y)
			water_layer.erase_cell(cell)
			cliff_layer.erase_cell(cell)
			clutter_layer.erase_cell(cell)

			var b: int = ChunkManager.get_biome(SaveManager.world_seed, x, y, tide)
			var shore_y: int = ChunkManager.get_curved_shore_row(x, tide, SaveManager.world_seed)

			if b == ChunkManager.Biome.OCEAN_DEEP:
				water_layer.set_cell(cell, 0, Vector2i(0, 0))
				deep_cells.append(cell)
				ground_layer.erase_cell(cell)
				continue
			elif b == ChunkManager.Biome.OCEAN_SHALLOW:
				water_layer.set_cell(cell, 0, Vector2i(0, 1 if y > shore_y else 2))
				if y > shore_y:
					shallow_cells.append(cell)
				else:
					surf_cells.append(cell)
				ground_layer.erase_cell(cell)
				continue

			# Base land biomes (m0_02 source 0, m4_07 source 1, m5_02 source 2)
			if b == ChunkManager.Biome.BEACH:
				if y == shore_y - 1:
					ground_layer.set_cell(cell, 0, Vector2i(rng.randi_range(0, 3), 5))
				else:
					ground_layer.set_cell(cell, 0, Vector2i(rng.randi_range(0, 3), 0))
			elif b == ChunkManager.Biome.DEEP_REDWOOD:
				var bn_s: int = ChunkManager.get_biome(SaveManager.world_seed, x, y + 1, tide)
				var bn_n: int = ChunkManager.get_biome(SaveManager.world_seed, x, y - 1, tide)
				var bn_w: int = ChunkManager.get_biome(SaveManager.world_seed, x - 1, y, tide)
				var bn_e: int = ChunkManager.get_biome(SaveManager.world_seed, x + 1, y, tide)
				# Feathered grass-to-pine edge transitions from M4-07 row 2!
				if bn_s == ChunkManager.Biome.COASTAL_MEADOW or bn_s == ChunkManager.Biome.WILDFLOWER_HIGHLAND:
					ground_layer.set_cell(cell, 1, Vector2i(0, 2))
				elif bn_n == ChunkManager.Biome.COASTAL_MEADOW or bn_n == ChunkManager.Biome.WILDFLOWER_HIGHLAND:
					ground_layer.set_cell(cell, 1, Vector2i(1, 2))
				elif bn_w == ChunkManager.Biome.COASTAL_MEADOW or bn_w == ChunkManager.Biome.WILDFLOWER_HIGHLAND:
					ground_layer.set_cell(cell, 1, Vector2i(3, 2))
				elif bn_e == ChunkManager.Biome.COASTAL_MEADOW or bn_e == ChunkManager.Biome.WILDFLOWER_HIGHLAND:
					ground_layer.set_cell(cell, 1, Vector2i(2, 2))
				else:
					var rroll: float = rng.randf()
					if rroll < 0.08:
						ground_layer.set_cell(cell, 2, Vector2i(2, 0)) # Glowing cyan mushrooms
					elif rroll < 0.16:
						ground_layer.set_cell(cell, 2, Vector2i(1, 0)) # Exposed redwood roots
					else:
						ground_layer.set_cell(cell, 2, Vector2i(0, 0)) # Pine needle floor
			elif b == ChunkManager.Biome.MISTY_MARSH:
				var mroll: float = rng.randf()
				if mroll < 0.25:
					ground_layer.set_cell(cell, 2, Vector2i(1, 2)) # Reed water
				elif mroll < 0.42:
					ground_layer.set_cell(cell, 2, Vector2i(3, 2)) # Stepping stones
				elif mroll < 0.65:
					ground_layer.set_cell(cell, 2, Vector2i(0, 2)) # Bog peat
				else:
					ground_layer.set_cell(cell, 1, Vector2i(2, 3)) # Grass-to-marsh transition
			elif b == ChunkManager.Biome.WILDFLOWER_HIGHLAND:
				ground_layer.set_cell(cell, 1, Vector2i(0, 3) if rng.randf() < 0.55 else Vector2i(0, 2))
			elif b == ChunkManager.Biome.SLATE_HIGHLAND:
				ground_layer.set_cell(cell, 1, Vector2i(1, 3))
			elif b == ChunkManager.Biome.RUIN_GROVE:
				ground_layer.set_cell(cell, 2, Vector2i(3, 0) if rng.randf() < 0.5 else Vector2i(0, 0))
			else:
				# Coastal Meadow
				if y == 12:
					ground_layer.set_cell(cell, 0, Vector2i(rng.randi_range(8, 9), 0))
				else:
					var roll: float = rng.randf()
					if roll < 0.12:
						ground_layer.set_cell(cell, 1, Vector2i(0, 3)) # Wildflowers scattered in meadow!
					elif roll < 0.24:
						ground_layer.set_cell(cell, 0, Vector2i(rng.randi_range(0, 3), 2))
					else:
						ground_layer.set_cell(cell, 0, Vector2i(rng.randi_range(9, 11), 1))

			# Freshwater river channel, stepping-stone fords & wooden plank bridge (north of camp!)
			if y < 2 and ChunkManager.is_river_tile(x, y, SaveManager.world_seed):
				if ChunkManager.is_ford_tile(x, y, SaveManager.world_seed):
					ground_layer.set_cell(cell, 1, Vector2i(3, 1))
				else:
					ground_layer.set_cell(cell, 1, Vector2i(0, 1))
					if ChunkManager.is_bridge_tile(x, y, SaveManager.world_seed):
						clutter_layer.set_cell(cell, 9, Vector2i.ZERO) # M5-02 vertical wooden bridge overlay!
			elif ChunkManager.is_main_trail_tile(x, y):
				if x == ChunkManager.TRAIL_CENTER_X or x == ChunkManager.TRAIL_CENTER_X + 1:
					ground_layer.set_cell(cell, 1, Vector2i(1, 0)) # Vertical dirt trail
				else:
					ground_layer.set_cell(cell, 1, Vector2i(0, 0)) # Horizontal dirt trail

			# Decorative coastal cliff rim (y=3..4) WITH clean 2-tile wooden stair pass aligned to trail!
			if y == 3:
				if x == 19 or x == 20:
					ground_layer.set_cell(cell, 2, Vector2i(3, 3)) # Wooden cliff stairs pass!
				elif abs(x - 19.5) > 2.5:
					cliff_layer.set_cell(cell, 0, Vector2i(4 + (abs(x) % 5), 3))
			elif y == 4:
				if x == 19 or x == 20:
					ground_layer.set_cell(cell, 1, Vector2i(1, 0)) # Open dirt pass
				elif abs(x - 19.5) > 2.5:
					cliff_layer.set_cell(cell, 0, Vector2i(rng.randi_range(9, 11), 3))

	if is_camp_chunk:
		# Campfire dirt clearing bordered cleanly by M0-02 grass-to-dirt edges
		ground_layer.set_cell(Vector2i(17, 7), 0, Vector2i(4, 6))
		for gx in range(18, 23):
			ground_layer.set_cell(Vector2i(gx, 7), 0, Vector2i(9, 2) if (gx == 19 or gx == 20) else Vector2i(0, 6))
		ground_layer.set_cell(Vector2i(23, 7), 0, Vector2i(5, 6))
		for gy in range(8, 11):
			ground_layer.set_cell(Vector2i(17, gy), 0, Vector2i(2, 6))
			for gx in range(18, 23):
				ground_layer.set_cell(Vector2i(gx, gy), 0, Vector2i(9, 2))
			ground_layer.set_cell(Vector2i(23, gy), 0, Vector2i(3, 6))
		ground_layer.set_cell(Vector2i(17, 11), 0, Vector2i(6, 6))
		for gx in range(18, 23):
			ground_layer.set_cell(Vector2i(gx, 11), 0, Vector2i(9, 2) if (gx == 19 or gx == 20) else Vector2i(1, 6))
		ground_layer.set_cell(Vector2i(23, 11), 0, Vector2i(7, 6))

	# Sparse natural clutter (avoid overwriting bridges/trails/river)
	for _i in range(6):
		var sx: int = rng.randi_range(start_x + 1, start_x + ChunkManager.CHUNK_TILES - 2)
		var sy: int = rng.randi_range(start_y + 1, start_y + ChunkManager.CHUNK_TILES - 2)
		if ChunkManager.is_main_trail_tile(sx, sy) or (sy < 2 and ChunkManager.is_river_tile(sx, sy, SaveManager.world_seed)):
			continue
		var sb: int = ChunkManager.get_biome(SaveManager.world_seed, sx, sy, tide)
		if is_camp_chunk and sx >= 17 and sx <= 23 and sy >= 7 and sy <= 11:
			continue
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
		"rustle_bush":
			row = 1
			fps = 3.0
			spr.offset = Vector2(0, -14)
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

	var sb_alpha: float = TimeManager.get_sunbeam_alpha()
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
	var ground_src := TileSetAtlasSource.new()
	ground_src.texture = load(ATLAS_GROUND_PATH) as Texture2D
	ground_src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	for y in range(7):
		for x in range(12):
			ground_src.create_tile(Vector2i(x, y))
	ground_ts.add_source(ground_src, 0)

	# Source 1: M4-07 (trails, rivers, ford, grass-to-pine edges, wildflower, slate, marsh, ruin)
	var m407_src := TileSetAtlasSource.new()
	m407_src.texture = load(ATLAS_M407_PATH) as Texture2D
	m407_src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	for y in range(4):
		for x in range(4):
			m407_src.create_tile(Vector2i(x, y))
	ground_ts.add_source(m407_src, 1)

	# Source 2: M5-02 (Deep Redwood floor, roots, mushrooms, cave, marsh, boardwalk, bridges, stairs)
	var m502_src := TileSetAtlasSource.new()
	m502_src.texture = load(ATLAS_M502_PATH) as Texture2D
	m502_src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	for y in range(4):
		for x in range(4):
			m502_src.create_tile(Vector2i(x, y))
	ground_ts.add_source(m502_src, 2)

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
	# Source 9: vertical wooden river bridge overlay (M5-02 r3_c1)
	var br_src := TileSetAtlasSource.new()
	br_src.texture = load("res://assets/art_sliced/terrain/m5_02/r3_c1.png") as Texture2D
	br_src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	br_src.create_tile(Vector2i(0, 0))
	clutter_ts.add_source(br_src, 9)
	clutter_layer.tile_set = clutter_ts


func _setup_build_ghost() -> void:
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


func _setup_world_prompt() -> void:
	_prompt_badge = Sprite2D.new()
	_prompt_badge.scale = Vector2(0.45, 0.45)
	_prompt_badge.z_index = 9
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_prompt_badge.material = mat
	_prompt_badge.visible = false
	add_child(_prompt_badge)


func _update_world_prompt() -> void:
	if _prompt_badge == null:
		return
	var ppos: Vector2 = survivor.global_position
	var best_pos := Vector2.ZERO
	var best_key: String = ""
	var best_d: float = 46.0

	# Check Traders
	for tpos in [TRADER_MERCHANT_POS, TRADER_HERBALIST_POS]:
		var d: float = ppos.distance_to(tpos)
		if d < best_d:
			best_d = d
			best_pos = tpos + Vector2(0, -34)
			best_key = "talk"
	# Check Waystones
	for ws in SaveManager.get_waystones_list():
		var wt: Vector2i = ws["tile"] as Vector2i
		var wp := Vector2(float(wt.x * TILE_PX + 8), float(wt.y * TILE_PX + 10))
		var d: float = ppos.distance_to(wp)
		if d < best_d:
			best_d = d
			best_pos = wp + Vector2(0, -38)
			best_key = "travel"
	# Check Harvest nodes
	if best_key.is_empty():
		for hn in _harvest_nodes:
			if is_instance_valid(hn) and not hn.already_harvested and hn.visible:
				var d: float = ppos.distance_to(hn.global_position)
				if d < best_d:
					best_d = d
					best_pos = hn.global_position + Vector2(0, -28)
					best_key = "gather"
	# Check waterline fishing prompt
	if best_key.is_empty():
		var t: Vector2i = _world_to_tile(ppos)
		var sy: int = ChunkManager.get_curved_shore_row(t.x, TimeManager.current_tide, SaveManager.world_seed)
		if t.y == sy - 1 or ChunkManager.is_bridge_tile(t.x, t.y, SaveManager.world_seed):
			best_pos = ppos + Vector2(0, -34)
			best_key = "boat"

	_prompt_badge.visible = not best_key.is_empty()
	if _prompt_badge.visible:
		_prompt_badge.texture = load(str(PROMPT_TEXTURES[best_key])) as Texture2D
		_prompt_badge.global_position = best_pos


func _setup_traders_and_waystones() -> void:
	var sh_sm: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_sm.png") as Texture2D
	var sh_md: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_md.png") as Texture2D

	# Market Stall & Dock Bell (M4-04) east of camp clearing
	entities.add_child(_make_prop_node(load("res://assets/art_sliced/characters/m4_04/r2_c2.png") as Texture2D, sh_md, Vector2(422, 184), Vector2(0, -18), 0.96, true, 12.0))
	entities.add_child(_make_prop_node(load("res://assets/art_sliced/characters/m4_04/r2_c3.png") as Texture2D, sh_sm, Vector2(394, 182), Vector2(0, -16), 0.88, false, 0.0))

	# Old Salt Maritime Merchant + Coastal Herbalist (animated idle/wave)
	for pair in [[TRADER_MERCHANT_POS, 0], [TRADER_HERBALIST_POS, 1]]:
		var npc := Node2D.new()
		npc.position = pair[0] as Vector2
		var sh := Sprite2D.new()
		sh.texture = sh_sm
		sh.modulate = Color(1, 1, 1, 0.5)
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

	# Register Camp & North Deepwood Waystones
	SaveManager.register_waystone(CAMP_WAYSTONE_TILE, "Camp Hearth", true)
	SaveManager.register_waystone(NORTH_WAYSTONE_TILE, "Redwood Bridge", false)
	for ws in SaveManager.get_waystones_list():
		var wt: Vector2i = ws["tile"] as Vector2i
		var wpos := Vector2(float(wt.x * TILE_PX + 8), float(wt.y * TILE_PX + 12))
		var wp_node := Node2D.new()
		wp_node.position = wpos
		var sh := Sprite2D.new()
		sh.texture = sh_md
		sh.modulate = Color(1, 1, 1, 0.55)
		sh.z_index = -1
		wp_node.add_child(sh)
		var sp := Sprite2D.new()
		sp.texture = load("res://assets/art_sliced/vfx/m4_09/%s.png" % ("r0_c3" if bool(ws["lit"]) else "r0_c0")) as Texture2D
		sp.offset = Vector2(0, -19)
		sp.scale = Vector2(0.92, 0.92)
		wp_node.add_child(sp)
		var emit := Sprite2D.new()
		emit.name = "GlowEmit"
		emit.texture = load("res://assets/art_sliced/characters/m4_01/waystone_emit.png") as Texture2D
		emit.position = Vector2(0, -15)
		emit.scale = Vector2(0.65, 0.65)
		emit.visible = bool(ws["lit"])
		var emat := CanvasItemMaterial.new()
		emat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		emat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		emit.material = emat
		wp_node.add_child(emit)
		entities.add_child(wp_node)
		_waystone_sprites[str(ws["key"])] = sp


func _refresh_waystone_visuals() -> void:
	for ws in SaveManager.get_waystones_list():
		var k: String = str(ws["key"])
		if _waystone_sprites.has(k):
			var sp: Sprite2D = _waystone_sprites[k] as Sprite2D
			if is_instance_valid(sp):
				var lit: bool = bool(ws["lit"])
				sp.texture = load("res://assets/art_sliced/vfx/m4_09/%s.png" % ("r0_c3" if lit else "r0_c0")) as Texture2D
				var glow: Node = sp.get_parent().get_node_or_null("GlowEmit")
				if glow != null:
					(glow as Sprite2D).visible = lit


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
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	sp.material = mat
	add_child(sp)
	_vfx_temp.append({"node": sp, "t": 0.0, "dur": 0.65})


func _tick_temp_vfx(delta: float) -> void:
	for i in range(_vfx_temp.size() - 1, -1, -1):
		var v: Dictionary = _vfx_temp[i]
		var sp: Sprite2D = v["node"] as Sprite2D
		var t: float = float(v["t"]) + delta
		var dur: float = float(v["dur"])
		v["t"] = t
		if t >= dur or not is_instance_valid(sp):
			if is_instance_valid(sp):
				sp.queue_free()
			_vfx_temp.remove_at(i)
			continue
		var fi: int = clampi(int(floor((t / dur) * 4.0)), 0, 3)
		sp.texture = load("res://assets/art_sliced/vfx/m4_09/r1_c%d.png" % fi) as Texture2D


func _on_waystone_travel_requested(tile: Vector2i, label: String) -> void:
	SaveManager.light_waystone(tile)
	_spawn_teleport_vfx(survivor.global_position)
	var dest := Vector2(float(tile.x * TILE_PX + 8), float(tile.y * TILE_PX + 22))
	survivor.global_position = dest
	_update_streamed_chunks(true)
	_spawn_teleport_vfx(dest)
	AudioManager.play_dawn_chime()
	hud.call("show_toast", "Fast-traveled to %s!" % label)


func _check_landmark_discovery() -> void:
	var ppos: Vector2 = survivor.global_position
	for lm in ChunkManager.LANDMARK_PLACEMENTS:
		var lt := Vector2i(int(lm["cx"]) * 16 + (lm["local"] as Vector2i).x, int(lm["cy"]) * 16 + (lm["local"] as Vector2i).y)
		var wp := Vector2(float(lt.x * TILE_PX + 8), float(lt.y * TILE_PX + 8))
		if ppos.distance_to(wp) <= 84.0:
			if SaveManager.mark_landmark_found(str(lm["id"]), str(lm["type"]), lt, str(lm["name"])):
				hud.call("show_toast", "Discovered: %s!" % str(lm["name"]))


func _populate_camp_props() -> void:
	var redwood_0: Texture2D = load("res://assets/art_sliced/props/m0_04/r0_c0.png") as Texture2D
	var redwood_1: Texture2D = load("res://assets/art_sliced/props/m0_04/r0_c1.png") as Texture2D
	var shadow_lg: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_lg.png") as Texture2D
	var shadow_md: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_md.png") as Texture2D
	var shadow_sm: Texture2D = load("res://assets/art_sliced/vfx/m0_07/shadow_sm.png") as Texture2D

	# Keep main north trail corridor (x=290..356) WIDE OPEN so walking straight north reaches the stairs & bridge!
	var tree_spots: Array[Array] = [
		[Vector2(142, 48), 1, 1.0],
		[Vector2(226, 46), 0, 0.96],
		[Vector2(416, 48), 1, 1.02],
		[Vector2(488, 52), 0, 1.08],
		[Vector2(128, 134), 1, 0.95],
		[Vector2(512, 140), 0, 1.06],
		[Vector2(194, 118), 1, 0.92],
		[Vector2(448, 116), 0, 0.95],
	]
	for t in tree_spots:
		entities.add_child(_make_prop_node(redwood_0 if int(t[1]) == 0 else redwood_1, shadow_lg, t[0] as Vector2, Vector2(0, -40), float(t[2]), true, 6.0))

	var boulder: Texture2D = load("res://assets/art_sliced/props/m0_05/r0_c0.png") as Texture2D
	var fern: Texture2D = load("res://assets/art_sliced/props/m0_05/r0_c1.png") as Texture2D
	var shrub: Texture2D = load("res://assets/art_sliced/props/m0_05/r1_c0.png") as Texture2D
	var log_tex: Texture2D = load("res://assets/art_sliced/props/m0_05/r1_c1.png") as Texture2D
	for p in [
		[boulder, shadow_md, Vector2(252, 112), 0.85, true, 8.0],
		[boulder, shadow_md, Vector2(404, 118), 0.9, true, 9.0],
		[log_tex, shadow_md, Vector2(262, 196), 1.0, true, 6.0],
		[log_tex, shadow_md, Vector2(394, 190), 0.95, true, 6.0],
		[shrub, shadow_sm, Vector2(166, 150), 0.95, false, 0.0],
		[shrub, shadow_sm, Vector2(462, 156), 1.0, false, 0.0],
		[fern, shadow_sm, Vector2(226, 162), 0.78, false, 0.0],
		[fern, shadow_sm, Vector2(414, 152), 0.82, false, 0.0],
	]:
		entities.add_child(_make_prop_node(p[0] as Texture2D, p[1] as Texture2D, p[2] as Vector2, Vector2(0, -16), float(p[3]), bool(p[4]), float(p[5])))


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
		sh.modulate = Color(1, 1, 1, 0.52)
		sh.position = Vector2(0, -1)
		sh.scale = Vector2.ONE * sc
		sh.z_index = -1
		body.add_child(sh)
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.offset = offset
	spr.scale = Vector2.ONE * sc
	body.add_child(spr)
	return body


func _setup_sunbeams() -> void:
	_sunbeam_base_xs.clear()
	for child in sunbeams_group.get_children():
		var s: Sprite2D = child as Sprite2D
		if s != null:
			_sunbeam_base_xs.append(s.position.x)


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
				AudioManager.play_dawn_chime()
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
		AudioManager.play_harvest_wood()
		_rebuild_all_placed_visuals()
		hud.call("show_toast", "+%d %s harvested!" % [yield_qty, RecipeCatalog.get_item_name(yield_item)])
		return true
	if kind == "fish_trap":
		SaveManager.add_item("raw_fish", 2)
		st["filled"] = false
		st["hours_grown"] = 0
		AudioManager.play_craft_done()
		_rebuild_all_placed_visuals()
		hud.call("show_toast", "+2 Silver Fish from trap!")
		return true
	if sid == "chest":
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
	AudioManager.play_craft_done()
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
					AudioManager.play_build_snap()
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
		hud.call("show_toast", "Move near your Bed or Campfire Hearth to rest.")
		return
	if not bool(_enclosure_result.get("enclosed", false)):
		hud.call("show_toast", "Enclose camp with walls & a Smart Gate for Safe Rest!")
		return
	var hrs: int = TimeManager.rest_fast_forward(6.0)
	SaveManager.player_hp = 100.0
	SaveManager.player_stamina = 100.0
	SaveManager.well_rested_hours = 8
	AudioManager.play_dawn_chime()
	hud.call("show_toast", "Well-Rested %dh until 06:00 Dawn!" % hrs)


func _on_node_harvested(item_id: String, qty: int, display_name: String) -> void:
	hud.call("show_toast", "+%d %s (%s)" % [qty, RecipeCatalog.get_item_name(item_id), display_name])


func _on_survivor_action(action_name: String) -> void:
	match action_name:
		"interact":
			if not _try_interact_trader() and not _try_interact_waystone() and not _try_repair_nearest_wall() and not _try_interact_structure() and not _try_harvest_nearest() and not _try_fish_cast():
				hud.call("show_toast", "Approach traders, Waystones, crops, traps, trees, or shore.")
		"attack":
			var hit_foe: bool = (_combat_manager != null and _swarm_manager != null and _combat_manager.trigger_manual_strike(survivor.global_position, _swarm_manager))
			if not hit_foe and not _try_harvest_nearest():
				hud.call("show_toast", "No target in swing range.")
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


func _setup_combat_systems() -> void:
	_swarm_manager = SwarmManager.new()
	_swarm_manager.name = "SwarmManager"
	entities.add_child(_swarm_manager)

	_combat_manager = CombatManager.new()
	_combat_manager.name = "CombatManager"
	add_child(_combat_manager)

	_defense_manager = DefenseManager.new()
	_defense_manager.name = "DefenseManager"
	add_child(_defense_manager)

	_crimson_boss = CrimsonBoss.new()
	_crimson_boss.name = "CrimsonBoss"
	entities.add_child(_crimson_boss)
	_combat_manager.bind_boss(_crimson_boss)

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
	_combat_manager.boss_damaged.connect(_crimson_boss.take_damage)
	_combat_manager.synergy_triggered.connect(func(sname: String, _pos: Vector2) -> void:
		hud.call("show_toast", "SYNERGY: %s!" % sname.replace("_", " ").to_upper())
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
			hud.call("set_boss_state", false, 0.0, 1.0)
			hud.call("show_banner", false, "FALLEN — CAMP RESPAWN")
	)

	_crimson_boss.hp_changed.connect(func(hp_v: float, max_v: float, bname: String) -> void:
		hud.call("set_boss_state", hp_v > 0.0, hp_v, max_v, bname)
	)
	_crimson_boss.fired_coral_spike.connect(func(sp: Vector2, dir: Vector2, dmg: float) -> void:
		_combat_manager.spawn_enemy_projectile(sp, dir, dmg, "res://assets/art_sliced/vfx/m3_10/r2_c3.png")
	)
	_crimson_boss.slam_shockwave.connect(func(pos: Vector2, rad: float, dmg: float) -> void:
		_combat_manager.trigger_spell_vfx(1, pos + Vector2(0, -10), 1.35)
		if survivor.global_position.distance_to(pos) <= rad:
			_combat_manager.apply_damage_to_player(dmg)
	)
	_crimson_boss.defeated.connect(func(bpos: Vector2) -> void:
		hud.call("set_boss_state", false, 0.0, 1.0)
		hud.call("show_banner", true, "VICTORY!")
		_combat_manager.spawn_drop("xp_crystal", bpos, 45)
		_combat_manager.spawn_drop("blueprint", bpos + Vector2(12, 0), 1)
		_combat_manager.spawn_drop("coin_pouch", bpos + Vector2(-12, 0), 50)
		SaveManager.add_coins(50)
		AudioManager.play_dawn_chime()
	)


func _on_enemy_defeated(_eid: int, _etype: String, pos: Vector2, is_elite: bool) -> void:
	_combat_manager.spawn_drop("xp_crystal", pos, 22 if is_elite else 12)
	if randf() < (0.65 if is_elite else 0.30):
		var cval: int = 12 if is_elite else 5
		_combat_manager.spawn_drop("coin_pouch", pos, cval)
		SaveManager.add_coins(cval)
	if is_elite:
		_combat_manager.spawn_drop("beast_trophy", pos, 1)


func _on_enemy_hit_player(damage: float, _pos: Vector2) -> void:
	_combat_manager.apply_damage_to_player(damage)


func _on_wall_damaged(tile: Vector2i, damage: float) -> void:
	var res: Dictionary = BuildManager.damage_structure(tile, damage)
	if bool(res.get("destroyed", false)):
		hud.call("show_toast", "A base wall was breached!")


func _on_phase_changed(new_phase: int) -> void:
	if new_phase == TimeManager.Phase.NIGHT and _wave_spawned_for_day != TimeManager.day:
		_wave_spawned_for_day = TimeManager.day
		_swarm_manager.spawn_night_wave(survivor.global_position, TimeManager.day, TimeManager.crimson_tide_active)
		hud.call("show_toast", "Nocturnal beasts emerge from the pines & surf!")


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
	var sp := HEARTH_POS + Vector2(96.0, 26.0)
	_crimson_boss.spawn_boss(sp, CrimsonBoss.DEFAULT_MAX_HP)
	hud.call("show_toast", "CRIMSON TIDE: Reef Leviathan approaches!")


func _on_relic_selected(relic_id: String) -> void:
	_combat_manager.grant_relic(relic_id, survivor.global_position)
	hud.call("show_toast", "Equipped %s!" % str(RelicCatalog.find_relic(relic_id).get("name", relic_id)))


func get_debug_refs() -> Dictionary:
	return {
		"swarm": _swarm_manager,
		"combat": _combat_manager,
		"defense": _defense_manager,
		"boss": _crimson_boss,
		"companions": _companions,
		"autopilot": _autopilot,
	}
