extends SceneTree

## Comprehensive "See All, Try All" Gameplay Tour Recorder (Tidewood v1.1.2)
## 1500 frames @ 30 FPS = 50.0s covering EVERY major feature & fix:
##   0s-4s   (0..120):     Hero Select -> all 4 heroes -> Red Panda Shinobi
##   4s-12s  (120..360):   Camp, Waterfall plunge pool, Cliff collision stop, River pet follow
##   12s-19s (360..570):   Outer curved coastline, calm meadow/sand, ALL-hero water raft anim + ripples
##   19s-25s (570..750):   Full combat swings, Dodge/Dash burst, Skill VFX (Red Panda, Fox, Witch)
##   25s-32s (750..960):   Build Mode (padded Place/Cancel & Bench, hidden combat/right-thumb HUD)
##   32s-38s (960..1140):  Homestead Interior (flicker, trophies, seated pets, Exit Door)
##   38s-43s (1140..1290): Real X tests (World Map, Almanac, Radial Wheel, PauseSettings sliders)
##   43s-50s (1290..1500): Dusk -> Night lighting (radial fire shadows, wolf combat, dodge)

var _f: int = 0
var _menu: Control = null
var _creator: Control = null
var _world: Node2D = null
var _hud: CanvasLayer = null
var _survivor: CharacterBody2D = null
var _game_cfg: Node = null
var _time_mgr: Node = null
var _save_mgr: Node = null
var _refs: Dictionary = {}

var _pending_release_pos: Vector2 = Vector2.ZERO
var _pending_release_frame: int = -1
var _cliff_start_y: float = 0.0
var _verify_log: Dictionary = {
	"cliff_blocked": false,
	"wall_placed": false,
	"cabin_exited": false,
	"map_closed_x": false,
	"almanac_closed_x": false,
	"radial_closed_x": false,
	"settings_closed_x": false,
}


func _init() -> void:
	Engine.max_fps = 30
	call_deferred("_boot_menu")


func _boot_menu() -> void:
	_game_cfg = root.get_node_or_null("GameConfig")
	_time_mgr = root.get_node_or_null("TimeManager")
	_save_mgr = root.get_node_or_null("SaveManager")
	if _save_mgr != null:
		_save_mgr.call("reset_world_state", 4082026)
		_save_mgr.call("add_item", "driftwood", 18)
		_save_mgr.call("add_item", "stone", 10)
		_save_mgr.call("add_item", "redwood_log", 8)
		_save_mgr.call("add_item", "berries", 4)
		_save_mgr.call("add_item", "log_raft", 1)
	if _time_mgr != null:
		_time_mgr.call("jump_to", 1, 10.8, false)
	if _game_cfg != null:
		_game_cfg.call("set_hero", 0)
	var menu_sc: PackedScene = load("res://scenes/ui/main_menu.tscn") as PackedScene
	_menu = menu_sc.instantiate() as Control
	root.add_child(_menu)
	_creator = _menu.get_node("CharacterCreatorModal") as Control
	_creator.call("open_creator")


func _launch_world() -> void:
	if _game_cfg != null:
		_game_cfg.call("set_hero", 3) # Red Panda Shinobi
	if _menu != null and is_instance_valid(_menu):
		_menu.queue_free()
		_menu = null
		_creator = null
	var world_sc: PackedScene = load("res://scenes/world/m0_coastal_slice.tscn") as PackedScene
	_world = world_sc.instantiate() as Node2D
	root.add_child(_world)
	_hud = _world.get_node("CoastalHUD") as CanvasLayer
	_survivor = _world.get_node("Entities/Survivor") as CharacterBody2D
	_refs = _world.call("get_debug_refs") as Dictionary
	_survivor.global_position = Vector2(220.0, 128.0)
	var cam: Camera2D = _survivor.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.reset_smoothing()


func _release_all_move() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		if Input.is_action_pressed(a):
			Input.action_release(a)


func _press_move(action_name: String) -> void:
	_release_all_move()
	Input.action_press(action_name)


func _click_control_real(ctrl: Control) -> bool:
	if ctrl == null or not is_instance_valid(ctrl) or not ctrl.is_visible_in_tree():
		return false
	var win_pt: Vector2 = root.get_final_transform() * ctrl.get_global_rect().get_center()
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = win_pt
	down.global_position = win_pt
	root.push_input(down, false)
	_pending_release_pos = win_pt
	_pending_release_frame = _f + 2
	return true


func _flush_pending_mouse_release() -> void:
	if _f == _pending_release_frame:
		var up := InputEventMouseButton.new()
		up.button_index = MOUSE_BUTTON_LEFT
		up.pressed = false
		up.position = _pending_release_pos
		up.global_position = _pending_release_pos
		root.push_input(up, false)
		_pending_release_frame = -1


func _snap_cam(pos: Vector2) -> void:
	_survivor.global_position = pos
	var cam: Camera2D = _survivor.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.reset_smoothing()


func _process(_delta: float) -> bool:
	_f += 1
	_flush_pending_mouse_release()

	# 0s - 4s: Hero Select showcasing all 4 heroes
	if _f < 120:
		if _creator != null and is_instance_valid(_creator):
			var cards: HBoxContainer = _creator.get_node_or_null("CenterContainer/Panel/Pad/VBox/CardsRow") as HBoxContainer
			if cards != null and cards.get_child_count() >= 4:
				if _f == 20:
					(cards.get_child(1) as TextureButton).emit_signal("pressed")
				elif _f == 45:
					(cards.get_child(2) as TextureButton).emit_signal("pressed")
				elif _f == 70:
					(cards.get_child(3) as TextureButton).emit_signal("pressed")
		if _f == 115:
			_launch_world()
		return false

	if _world == null or not is_instance_valid(_world):
		return false

	# 4s - 12s: Waterfall plunge pool, Cliff wall collision check, River pet follow
	if _f < 360:
		if _f == 165:
			_press_move("move_up") # Try walking straight into slate cliff at x=220 (tile 13, blocked!)
			_cliff_start_y = _survivor.global_position.y
		elif _f == 220:
			_release_all_move()
			# Should have stopped around cliff base y >= 82 instead of walking up onto y=48
			_verify_log["cliff_blocked"] = (_survivor.global_position.y >= 72.0)
			_snap_cam(Vector2(312.0, -24.0)) # Right at the northern river bridge
		elif _f == 265:
			_press_move("move_up") # Cross bridge into redwood woods — pets follow across water!
		elif _f == 350:
			_release_all_move()
		return false

	# 12s - 19s: Outer curved coastline + calm meadow/sand + ALL-hero water raft animations
	if _f < 570:
		if _f == 360:
			_snap_cam(Vector2(760.0, 224.0)) # Outer eastern bay showing M5-09 curved shore + smooth sand/grass
		elif _f == 415:
			_snap_cam(Vector2(760.0, 294.0)) # Paddle raft in shallow ocean as Red Panda
			_press_move("move_right")
		elif _f == 455:
			_game_cfg.call("set_hero", 2) # White Fox Spy rafting!
		elif _f == 495:
			_game_cfg.call("set_hero", 1) # Starlight Witch rafting!
		elif _f == 535:
			_game_cfg.call("set_hero", 0) # Coastal Survivor rafting!
		elif _f == 565:
			_release_all_move()
		return false

	# 19s - 25s: Full combat swings, Dodge/Dash burst & Skill VFX
	if _f < 750:
		if _f == 570:
			_snap_cam(Vector2(316.0, 174.0))
			_game_cfg.call("set_hero", 3) # Red Panda Shinobi
			_survivor.call("trigger_action", "attack")
		elif _f == 612:
			_survivor.call("trigger_hero_skill")
		elif _f == 650:
			_game_cfg.call("set_hero", 2) # Fox Spy gun-kata + dodge
			_survivor.call("trigger_action", "attack")
		elif _f == 688:
			_press_move("move_right")
			_survivor.call("trigger_action", "dodge")
		elif _f == 716:
			_release_all_move()
			_game_cfg.call("set_hero", 1) # Starlight Witch arcane volley
			_survivor.call("trigger_action", "attack")
		return false

	# 25s - 32s: Build Mode (widened Place/Cancel pill, padded 7-slot Bench drawer)
	if _f < 960:
		if _f == 750:
			_game_cfg.call("set_hero", 2)
			_hud.call("set_build_mode", true)
		elif _f == 805:
			_hud.call("select_mobile_category", "Farm")
		elif _f == 845:
			_hud.call("select_mobile_category", "Defense")
		elif _f == 880:
			_hud.call("select_mobile_category", "Build")
			_world.call("set_build_preview_tile", Vector2i(22, 10))
			_world.call("_sync_build_confirm_pill")
		elif _f == 915:
			var place_btn: Button = _hud.get_node_or_null("SafeArea/Root/BuildConfirmPill/HBox/PlaceBtn") as Button
			_click_control_real(place_btn)
		elif _f == 928:
			_verify_log["wall_placed"] = bool(_save_mgr.call("has_structure", Vector2i(22, 10)))
		elif _f == 944:
			var done_btn: TextureButton = _hud.get_node_or_null("SafeArea/Root/BuildCatStrip/CatHBox/DoneBuildBtn") as TextureButton
			_click_control_real(done_btn)
		return false

	# 32s - 38s: Homestead Cabin Interior
	if _f < 1140:
		if _f == 960:
			_save_mgr.call("record_boss_defeat", "crimson_leviathan")
			_save_mgr.call("record_boss_defeat", "elder_treant")
			_hud.call("open_homestead_interior", 42)
		elif _f == 1110:
			var door_btn: TextureButton = _hud.get_node_or_null("HomesteadInterior/Room/ExitDoorBtn") as TextureButton
			_click_control_real(door_btn)
		elif _f == 1126:
			_verify_log["cabin_exited"] = (not (_hud.get_node("HomesteadInterior") as Control).visible)
		return false

	# 38s - 43s: Real X Close Tests (WorldMap, Almanac, Radial, PauseSettings)
	if _f < 1290:
		if _f == 1142:
			_save_mgr.call("mark_chunk_discovered", 1, -1)
			_save_mgr.call("mark_chunk_discovered", 0, 0)
			var comps: Array[Vector2] = [Vector2(292, 174), Vector2(346, 170)]
			_hud.call("open_world_map", Vector2i(14, 10), comps)
		elif _f == 1170:
			_click_control_real(_hud.get_node_or_null("SafeArea/Root/WorldMapModal/CenterContainer/Panel/CloseBtn") as Control)
		elif _f == 1178:
			_verify_log["map_closed_x"] = (not (_hud.get_node("SafeArea/Root/WorldMapModal") as Control).visible)
			_hud.call("open_almanac", "trophies")
		elif _f == 1206:
			_click_control_real(_hud.get_node_or_null("SafeArea/Root/AlmanacModal/CenterContainer/Panel/CloseBtn") as Control)
		elif _f == 1214:
			_verify_log["almanac_closed_x"] = (not (_hud.get_node("SafeArea/Root/AlmanacModal") as Control).visible)
			_hud.call("set_radial_open", true)
		elif _f == 1240:
			_click_control_real(_hud.get_node_or_null("SafeArea/Root/RadialOverlay/WheelWrap/RadClose") as Control)
		elif _f == 1248:
			_verify_log["radial_closed_x"] = (not (_hud.get_node("SafeArea/Root/RadialOverlay") as Control).visible)
			_click_control_real(_hud.get_node_or_null("SafeArea/Root/TopRightMedallions/Row/DayNightBtn") as Control)
		elif _f == 1278:
			_click_control_real(_hud.get_node_or_null("PauseSettingsModal/CenterContainer/Panel/CloseButton") as Control)
		elif _f == 1286:
			_verify_log["settings_closed_x"] = (not (_hud.get_node("PauseSettingsModal") as Control).visible) and (not paused)
		return false

	# 43s - 50s: Dusk -> Night lighting (radial fire shadows, glowing Hearth, wolf combat, dodge)
	var u: float = clampf(float(_f - 1290) / 140.0, 0.0, 1.0)
	if _time_mgr != null:
		_time_mgr.call("jump_to", 1, lerpf(17.1, 22.6, u), false)
	if _f == 1350:
		var sw: Node = _refs.get("swarm") as Node
		if sw != null:
			sw.call("spawn_enemy", "shadow_wolf", Vector2(394.0, 174.0))
	elif _f == 1390:
		_survivor.call("trigger_action", "attack")
	elif _f == 1430:
		_press_move("move_left")
		_survivor.call("trigger_action", "dodge")
	elif _f == 1460:
		_release_all_move()
	elif _f == 1492:
		print("[TOUR_VERIFY] ", JSON.stringify(_verify_log))

	return false
