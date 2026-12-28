extends SceneTree

## Deterministic 40-Second Gameplay Comparison Runner (1200 frames @ 30 FPS, 960x540)
## Shared unmodified across BEFORE (v1.1.2) and AFTER (v1.2.0) captures:
##   00:00-00:08 (0..239):     Starter Camp walk around Cabin, Hearth & North Trail
##   00:08-00:15 (240..449):   North cliff pass & river bridge crossing with pets
##   00:15-00:24 (450..719):   Outer coast curve, offshore islet, shallows & deep ocean across heroes
##   00:24-00:32 (720..959):   Real combat outside camp (melee/ranged, dodge-roll, skill cast)
##   00:32-00:40 (960..1199):  Build Mode placement + Dusk -> Night sanctuary transition

var _f: int = 0
var _world: Node2D = null
var _hud: CanvasLayer = null
var _survivor: CharacterBody2D = null
var _game_cfg: Node = null
var _time_mgr: Node = null
var _save_mgr: Node = null
var _refs: Dictionary = {}
var _pending_release_pos: Vector2 = Vector2.ZERO
var _pending_release_frame: int = -1
var _report: Dictionary = {}


func _init() -> void:
	Engine.max_fps = 30
	call_deferred("_boot_world")


func _boot_world() -> void:
	_game_cfg = root.get_node_or_null("GameConfig")
	_time_mgr = root.get_node_or_null("TimeManager")
	_save_mgr = root.get_node_or_null("SaveManager")
	if _save_mgr != null:
		_save_mgr.call("reset_world_state", 4082026)
		_save_mgr.call("add_item", "driftwood", 20)
		_save_mgr.call("add_item", "stone", 12)
		_save_mgr.call("add_item", "redwood_log", 8)
		_save_mgr.call("add_item", "berries", 4)
	if _time_mgr != null:
		_time_mgr.call("jump_to", 1, 10.6, false)
	if _game_cfg != null:
		_game_cfg.call("set_hero", 2) # White Fox Spy for crisp camp loop

	var world_sc: PackedScene = load("res://scenes/world/m0_coastal_slice.tscn") as PackedScene
	_world = world_sc.instantiate() as Node2D
	root.add_child(_world)
	_hud = _world.get_node("CoastalHUD") as CanvasLayer
	_survivor = _world.get_node("Entities/Survivor") as CharacterBody2D
	_refs = _world.call("get_debug_refs") as Dictionary
	_snap_cam(Vector2(308.0, 184.0))


func _release_all_move() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		if Input.is_action_pressed(a):
			Input.action_release(a)


func _press_moves(actions: Array[String]) -> void:
	_release_all_move()
	for a in actions:
		Input.action_press(a)


func _snap_cam(pos: Vector2) -> void:
	_survivor.global_position = pos
	var cam: Camera2D = _survivor.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.reset_smoothing()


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


func _process(_delta: float) -> bool:
	_f += 1
	_flush_pending_mouse_release()
	if _world == null or not is_instance_valid(_world):
		return false

	# 00:00 - 00:08 (0..239): Starter Camp real walk around Cabin roof, Hearth & North Trail
	if _f < 240:
		if _f == 10:
			_press_moves(["move_left"])
		elif _f == 52:
			_press_moves(["move_left", "move_up"])
		elif _f == 78:
			_press_moves(["move_up"])
		elif _f == 106:
			_press_moves(["move_right"])
		elif _f == 184:
			_release_all_move()
		elif _f == 200:
			_press_moves(["move_down"])
		elif _f == 216:
			_release_all_move()
			# Verify camp idle water_mode stays "none"
			_report["camp_water_mode"] = str(_survivor.call("get_water_mode"))
		return false

	# 00:08 - 00:15 (240..449): Walk north through cliff pass & across river bridge with pets
	if _f < 450:
		if _f == 240:
			_release_all_move()
			# Align gently at south mouth of North Trail (never inside fire!)
			_snap_cam(Vector2(320.0, 118.0))
			_press_moves(["move_up"])
		elif _f == 350:
			_release_all_move()
		elif _f == 368:
			_press_moves(["move_right"])
		elif _f == 396:
			_press_moves(["move_left"])
		elif _f == 438:
			_release_all_move()
		return false

	# 00:15 - 00:24 (450..719): Outer coast curve, offshore islet, wading shallows & deep ocean across heroes
	if _f < 720:
		if _f == 450:
			_release_all_move()
			if _save_mgr != null:
				var rc: int = int(_save_mgr.call("get_item_count", "log_raft"))
				if rc > 0:
					_save_mgr.call("consume_item", "log_raft", rc)
			_game_cfg.call("set_hero", 0) # Coastal Survivor
			_snap_cam(Vector2(572.0, 224.0))
			_press_moves(["move_right", "move_down"])
		elif _f == 506:
			_press_moves(["move_right"])
		elif _f == 540:
			# Wade south into shallows without raft
			_press_moves(["move_down"])
		elif _f == 562:
			_report["shallow_water_mode"] = str(_survivor.call("get_water_mode"))
		elif _f == 590:
			# Embark into deeper ocean with raft across all 4 heroes
			if _save_mgr != null:
				_save_mgr.call("add_item", "log_raft", 1)
			_snap_cam(Vector2(624.0, 316.0))
			_game_cfg.call("set_hero", 0) # Survivor rafting
			_press_moves(["move_right"])
		elif _f == 622:
			_game_cfg.call("set_hero", 1) # Starlight Witch water flight/raft
		elif _f == 656:
			_game_cfg.call("set_hero", 2) # Fox Spy rafting
		elif _f == 688:
			_game_cfg.call("set_hero", 3) # Red Panda rafting
		elif _f == 716:
			_release_all_move()
		return false

	# 00:24 - 00:32 (720..959): Real combat sequence outside camp
	if _f < 960:
		if _f == 720:
			_release_all_move()
			_game_cfg.call("set_hero", 3) # Red Panda melee/skill
			_snap_cam(Vector2(656.0, 174.0))
			var sw: Node = _refs.get("swarm") as Node
			if sw != null:
				sw.call("spawn_enemy", "shadow_wolf", Vector2(704.0, 174.0))
				sw.call("spawn_enemy", "shore_stalker", Vector2(726.0, 186.0))
		elif _f == 755:
			_press_moves(["move_right"])
		elif _f == 772:
			_release_all_move()
			_survivor.call("trigger_action", "attack")
		elif _f == 808:
			_survivor.call("trigger_hero_skill")
		elif _f == 842:
			_game_cfg.call("set_hero", 2) # Fox Spy ranged + dodge-roll
			_survivor.call("trigger_action", "attack")
		elif _f == 874:
			_press_moves(["move_left"])
			_survivor.call("trigger_action", "dodge")
		elif _f == 902:
			_release_all_move()
			_game_cfg.call("set_hero", 1) # Starlight Witch volley
			_survivor.call("trigger_action", "attack")
		elif _f == 944:
			_release_all_move()
		return false

	# 00:32 - 00:40 (960..1199): Build Mode placement + Dusk -> Night sanctuary transition
	if _f == 960:
		_game_cfg.call("set_hero", 2)
		_snap_cam(Vector2(304.0, 182.0))
		_hud.call("set_build_mode", true)
		_world.call("set_build_preview_tile", Vector2i(22, 11))
		_world.call("_sync_build_confirm_pill")
	elif _f == 996:
		var place_btn: Button = _hud.get_node_or_null("SafeArea/Root/BuildConfirmPill/HBox/PlaceBtn") as Button
		_click_control_real(place_btn)
	elif _f == 1014:
		_report["wall_placed"] = bool(_save_mgr.call("has_structure", Vector2i(22, 11)))
		var done_btn: TextureButton = _hud.get_node_or_null("SafeArea/Root/BuildCatStrip/CatHBox/DoneBuildBtn") as TextureButton
		_click_control_real(done_btn)
	elif _f >= 1020 and _f < 1190:
		var u: float = clampf(float(_f - 1020) / 145.0, 0.0, 1.0)
		if _time_mgr != null:
			_time_mgr.call("jump_to", 1, lerpf(17.1, 22.8, u), false)
		if _f == 1090:
			_press_moves(["move_left"])
		elif _f == 1118:
			_release_all_move()
	elif _f == 1192:
		_report["final_pos"] = [snappedf(_survivor.global_position.x, 0.1), snappedf(_survivor.global_position.y, 0.1)]
		print("[COMPARE_VERIFY] ", JSON.stringify(_report))

	return false
