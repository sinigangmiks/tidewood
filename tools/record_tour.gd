extends SceneTree

## Reusable Automated 45-Second Gameplay Tour Recorder (Tidewood v1.1.0)
## Usage:
##   godot --path . --rendering-driver opengl3 --resolution 960x540 \
##     --write-movie tour_v110.avi --fixed-fps 30 --quit-after 1350 \
##     -s res://tools/record_tour.gd
##
## Scripted timeline (30 FPS, 1350 frames = 45.0s):
##   0s-5s   (0..150):     Hero Select -> highlight heroes -> White Fox Spy -> Day 1
##   5s-15s  (150..450):   Camp loop, idle, sprint R/L, gun-kata, dive-roll, interact Chest
##   15s-23s (450..690):   Build Mode (hide HUD), switch categories, ghost drag, Place, Done
##   23s-30s (690..900):   Walk to Cabin, enter interior (2 windows, trophies, pets), exit
##   30s-37s (900..1110):  Real mouse click X tests (World Map, Almanac, Radial Wheel)
##   37s-45s (1110..1350): Smooth Dusk->Night lighting, Hearth/Cabin walk, 1 wolf combat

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
var _verify_log: Dictionary = {
	"inv_closed_x": false,
	"wall_placed": false,
	"cabin_exited": false,
	"map_closed_x": false,
	"almanac_closed_x": false,
	"radial_closed_x": false,
	"settings_closed_x": false,
}
var _wolf_spawned: bool = false


func _init() -> void:
	Engine.max_fps = 30
	call_deferred("_boot_menu")


func _boot_menu() -> void:
	_game_cfg = root.get_node_or_null("GameConfig")
	_time_mgr = root.get_node_or_null("TimeManager")
	_save_mgr = root.get_node_or_null("SaveManager")
	if _save_mgr != null:
		_save_mgr.call("reset_world_state", 4082026)
		_save_mgr.call("add_item", "driftwood", 14)
		_save_mgr.call("add_item", "stone", 8)
		_save_mgr.call("add_item", "redwood_log", 6)
		_save_mgr.call("add_item", "berries", 4)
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
		_game_cfg.call("set_hero", 2) # White Fox Mercenary Spy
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
	_survivor.global_position = Vector2(304.0, 174.0)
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
	var center_canvas: Vector2 = ctrl.get_global_rect().get_center()
	var xf: Transform2D = root.get_final_transform()
	var win_pt: Vector2 = xf * center_canvas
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

	# ---------------------------------------------------------
	# 0s - 5s (frames 1..150): Hero Select -> White Fox Spy
	# ---------------------------------------------------------
	if _f < 150:
		if _creator != null and is_instance_valid(_creator):
			var cards: HBoxContainer = _creator.get_node_or_null("CenterContainer/Panel/Pad/VBox/CardsRow") as HBoxContainer
			if cards != null and cards.get_child_count() >= 4:
				if _f == 25:
					(cards.get_child(1) as TextureButton).emit_signal("pressed") # Starlight Witch
				elif _f == 55:
					(cards.get_child(3) as TextureButton).emit_signal("pressed") # Red Panda
				elif _f == 85:
					(cards.get_child(2) as TextureButton).emit_signal("pressed") # White Fox Spy
		if _f == 145:
			_launch_world()
		return false

	if _world == null or not is_instance_valid(_world):
		return false

	# ---------------------------------------------------------
	# 5s - 15s (frames 150..450): Day 1 Camp & Fox Motion Check
	# ---------------------------------------------------------
	if _f < 450:
		if _f == 175:
			_press_move("move_left")
		elif _f == 210:
			_press_move("move_up")
		elif _f == 224:
			_release_all_move() # Pause beside Starter Chest (single-target highlight!)
		elif _f == 252:
			_press_move("move_right") # Sprint right across clearing
		elif _f == 296:
			_press_move("move_left")  # Sprint left back across clearing
		elif _f == 332:
			_release_all_move()       # Brief idle
		elif _f == 356:
			# Dual-pistol gun-kata + tracers!
			_survivor.call("trigger_action", "attack")
			_survivor.call("trigger_hero_skill")
		elif _f == 382:
			# Dodge-roll animation
			_survivor.call("play_preview_anim", &"dive")
			_press_move("move_right")
		elif _f == 406:
			_release_all_move()
			_survivor.call("play_preview_anim", &"idle", 0)
			# Step up beside Starter Chest and interact
			_survivor.global_position = Vector2(262.0, 154.0)
		elif _f == 416:
			_survivor.call("trigger_action", "interact")
		elif _f == 438:
			var inv_close: TextureButton = _hud.get_node_or_null("SafeArea/Root/InventoryModal/CenterContainer/Frame/CloseButton") as TextureButton
			_click_control_real(inv_close)
		elif _f == 446:
			var inv_mod: Control = _hud.get_node("SafeArea/Root/InventoryModal") as Control
			_verify_log["inv_closed_x"] = (not inv_mod.visible)
		return false

	# ---------------------------------------------------------
	# 15s - 23s (frames 450..690): Clean Two-Step Build Mode
	# ---------------------------------------------------------
	if _f < 690:
		if _f == 450:
			_release_all_move()
			_hud.call("set_build_mode", true)
		elif _f == 482:
			_hud.call("select_mobile_category", "Farm")
		elif _f == 512:
			_hud.call("select_mobile_category", "Defense")
		elif _f == 542:
			_hud.call("select_mobile_category", "Build")
			_world.call("set_build_preview_tile", Vector2i(19, 11))
			_world.call("_sync_build_confirm_pill")
		elif _f == 565:
			_world.call("set_build_preview_tile", Vector2i(20, 11))
			_world.call("_sync_build_confirm_pill")
		elif _f == 588:
			_world.call("set_build_preview_tile", Vector2i(21, 10))
			_world.call("_sync_build_confirm_pill")
		elif _f == 610:
			_world.call("set_build_preview_tile", Vector2i(22, 10))
			_world.call("_sync_build_confirm_pill")
		elif _f == 632:
			var place_btn: Button = _hud.get_node_or_null("SafeArea/Root/BuildConfirmPill/HBox/PlaceBtn") as Button
			_click_control_real(place_btn)
		elif _f == 646:
			_verify_log["wall_placed"] = bool(_save_mgr.call("has_structure", Vector2i(22, 10)))
		elif _f == 666:
			var done_btn: TextureButton = _hud.get_node_or_null("SafeArea/Root/BuildCatStrip/CatHBox/DoneBuildBtn") as TextureButton
			_click_control_real(done_btn)
		return false

	# ---------------------------------------------------------
	# 23s - 30s (frames 690..900): Homestead Cabin Interior
	# ---------------------------------------------------------
	if _f < 900:
		if _f == 690:
			_press_move("move_left")
		elif _f == 716:
			_release_all_move()
			_survivor.global_position = Vector2(218.0, 158.0)
			# Pre-mount 2 trophies purely for the tour showcase inside the cabin
			_save_mgr.call("record_boss_defeat", "crimson_leviathan")
			_save_mgr.call("record_boss_defeat", "elder_treant")
		elif _f == 730:
			_hud.call("open_homestead_interior")
		elif _f == 868:
			var door_btn: TextureButton = _hud.get_node_or_null("HomesteadInterior/Room/ExitDoorBtn") as TextureButton
			_click_control_real(door_btn)
		elif _f == 884:
			var home: Control = _hud.get_node("HomesteadInterior") as Control
			_verify_log["cabin_exited"] = (not home.visible)
		return false

	# ---------------------------------------------------------
	# 30s - 37s (frames 900..1110): Real X Button Verification
	#   Includes World Map, Almanac, Radial Wheel, and PauseSettingsModal!
	# ---------------------------------------------------------
	if _f < 1110:
		if _f == 905:
			var comp_arr: Array[Vector2] = [Vector2(292, 174), Vector2(346, 170), Vector2(310, 190)]
			_save_mgr.call("mark_chunk_discovered", 1, -1)
			_save_mgr.call("mark_chunk_discovered", 0, 0)
			_hud.call("open_world_map", Vector2i(14, 10), comp_arr)
		elif _f == 942:
			var map_x: TextureButton = _hud.get_node_or_null("SafeArea/Root/WorldMapModal/CenterContainer/Panel/CloseBtn") as TextureButton
			_click_control_real(map_x)
		elif _f == 950:
			var map_m: Control = _hud.get_node("SafeArea/Root/WorldMapModal") as Control
			_verify_log["map_closed_x"] = (not map_m.visible)
		elif _f == 956:
			_hud.call("open_almanac", "trophies")
		elif _f == 992:
			var alm_x: TextureButton = _hud.get_node_or_null("SafeArea/Root/AlmanacModal/CenterContainer/Panel/CloseBtn") as TextureButton
			_click_control_real(alm_x)
		elif _f == 1000:
			var alm_m: Control = _hud.get_node("SafeArea/Root/AlmanacModal") as Control
			_verify_log["almanac_closed_x"] = (not alm_m.visible)
		elif _f == 1006:
			_hud.call("set_radial_open", true)
		elif _f == 1040:
			var rad_x: TextureButton = _hud.get_node_or_null("SafeArea/Root/RadialOverlay/WheelWrap/RadClose") as TextureButton
			_click_control_real(rad_x)
		elif _f == 1048:
			var rad_m: Control = _hud.get_node("SafeArea/Root/RadialOverlay") as Control
			_verify_log["radial_closed_x"] = (not rad_m.visible)
		elif _f == 1054:
			var dn_btn: TextureButton = _hud.get_node_or_null("SafeArea/Root/TopRightMedallions/Row/DayNightBtn") as TextureButton
			_click_control_real(dn_btn)
		elif _f == 1098:
			var set_x: TextureButton = _hud.get_node_or_null("PauseSettingsModal/CenterContainer/Panel/CloseButton") as TextureButton
			_click_control_real(set_x)
		elif _f == 1106:
			var set_m: Control = _hud.get_node("PauseSettingsModal") as Control
			_verify_log["settings_closed_x"] = (not set_m.visible) and (not paused)
		return false

	# ---------------------------------------------------------
	# 37s - 45s (frames 1110..1350): Dusk -> Night Lighting
	# ---------------------------------------------------------
	var u: float = clampf(float(_f - 1110) / 180.0, 0.0, 1.0)
	var hour_val: float = lerpf(17.1, 22.4, u)
	if _time_mgr != null:
		_time_mgr.call("jump_to", 1, hour_val, false)

	if _f == 1115:
		_press_move("move_right") # Walk past Cabin glowing windows & Hearth firelight
	elif _f == 1205:
		_release_all_move()
		if not _wolf_spawned:
			_wolf_spawned = true
			var swarm: Node = _refs.get("swarm") as Node
			if swarm != null:
				swarm.call("spawn_enemy", "shadow_wolf", Vector2(394.0, 174.0))
	elif _f == 1245:
		# Aim right & fire dual-pistol tracer at approaching wolf in warm vs cool light
		_survivor.call("trigger_action", "attack")
		_survivor.call("trigger_hero_skill")
	elif _f == 1340:
		print("[TOUR_VERIFY] ", JSON.stringify(_verify_log))

	return false
