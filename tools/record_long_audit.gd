extends SceneTree

## Continuous 120-Second (2880 frames @ 24 FPS, 960x540) Uninterrupted Audit Recorder (v1.3.0)
## Output: audit_v130.mp4 with tiny top-corner debug strip: Chapter | Hero | Anim | WaterD | Auto | FPS
##
## Chapters:
##   00:00-00:12 (0..287):     Hero Select -> browse 4 heroes -> launch Fox Spy
##   00:12-00:24 (288..575):   Camp life, Hearth solid ring, Cabin roof fade, focus ring below feet
##   00:24-00:34 (576..815):   4-Layer Scrolling Waterfall close-up & solid collider check
##   00:34-00:50 (816..1199):  Organic North Trail + Smart Autopilot AStar routing over river bridge
##   00:50-01:06 (1200..1583): Shallow wading (32% submerge + ripples), Witch hover, deep raft to dressed islet
##   01:06-01:28 (1584..2111): Melee (Red Panda, 8-slot + hit feel), Ranged (Fox Spy kite/LOS), Witch volley
##   01:28-01:40 (2112..2399): Build Mode placement + removal (live single-cell AStar sync)
##   01:40-01:50 (2400..2639): Homestead Cabin Interior (flicker, trophies, pets, exit)
##   01:50-02:00 (2640..2879): Dusk -> Night survival sanctuary & beast wave outside camp

const FPS_REC: int = 24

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

var _strip_layer: CanvasLayer = null
var _strip_lbl: Label = null
var _chapter: String = "Hero Select"
var _pending_release_pos: Vector2 = Vector2.ZERO
var _pending_release_frame: int = -1
var _verify: Dictionary = {
	"waterfall_layers": 0,
	"focus_ring_z": 99,
	"wade_mode": "",
	"witch_hover_mode": "",
	"deep_raft_mode": "",
	"wall_placed": false,
	"wall_removed": false,
	"cabin_exited": false,
	"astar_path_len": 0,
}


func _init() -> void:
	Engine.max_fps = FPS_REC
	call_deferred("_boot_menu")


func _setup_debug_strip() -> void:
	if _strip_layer != null and is_instance_valid(_strip_layer):
		return
	_strip_layer = CanvasLayer.new()
	_strip_layer.layer = 50
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.11, 0.72)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	panel.add_theme_stylebox_override("panel", sb)
	panel.position = Vector2(4, 2)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip_lbl = Label.new()
	_strip_lbl.add_theme_font_size_override("font_size", 5)
	_strip_lbl.add_theme_color_override("font_color", Color(0.92, 0.98, 0.90))
	_strip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_strip_lbl)
	_strip_layer.add_child(panel)
	root.add_child(_strip_layer)


func _update_debug_strip() -> void:
	if _strip_lbl == null:
		return
	var hero_id: String = str(_game_cfg.call("get_active_hero_id")) if _game_cfg != null else "?"
	var anim_nm: String = "?"
	var wd: float = 0.0
	var wm: String = "none"
	var auto_s: String = "OFF"
	if _survivor != null and is_instance_valid(_survivor):
		var sp: AnimatedSprite2D = _survivor.get_node_or_null("Sprite") as AnimatedSprite2D
		if sp != null:
			anim_nm = str(sp.animation)
		wm = str(_survivor.call("get_water_mode"))
		var wseed: int = int(_save_mgr.get("world_seed")) if _save_mgr != null else 4082026
		var cur_tide: int = int(_time_mgr.get("current_tide")) if _time_mgr != null else 0
		wd = ChunkManager.get_water_depth_field(wseed, _survivor.global_position.x / 16.0, _survivor.global_position.y / 16.0, cur_tide)
	if _refs.has("autopilot"):
		var ap: Object = _refs["autopilot"] as Object
		auto_s = ["OFF", "WORK", "FIGHT", "HOME"][int(ap.get("active_mode"))]
	_strip_lbl.text = "%s | %s | %s (%s) | d=%.2f | Auto:%s | %d FPS" % [_chapter, hero_id, anim_nm, wm, wd, auto_s, int(Engine.get_frames_per_second())]


func _boot_menu() -> void:
	_setup_debug_strip()
	_game_cfg = root.get_node_or_null("GameConfig")
	_time_mgr = root.get_node_or_null("TimeManager")
	_save_mgr = root.get_node_or_null("SaveManager")
	if _save_mgr != null:
		_save_mgr.call("reset_world_state", 4082026)
		_save_mgr.call("add_item", "driftwood", 22)
		_save_mgr.call("add_item", "stone", 12)
		_save_mgr.call("add_item", "redwood_log", 10)
		_save_mgr.call("add_item", "berries", 4)
	if _time_mgr != null:
		_time_mgr.call("jump_to", 1, 10.6, false)
	if _game_cfg != null:
		_game_cfg.call("set_hero", 0)
	var menu_sc: PackedScene = load("res://scenes/ui/main_menu.tscn") as PackedScene
	_menu = menu_sc.instantiate() as Control
	root.add_child(_menu)
	_creator = _menu.get_node("CharacterCreatorModal") as Control
	_creator.call("open_creator")


func _launch_world() -> void:
	if _game_cfg != null:
		_game_cfg.call("set_hero", 2) # White Fox Spy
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
	var wf: Node2D = _refs.get("waterfall") as Node2D
	if wf != null:
		_verify["waterfall_layers"] = wf.get_child_count()
	var fr: Node2D = _world.get("_focus_ring") as Node2D
	if fr != null:
		_verify["focus_ring_z"] = fr.z_index
	_snap_cam(Vector2(304.0, 184.0))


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
	if _f % 4 == 1:
		_update_debug_strip()

	# 00:00 - 00:12 (0..287): Hero Select -> browse 4 heroes -> launch Fox Spy
	if _f < 288:
		_chapter = "Hero Select"
		if _creator != null and is_instance_valid(_creator):
			var cards: HBoxContainer = _creator.get_node_or_null("CenterContainer/Panel/Pad/VBox/CardsRow") as HBoxContainer
			if cards != null and cards.get_child_count() >= 4:
				if _f == 60:
					(cards.get_child(1) as TextureButton).emit_signal("pressed")
				elif _f == 120:
					(cards.get_child(3) as TextureButton).emit_signal("pressed")
				elif _f == 180:
					(cards.get_child(2) as TextureButton).emit_signal("pressed")
		if _f == 270:
			_launch_world()
		return false

	if _world == null or not is_instance_valid(_world):
		return false

	# 00:12 - 00:24 (288..575): Camp life, Hearth ring walk, Cabin roof fade
	if _f < 576:
		_chapter = "Camp Life"
		if _f == 300:
			_press_moves(["move_up"]) # Stop cleanly against solid Hearth ring!
		elif _f == 360:
			_press_moves(["move_left"])
		elif _f == 416:
			_press_moves(["move_up"])
		elif _f == 452:
			_press_moves(["move_right"]) # Pass behind Cabin roof -> smooth fade!
		elif _f == 528:
			_release_all_move()
		return false

	# 00:24 - 00:34 (576..815): 4-Layer Scrolling Waterfall close-up & collider check
	if _f < 816:
		_chapter = "4-Layer Waterfall"
		if _f == 576:
			_snap_cam(Vector2(152.0, 128.0))
			_press_moves(["move_up"]) # Test solid waterfall rock collider
		elif _f == 670:
			_release_all_move()
		elif _f == 730:
			_press_moves(["move_right"])
		elif _f == 790:
			_release_all_move()
		return false

	# 00:34 - 00:50 (816..1199): Organic North Trail + Smart Autopilot AStar routing across bridge
	if _f < 1200:
		_chapter = "North + AStar Auto"
		if _f == 816:
			_release_all_move()
			# Place a test wall barrier on the path so AStar routes cleanly around it!
			if _save_mgr != null:
				_save_mgr.call("set_structure", Vector2i(19, 6), {"id": "wall", "tier": 1, "hp": 60.0, "max_hp": 60.0})
			var ap: Object = _refs["autopilot"] as Object
			ap.call("update_structure_cell", Vector2i(19, 6), true)
			var path: PackedVector2Array = ap.call("find_path_world", Vector2(304, 118), Vector2(312, -110))
			_verify["astar_path_len"] = path.size()
			_snap_cam(Vector2(312.0, 120.0))
			_press_moves(["move_up"])
		elif _f == 872:
			_press_moves(["move_right", "move_up"])
		elif _f == 910:
			_press_moves(["move_up"])
		elif _f == 1020:
			_release_all_move()
			(_refs["autopilot"] as Object).call("set_flag", "work", true)
		elif _f == 1170:
			(_refs["autopilot"] as Object).call("clear_all_on_manual_input")
			_release_all_move()
			if _save_mgr != null:
				_save_mgr.call("remove_structure", Vector2i(19, 6))
			(_refs["autopilot"] as Object).call("update_structure_cell", Vector2i(19, 6), false)
		return false

	# 00:50 - 01:06 (1200..1583): Shallow wading (32% submerge + ripples), Witch hover, deep raft to dressed islet!
	if _f < 1584:
		_chapter = "Water & Islet"
		if _f == 1200:
			_release_all_move()
			var rc: int = int(_save_mgr.call("get_item_count", "log_raft"))
			if rc > 0:
				_save_mgr.call("consume_item", "log_raft", rc)
			_game_cfg.call("set_hero", 0) # Survivor wading!
			_snap_cam(Vector2(576.0, 290.0))
			_press_moves(["move_right"])
		elif _f == 1265:
			_verify["wade_mode"] = str(_survivor.call("get_water_mode"))
			_game_cfg.call("set_hero", 1) # Starlight Witch broom hover!
		elif _f == 1335:
			_verify["witch_hover_mode"] = str(_survivor.call("get_water_mode"))
			_release_all_move()
			_save_mgr.call("add_item", "log_raft", 1)
			_game_cfg.call("set_hero", 3) # Red Panda rafting in deep ocean!
			_snap_cam(Vector2(672.0, 360.0)) # Deep south-east water past islet halo -> row 22.5!
			_press_moves(["move_right"])
		elif _f == 1410:
			_verify["deep_raft_mode"] = str(_survivor.call("get_water_mode"))
			_game_cfg.call("set_hero", 2) # Fox Spy rafting toward dressed East Islet!
			_snap_cam(Vector2(672.0, 364.0))
			_press_moves(["move_up"])
		elif _f == 1560:
			_release_all_move()
		return false

	# 01:06 - 01:28 (1584..2111): Melee (Red Panda 8-slot + hit feel), Ranged (Fox kite/LOS), Witch volley
	if _f < 2112:
		_chapter = "Combat & Ranges"
		var sw: Node = _refs.get("swarm") as Node
		if _f == 1584:
			_release_all_move()
			_game_cfg.call("set_hero", 3) # Red Panda melee + 8-slot surround + hit feel
			_snap_cam(Vector2(648.0, 174.0))
			if sw != null:
				sw.call("spawn_enemy", "shadow_wolf", Vector2(682.0, 168.0))
				sw.call("spawn_enemy", "shore_stalker", Vector2(688.0, 184.0))
		elif _f == 1620 or _f == 1660 or _f == 1700:
			_survivor.call("trigger_action", "attack")
		elif _f == 1740:
			_survivor.call("trigger_hero_skill")
		elif _f == 1780:
			_game_cfg.call("set_hero", 2) # Fox Spy ranged kite/LOS + Auto-Fight!
			if sw != null:
				sw.call("spawn_enemy", "reef_spitter", Vector2(760.0, 174.0))
				sw.call("spawn_enemy", "shadow_wolf", Vector2(676.0, 174.0))
			(_refs["autopilot"] as Object).call("set_flag", "fight", true)
		elif _f == 1960:
			(_refs["autopilot"] as Object).call("clear_all_on_manual_input")
			_game_cfg.call("set_hero", 1) # Witch arcane volley + dodge
			_survivor.call("trigger_action", "attack")
		elif _f == 2020:
			_press_moves(["move_left"])
			_survivor.call("trigger_action", "dodge")
		elif _f == 2070:
			_release_all_move()
		return false

	# 01:28 - 01:40 (2112..2399): Build Mode placement & removal (live single-cell AStar sync)
	if _f < 2400:
		_chapter = "Build & Remove"
		if _f == 2112:
			_release_all_move()
			_game_cfg.call("set_hero", 2)
			_snap_cam(Vector2(304.0, 182.0))
			_hud.call("set_build_mode", true)
			_world.call("set_build_preview_tile", Vector2i(22, 11))
			_world.call("_sync_build_confirm_pill")
		elif _f == 2180:
			_click_control_real(_hud.get_node_or_null("SafeArea/Root/BuildConfirmPill/HBox/PlaceBtn") as Control)
		elif _f == 2210:
			_verify["wall_placed"] = bool(_save_mgr.call("has_structure", Vector2i(22, 11)))
			_hud.call("select_mobile_category", "Remove")
			_world.call("set_build_preview_tile", Vector2i(22, 11))
			_world.call("_sync_build_confirm_pill")
		elif _f == 2280:
			_click_control_real(_hud.get_node_or_null("SafeArea/Root/BuildConfirmPill/HBox/PlaceBtn") as Control)
		elif _f == 2310:
			_verify["wall_removed"] = not bool(_save_mgr.call("has_structure", Vector2i(22, 11)))
			_click_control_real(_hud.get_node_or_null("SafeArea/Root/BuildCatStrip/CatHBox/DoneBuildBtn") as Control)
		return false

	# 01:40 - 01:50 (2400..2639): Homestead Cabin Interior
	if _f < 2640:
		_chapter = "Cabin Interior"
		if _f == 2400:
			_save_mgr.call("record_boss_defeat", "crimson_leviathan")
			_save_mgr.call("record_boss_defeat", "elder_treant")
			_hud.call("open_homestead_interior", 42)
		elif _f == 2595:
			_click_control_real(_hud.get_node_or_null("HomesteadInterior/Room/ExitDoorBtn") as Control)
		elif _f == 2620:
			_verify["cabin_exited"] = not (_hud.get_node("HomesteadInterior") as Control).visible
		return false

	# 01:50 - 02:00 (2640..2879): Dusk -> Night survival sanctuary
	_chapter = "Dusk -> Night"
	var u: float = clampf(float(_f - 2640) / 190.0, 0.0, 1.0)
	if _time_mgr != null:
		_time_mgr.call("jump_to", 1, lerpf(17.1, 22.8, u), false)
	if _f == 2710:
		var sw2: Node = _refs.get("swarm") as Node
		if sw2 != null:
			sw2.call("spawn_enemy", "shadow_wolf", Vector2(404.0, 174.0))
	elif _f == 2780:
		_survivor.call("trigger_action", "attack")
	elif _f == 2860:
		print("[AUDIT_V130] ", JSON.stringify(_verify))
	return false
