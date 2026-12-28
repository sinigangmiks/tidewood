extends CharacterBody2D

## Playable 4-Hero Controller for Tidewood v1.0.0:
##   - survivor  (Coastal Survivor: M0-06 HSV palette-swap + M0-20..M0-24 + M3-16)
##   - witch     (Starlight Witch: H0-01 5x8 + H0-07 VFX + H0-08 survival/flight + familiar)
##   - fox_spy   (White Fox Mercenary Spy: H0-02 5x8 + H0-04 VFX + H0-05/H0-06)
##   - red_panda (Red Panda Shinobi Assassin: H0-03 5x8 + H0-04 VFX + H0-05/H0-06)
## Supports 10-12 FPS fluid animations, signature hero skills, surface-aware footsteps,
## contextual micro-stamina arc, instant manual override, and M1-08 water travel.

signal action_triggered(action_name: String)
signal manual_input_detected
signal hero_skill_triggered(hero_id: String, start_pos: Vector2, aim_dir: Vector2)
signal hero_attack_vfx_requested(hero_id: String, start_pos: Vector2, aim_dir: Vector2)
signal dodge_triggered(start_pos: Vector2)

const MOVE_SPEED: float = 84.0
const LANTERN_TEX_PATH: String = "res://assets/runtime/textures/pointlight_lantern_warm.png"

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var lantern_light: PointLight2D = $PlayerLantern

var _facing: StringName = &"down"
var _aim_dir: Vector2 = Vector2(1.0, 0.0)
var _facing_lock_timer: float = 0.0
var _shader_mat: ShaderMaterial = null
var _submerge_mat: ShaderMaterial = null
var _wade_trail_timer: float = 0.0
var _wade_ripple_tex: Texture2D = null
var _hop_tween: Tween = null
var _water_mode: String = "none" # "none" | "wade" | "hover" | "swim" | "raft" | "rowboat" | "fish"
var _fishing_timer: float = 0.0
var _skill_anim_timer: float = 0.0
var _skill_cd: float = 0.0
var _dodge_timer: float = 0.0
var _dodge_cd: float = 0.0
var _invuln_timer: float = 0.0
var _gather_timer: float = 0.0
var _dodge_dir: Vector2 = Vector2.RIGHT
var _water_ripple: Sprite2D = null
var _water_bob_t: float = 0.0
var _step_timer: float = 0.0
var _stamina_show_timer: float = 0.0
var _autopilot_vec: Vector2 = Vector2.ZERO
var _active_hero_id: String = "survivor"

var _default_frames: SpriteFrames = null
var _outfit_frames: Dictionary = {}
var _maritime_frames: SpriteFrames = null
var _hero_frames: Dictionary = {} # hero_id -> SpriteFrames
var _witch_familiar: Sprite2D = null
var _familiar_t: float = 0.0
var speed_multiplier: float = 1.0
var current_surface: String = "grass"


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_build_all_frames()
	_setup_shader()
	_setup_lantern_texture()
	_setup_witch_familiar()
	GameConfig.customization_changed.connect(_apply_palette)
	GameConfig.outfit_changed.connect(_on_outfit_changed)
	GameConfig.hero_changed.connect(_on_hero_changed)
	_active_hero_id = GameConfig.get_active_hero_id()
	sprite.frame_changed.connect(_sync_foot_offset)
	sprite.animation_changed.connect(_sync_foot_offset)
	var sh: Sprite2D = get_node_or_null("Shadow") as Sprite2D
	if sh != null:
		sh.modulate = Color(1, 1, 1, 0.76)
		sh.scale = Vector2(1.08, 0.92)
	_water_ripple = Sprite2D.new()
	_water_ripple.name = "WaterRipple"
	var rip_p: String = "res://assets/art_sliced/vfx/m1_13/r0_c1.png"
	if ResourceLoader.exists(rip_p):
		_wade_ripple_tex = load(rip_p) as Texture2D
		_water_ripple.texture = _wade_ripple_tex
	_water_ripple.modulate = Color(0.86, 0.96, 1.0, 0.78)
	_water_ripple.scale = Vector2(0.76, 0.56)
	_water_ripple.position = Vector2(0, 1)
	_water_ripple.z_index = -1
	_water_ripple.visible = false
	add_child(_water_ripple)
	_apply_active_visual_mode()
	_sync_foot_offset()
	_update_lantern_light()


func _exit_tree() -> void:
	if sprite != null and sprite.frame_changed.is_connected(_sync_foot_offset):
		sprite.frame_changed.disconnect(_sync_foot_offset)
	if sprite != null and sprite.animation_changed.is_connected(_sync_foot_offset):
		sprite.animation_changed.disconnect(_sync_foot_offset)
	if GameConfig.customization_changed.is_connected(_apply_palette):
		GameConfig.customization_changed.disconnect(_apply_palette)
	if GameConfig.outfit_changed.is_connected(_on_outfit_changed):
		GameConfig.outfit_changed.disconnect(_on_outfit_changed)
	if GameConfig.hero_changed.is_connected(_on_hero_changed):
		GameConfig.hero_changed.disconnect(_on_hero_changed)


func _sync_foot_offset() -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	var anim: StringName = sprite.animation
	if not sprite.sprite_frames.has_animation(anim):
		return
	var fcount: int = sprite.sprite_frames.get_frame_count(anim)
	if fcount <= 0:
		return
	var fidx: int = clampi(sprite.frame, 0, fcount - 1)
	var tex: Texture2D = sprite.sprite_frames.get_frame_texture(anim, fidx)
	if tex != null:
		# Lock exact bottom-center foot line to node origin (y = 0) across ALL sheets
		sprite.offset = Vector2(0.0, -float(tex.get_height()) * 0.5)


func play_preview_anim(anim: StringName, frame_idx: int = -1) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	if sprite.sprite_frames.has_animation(anim):
		sprite.animation = anim
		if frame_idx >= 0:
			sprite.stop()
			sprite.frame = clampi(frame_idx, 0, maxi(0, sprite.sprite_frames.get_frame_count(anim) - 1))
		else:
			sprite.play(anim)
		_sync_foot_offset()


func get_hero_id() -> String:
	return _active_hero_id


func set_autopilot_vector(vec: Vector2) -> void:
	_autopilot_vec = vec


func get_water_mode() -> String:
	return _water_mode


func set_water_mode(mode: String) -> void:
	if mode == _water_mode:
		return
	if _water_mode == "fish" and _fishing_timer > 0.0:
		return
	_water_mode = mode
	_apply_active_visual_mode()


func play_fishing_cast(duration: float = 1.0) -> void:
	_water_mode = "fish"
	_fishing_timer = duration
	_apply_active_visual_mode()
	_play_if_needed(&"fish")


func play_gather_anim(is_stone: bool) -> void:
	_gather_timer = 0.42
	_play_if_needed(&"mine" if is_stone else &"chop")


func is_invulnerable() -> bool:
	return _invuln_timer > 0.0


func trigger_dodge() -> bool:
	if _dodge_cd > 0.0:
		return false
	_dodge_cd = 0.85
	_dodge_timer = 0.36
	_invuln_timer = 0.42
	_dodge_dir = _aim_dir.normalized() if _aim_dir.length_squared() > 0.01 else Vector2.RIGHT
	if absf(_dodge_dir.x) > 0.05:
		sprite.flip_h = _dodge_dir.x < 0.0
	SaveManager.player_stamina = maxf(0.0, SaveManager.player_stamina - 14.0)
	_stamina_show_timer = 1.4
	_play_if_needed(&"dive")
	AudioManager.play_sfx("dodge", -7.0, true)
	dodge_triggered.emit(global_position)
	queue_redraw()
	return true


func trigger_hero_skill() -> bool:
	if _skill_cd > 0.0:
		return false
	_skill_cd = 0.95
	_skill_anim_timer = 0.62
	SaveManager.player_stamina = maxf(0.0, SaveManager.player_stamina - 12.0)
	_stamina_show_timer = 1.6
	if absf(_aim_dir.x) > 0.05:
		sprite.flip_h = _aim_dir.x < 0.0
	_play_if_needed(&"skill")
	if _hop_tween != null and _hop_tween.is_valid():
		_hop_tween.kill()
	_hop_tween = create_tween()
	_hop_tween.tween_property(sprite, "scale", Vector2(1.16, 0.88), 0.08)
	_hop_tween.tween_property(sprite, "scale", Vector2.ONE, 0.14)
	match _active_hero_id:
		"witch":
			AudioManager.play_sfx("magic", -8.0, true)
		"fox_spy":
			AudioManager.play_sfx("bow", -7.0, true)
		"red_panda":
			AudioManager.play_sfx("dodge", -7.0, true)
		_:
			AudioManager.play_sfx("sword_1", -8.0, true)
	hero_skill_triggered.emit(_active_hero_id, global_position + Vector2(0, -14), _aim_dir)
	queue_redraw()
	return true


func _physics_process(delta: float) -> void:
	_skill_cd = maxf(0.0, _skill_cd - delta)
	_skill_anim_timer = maxf(0.0, _skill_anim_timer - delta)
	_dodge_cd = maxf(0.0, _dodge_cd - delta)
	_dodge_timer = maxf(0.0, _dodge_timer - delta)
	_invuln_timer = maxf(0.0, _invuln_timer - delta)
	_gather_timer = maxf(0.0, _gather_timer - delta)
	_stamina_show_timer = maxf(0.0, _stamina_show_timer - delta)
	_water_bob_t += delta * 5.0

	var in_w: bool = (_water_mode == "wade" or _water_mode == "hover" or _water_mode == "swim" or _water_mode == "raft" or _water_mode == "rowboat")
	_facing_lock_timer = maxf(0.0, _facing_lock_timer - delta)
	if _water_ripple != null:
		_water_ripple.visible = in_w
		if in_w:
			var is_hov: bool = (_water_mode == "hover")
			var rsc: float = (0.66 if is_hov else (0.58 if _water_mode == "wade" else 0.78)) + sin(_water_bob_t) * 0.14
			_water_ripple.scale = Vector2(rsc, rsc * 0.70)
			_water_ripple.modulate = Color(0.68, 0.94, 1.0, 0.56 + sin(_water_bob_t) * 0.18) if is_hov else Color(0.86, 0.96, 1.0, 0.64 + sin(_water_bob_t) * 0.18)
	# Subtle 2.5D vertical sink + 32% water submersion mask + fading pixel ripple trail when wading!
	var sub_ratio: float = 0.32 if _water_mode == "wade" else 0.0
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("submerge_ratio", sub_ratio)
	if _submerge_mat != null:
		_submerge_mat.set_shader_parameter("submerge_ratio", sub_ratio)
	if _water_mode == "hover":
		sprite.position.y = -3.0 + sin(_water_bob_t * 0.9) * 2.0
	elif _water_mode == "wade":
		sprite.position.y = 3.0 + sin(_water_bob_t * 1.15) * 1.1
		if velocity.length_squared() > 25.0:
			_wade_trail_timer -= delta
			if _wade_trail_timer <= 0.0:
				_wade_trail_timer = 0.22
				_spawn_wade_ripple_trail()
	else:
		sprite.position.y = 0.0
		_wade_trail_timer = 0.0
	var sh_node: Sprite2D = get_node_or_null("Shadow") as Sprite2D
	if sh_node != null:
		sh_node.visible = (not in_w) or (_water_mode == "hover")
		sh_node.modulate.a = 0.34 if _water_mode == "hover" else 0.76

	if SaveManager.player_stamina < 100.0 and _skill_anim_timer <= 0.0 and _dodge_timer <= 0.0:
		SaveManager.player_stamina = minf(100.0, SaveManager.player_stamina + 16.0 * delta)
	if _stamina_show_timer > 0.0 or SaveManager.player_stamina < 99.0:
		queue_redraw()

	if _witch_familiar != null:
		_witch_familiar.visible = (_active_hero_id == "witch")
		if _witch_familiar.visible:
			_familiar_t += delta * 2.8
			_witch_familiar.position = Vector2(cos(_familiar_t) * 18.0, -24.0 + sin(_familiar_t * 2.0) * 4.0)

	if _fishing_timer > 0.0:
		_fishing_timer -= delta
		velocity = Vector2.ZERO
		move_and_slide()
		if _fishing_timer <= 0.0:
			_water_mode = "none"
			_apply_active_visual_mode()
		_update_lantern_light()
		return

	if _dodge_timer > 0.0:
		velocity = _dodge_dir * (MOVE_SPEED * 2.1)
		move_and_slide()
		_update_lantern_light()
		return

	var manual_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var move_vec: Vector2 = manual_vec
	if manual_vec.length_squared() > 0.02:
		manual_input_detected.emit()
	elif _autopilot_vec.length_squared() > 0.02:
		move_vec = _autopilot_vec

	var hero_mult: float = float(GameConfig.get_active_hero().get("speed_mult", 1.0))
	var terrain_mult: float = 0.78 if _water_mode == "wade" else (0.72 if _water_mode == "swim" else (1.14 if _water_mode == "rowboat" else (0.98 if _water_mode == "raft" else (1.04 if _water_mode == "hover" else 1.0))))
	if _active_hero_id == "witch" and _water_mode == "none":
		terrain_mult = 1.04
	velocity = move_vec * (MOVE_SPEED * speed_multiplier * hero_mult * terrain_mult)
	move_and_slide()

	if move_vec.length_squared() > 0.01:
		_aim_dir = move_vec.normalized()
		_step_timer += delta
		var step_interval: float = 0.30 if hero_mult > 1.05 else 0.35
		if _active_hero_id != "witch" and _step_timer >= step_interval:
			_step_timer = 0.0
			var surf: String = "water" if (_water_mode == "swim" or _water_mode == "wade") else current_surface
			if _water_mode != "raft" and _water_mode != "rowboat" and _water_mode != "hover":
				AudioManager.play_footstep(surf)
			elif _water_mode == "raft" or _water_mode == "rowboat":
				AudioManager.play_sfx("oar_dip", -16.0, true)

		if _skill_anim_timer <= 0.0 and _gather_timer <= 0.0:
			if _water_mode == "swim":
				if absf(move_vec.x) > 0.22 and _facing_lock_timer <= 0.0:
					sprite.flip_h = move_vec.x < 0.0
					_facing_lock_timer = 0.08
				_play_if_needed(&"swim")
			elif _water_mode == "raft":
				if absf(move_vec.x) > 0.22 and _facing_lock_timer <= 0.0:
					sprite.flip_h = move_vec.x < 0.0
					_facing_lock_timer = 0.08
				_play_if_needed(&"raft")
			elif _water_mode == "rowboat":
				if move_vec.y < -0.42 and absf(move_vec.y) > absf(move_vec.x):
					sprite.flip_h = false
					_play_if_needed(&"rowboat_north")
				else:
					if absf(move_vec.x) > 0.22 and _facing_lock_timer <= 0.0:
						sprite.flip_h = move_vec.x < 0.0
						_facing_lock_timer = 0.08
					_play_if_needed(&"rowboat_side")
			else:
				# Land, wading & Witch broom hover: clean 4-way hysteresis so sprites NEVER flicker on diagonals!
				if absf(move_vec.x) > 0.24:
					var want_left: bool = (move_vec.x < 0.0)
					var want_face: StringName = &"left" if want_left else &"right"
					if want_face != _facing and _facing_lock_timer <= 0.0:
						_facing = want_face
						sprite.flip_h = want_left
						_facing_lock_timer = 0.09
					_play_if_needed(&"walk_right")
				elif move_vec.y < -0.18:
					_facing = &"up"
					sprite.flip_h = false
					_play_if_needed(&"walk_up")
				elif move_vec.y > 0.18:
					_facing = &"down"
					sprite.flip_h = false
					_play_if_needed(&"walk_down")
	else:
		_step_timer = 0.0
		if _skill_anim_timer <= 0.0 and _gather_timer <= 0.0:
			if _water_mode == "none" or _water_mode == "wade" or _water_mode == "hover":
				if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"idle"):
					_play_if_needed(&"idle")
				else:
					sprite.stop()
					sprite.frame = 0
			elif _water_mode == "swim":
				sprite.pause()
				sprite.frame = 0
			else:
				sprite.pause()

	_update_lantern_light()


func _draw() -> void:
	# Subtle contextual micro-stamina arc near character feet only while spending/recovering
	if _stamina_show_timer <= 0.0 and SaveManager.player_stamina >= 99.0:
		return
	var frac: float = clampf(SaveManager.player_stamina / 100.0, 0.0, 1.0)
	var center := Vector2(14.0, -18.0)
	draw_arc(center, 5.5, -PI * 0.5, PI * 1.5, 16, Color(0.08, 0.1, 0.14, 0.6), 2.2)
	var col: Color = Color("#6CE5B8") if frac > 0.35 else Color("#F2A84B")
	draw_arc(center, 5.5, -PI * 0.5, -PI * 0.5 + TAU * frac, 16, col, 1.4)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("action_attack"):
		trigger_action("attack")
	elif event.is_action_pressed("action_interact"):
		trigger_action("interact")
	elif event.is_action_pressed("action_build"):
		trigger_action("build")
	elif event.is_action_pressed("action_rest"):
		trigger_action("rest")
	elif event.is_action_pressed("toggle_inventory"):
		trigger_action("inventory")
	elif event.is_action_pressed("toggle_map"):
		trigger_action("map")


func trigger_action(action_name: String) -> void:
	if action_name == "attack":
		# Play FULL fighting animation without early cutoff & always emit directional VFX!
		_skill_anim_timer = 0.56
		if absf(_aim_dir.x) > 0.05:
			sprite.flip_h = _aim_dir.x < 0.0
		_play_if_needed(&"attack")
		SaveManager.player_stamina = maxf(0.0, SaveManager.player_stamina - 4.0)
		_stamina_show_timer = 1.2
		hero_attack_vfx_requested.emit(_active_hero_id, global_position + Vector2(0, -14), _aim_dir)
		queue_redraw()
	elif action_name == "dodge":
		trigger_dodge()
		return
	if _hop_tween != null and _hop_tween.is_valid():
		_hop_tween.kill()
	_hop_tween = create_tween()
	_hop_tween.tween_property(sprite, "scale", Vector2(1.12, 0.9), 0.07)
	_hop_tween.tween_property(sprite, "scale", Vector2(0.96, 1.08), 0.08)
	_hop_tween.tween_property(sprite, "scale", Vector2.ONE, 0.08)
	action_triggered.emit(action_name)


func get_facing() -> StringName:
	return _facing


func get_aim_dir() -> Vector2:
	return _aim_dir


func _play_if_needed(anim: StringName) -> void:
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(anim):
		if sprite.animation != anim or not sprite.is_playing():
			sprite.play(anim)


func _on_outfit_changed(_idx: int) -> void:
	_apply_active_visual_mode()


func _on_hero_changed(_idx: int) -> void:
	_active_hero_id = GameConfig.get_active_hero_id()
	_apply_active_visual_mode()


func _apply_active_visual_mode() -> void:
	# Only swap Survivor into M1-08 maritime frames for DEEP water (swim/raft/rowboat) or fishing — NOT dry land or shallow wading!
	if (_water_mode == "swim" or _water_mode == "raft" or _water_mode == "rowboat" or _water_mode == "fish") and _maritime_frames != null and _active_hero_id == "survivor":
		sprite.sprite_frames = _maritime_frames
		sprite.material = null
		sprite.offset = Vector2(0, -18)
		match _water_mode:
			"swim":
				_play_if_needed(&"swim")
			"raft":
				_play_if_needed(&"raft")
			"rowboat":
				_play_if_needed(&"rowboat_side")
			"fish":
				_play_if_needed(&"fish")
		return

	if _active_hero_id != "survivor" and _hero_frames.has(_active_hero_id):
		sprite.sprite_frames = _hero_frames[_active_hero_id] as SpriteFrames
		sprite.material = _submerge_mat if _water_mode == "wade" else null
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if _water_mode == "swim":
			_play_if_needed(&"swim")
		elif _water_mode == "raft":
			_play_if_needed(&"raft")
		elif _water_mode == "rowboat":
			_play_if_needed(&"rowboat_side")
		elif _water_mode == "fish":
			_play_if_needed(&"fish")
		else:
			# "none", "wade", "hover" keep natural hero sprites (Witch hovers cleanly on broom!)
			_play_if_needed(&"idle")
		_sync_foot_offset()
		return

	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var oi: int = GameConfig.active_outfit_index
	if oi >= 0 and _outfit_frames.has(oi):
		sprite.sprite_frames = _outfit_frames[oi] as SpriteFrames
		sprite.material = null
		_play_if_needed(&"walk_down")
		sprite.stop()
		sprite.frame = 0
		_sync_foot_offset()
	else:
		sprite.sprite_frames = _default_frames
		sprite.material = _shader_mat
		_apply_palette()
		_play_if_needed(&"walk_down")
		sprite.stop()
		sprite.frame = 0
		_sync_foot_offset()


func _build_all_frames() -> void:
	# 1. Default customizable Coastal Survivor (M0-06 + M0-20/M0-21 attack/sprint)
	_default_frames = SpriteFrames.new()
	for entry in [[&"walk_down", 0], [&"walk_up", 1], [&"walk_right", 2]]:
		var aname: StringName = entry[0] as StringName
		var ri: int = int(entry[1])
		_default_frames.add_animation(aname)
		_default_frames.set_animation_speed(aname, 8.0)
		_default_frames.set_animation_loop(aname, true)
		for ci in range(4):
			var tex: Texture2D = load("res://assets/art_sliced/characters/m0_06/r%d_c%d.png" % [ri, ci]) as Texture2D
			if tex != null:
				_default_frames.add_frame(aname, tex)
	_add_grid_seq(_default_frames, &"attack", "m0_21", 0, 6, 12.0, false)
	_add_grid_seq(_default_frames, &"sprint", "m0_20", 0, 6, 12.0, true)
	_add_grid_seq(_default_frames, &"dive", "m0_22", 0, 6, 14.0, false)
	_add_grid_seq(_default_frames, &"skill", "m0_24", 0, 6, 12.0, false)

	# 2. Unlockable M0-18 + M0-19 Outfits (0..3)
	for oi in range(4):
		var f := SpriteFrames.new()
		f.add_animation(&"walk_down")
		f.set_animation_speed(&"walk_down", 7.0)
		f.set_animation_loop(&"walk_down", true)
		for p in ["res://assets/art_sliced/characters/m0_18/r%d_c0.png" % oi, "res://assets/art_sliced/characters/m0_19/r%d_c0.png" % oi, "res://assets/art_sliced/characters/m0_18/r%d_c0.png" % oi, "res://assets/art_sliced/characters/m0_19/r%d_c1.png" % oi]:
			var t: Texture2D = load(p) as Texture2D
			if t != null:
				f.add_frame(&"walk_down", t)
		f.add_animation(&"walk_up")
		f.set_animation_speed(&"walk_up", 6.0)
		f.set_animation_loop(&"walk_up", true)
		var tu: Texture2D = load("res://assets/art_sliced/characters/m0_18/r%d_c1.png" % oi) as Texture2D
		if tu != null:
			f.add_frame(&"walk_up", tu)
		f.add_animation(&"walk_right")
		f.set_animation_speed(&"walk_right", 7.0)
		f.set_animation_loop(&"walk_right", true)
		for p in ["res://assets/art_sliced/characters/m0_19/r%d_c2.png" % oi, "res://assets/art_sliced/characters/m0_18/r%d_c3.png" % oi, "res://assets/art_sliced/characters/m0_19/r%d_c3.png" % oi]:
			var tr: Texture2D = load(p) as Texture2D
			if tr != null:
				f.add_frame(&"walk_right", tr)
		_outfit_frames[oi] = f

	# 3. Maritime & Fishing (redone v2 M1-08)
	_maritime_frames = SpriteFrames.new()
	for entry in [[&"swim", 0, [0, 1, 2, 3], 6.5], [&"raft", 1, [0, 1, 2, 3], 6.0], [&"rowboat_side", 2, [0, 1, 3], 6.0], [&"rowboat_north", 2, [2], 3.0], [&"fish", 3, [0, 1, 2, 3], 4.5]]:
		var aname: StringName = entry[0] as StringName
		var ri: int = int(entry[1])
		var cols: Array = entry[2] as Array
		_maritime_frames.add_animation(aname)
		_maritime_frames.set_animation_speed(aname, float(entry[3]))
		_maritime_frames.set_animation_loop(aname, aname != &"fish")
		for ci in cols:
			var t: Texture2D = load("res://assets/art_sliced/characters/m1_08/r%d_c%d.png" % [ri, int(ci)]) as Texture2D
			if t != null:
				_maritime_frames.add_frame(aname, t)

	# 4. Starlight Witch (H0-01 5x8 + H0-08 survival, raft/water & 4-dir flight)
	var wf := SpriteFrames.new()
	_add_grid_seq(wf, &"idle", "h0_01", 0, 8, 10.0, true)
	_add_grid_seq(wf, &"walk_right", "h0_01", 1, 8, 12.0, true)
	_add_grid_seq(wf, &"walk_down", "h0_08", 3, 2, 6.0, true)
	_add_grid_seq(wf, &"walk_up", "h0_08", 3, 2, 6.0, true, 2)
	_add_grid_seq(wf, &"attack", "h0_01", 2, 8, 12.0, false)
	_add_grid_seq(wf, &"dive", "h0_01", 3, 8, 14.0, false)
	_add_grid_seq(wf, &"skill", "h0_01", 4, 8, 12.0, false)
	_add_grid_seq(wf, &"chop", "h0_08", 0, 1, 3.0, false, 0)
	_add_grid_seq(wf, &"mine", "h0_08", 0, 1, 3.0, false, 1)
	_add_grid_seq(wf, &"fish", "h0_08", 0, 1, 3.0, false, 3)
	_add_grid_seq(wf, &"swim", "h0_08", 1, 1, 3.0, true, 2)
	_add_grid_seq(wf, &"raft", "h0_08", 1, 1, 3.0, true, 2)
	_add_grid_seq(wf, &"rowboat_side", "h0_08", 1, 1, 3.0, true, 2)
	_add_grid_seq(wf, &"rowboat_north", "h0_08", 2, 1, 3.0, true, 2)
	_hero_frames["witch"] = wf

	# 5. White Fox Mercenary Spy (H0-02 5x8 + H0-06 N/S walks + H0-05 water/gather)
	var ff := SpriteFrames.new()
	_add_grid_seq(ff, &"idle", "h0_02", 0, 8, 10.0, true)
	_add_grid_seq(ff, &"walk_right", "h0_02", 1, 8, 12.0, true)
	_add_grid_seq(ff, &"walk_down", "h0_06", 0, 4, 10.0, true)
	_add_grid_seq(ff, &"walk_up", "h0_06", 1, 4, 10.0, true)
	_add_grid_seq(ff, &"attack", "h0_02", 2, 8, 12.0, false)
	_add_grid_seq(ff, &"dive", "h0_02", 3, 8, 14.0, false)
	_add_grid_seq(ff, &"skill", "h0_02", 4, 8, 12.0, false)
	_add_grid_seq(ff, &"chop", "h0_05", 0, 1, 3.0, false, 0)
	_add_grid_seq(ff, &"mine", "h0_05", 0, 1, 3.0, false, 1)
	_add_grid_seq(ff, &"fish", "h0_05", 0, 1, 3.0, false, 3)
	_add_grid_seq(ff, &"swim", "h0_05", 1, 1, 3.0, true, 2)
	_add_grid_seq(ff, &"raft", "h0_05", 1, 1, 3.0, true, 2)
	_add_grid_seq(ff, &"rowboat_side", "h0_05", 1, 1, 3.0, true, 2)
	_add_grid_seq(ff, &"rowboat_north", "h0_05", 1, 1, 3.0, true, 2)
	_hero_frames["fox_spy"] = ff

	# 6. Red Panda Shinobi Assassin (H0-03 5x8 + H0-06 N/S walks + H0-05 water/gather)
	var rf := SpriteFrames.new()
	_add_grid_seq(rf, &"idle", "h0_03", 0, 8, 10.0, true)
	_add_grid_seq(rf, &"walk_right", "h0_03", 1, 8, 12.0, true)
	_add_grid_seq(rf, &"walk_down", "h0_06", 2, 4, 10.0, true)
	_add_grid_seq(rf, &"walk_up", "h0_06", 3, 4, 10.0, true)
	_add_grid_seq(rf, &"attack", "h0_03", 2, 8, 12.0, false)
	_add_grid_seq(rf, &"dive", "h0_03", 3, 8, 14.0, false)
	_add_grid_seq(rf, &"skill", "h0_03", 4, 8, 12.0, false)
	_add_grid_seq(rf, &"chop", "h0_05", 2, 1, 3.0, false, 0)
	_add_grid_seq(rf, &"mine", "h0_05", 2, 1, 3.0, false, 1)
	_add_grid_seq(rf, &"fish", "h0_05", 2, 1, 3.0, false, 3)
	_add_grid_seq(rf, &"swim", "h0_05", 3, 1, 3.0, true, 2)
	_add_grid_seq(rf, &"raft", "h0_05", 3, 1, 3.0, true, 2)
	_add_grid_seq(rf, &"rowboat_side", "h0_05", 3, 1, 3.0, true, 2)
	_add_grid_seq(rf, &"rowboat_north", "h0_05", 3, 1, 3.0, true, 2)
	_hero_frames["red_panda"] = rf


func _add_grid_seq(f: SpriteFrames, anim: StringName, sheet_dir: String, row: int, count: int, fps: float, loop_flag: bool, start_col: int = 0) -> void:
	f.add_animation(anim)
	f.set_animation_speed(anim, fps)
	f.set_animation_loop(anim, loop_flag)
	for i in range(count):
		var p: String = "res://assets/art_sliced/characters/%s/r%d_c%d.png" % [sheet_dir, row, start_col + i]
		if ResourceLoader.exists(p):
			var t: Texture2D = load(p) as Texture2D
			if t != null:
				f.add_frame(anim, t)


func _setup_witch_familiar() -> void:
	_witch_familiar = Sprite2D.new()
	_witch_familiar.name = "WitchFamiliar"
	var p: String = "res://assets/art_sliced/vfx/h0_07/r1_c2.png"
	if ResourceLoader.exists(p):
		_witch_familiar.texture = load(p) as Texture2D
	_witch_familiar.scale = Vector2(0.55, 0.55)
	_witch_familiar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_witch_familiar.visible = false
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_witch_familiar.material = mat
	add_child(_witch_familiar)


func _setup_shader() -> void:
	var shader: Shader = load("res://shaders/survivor_palette_swap.gdshader") as Shader
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = shader
	var sub_sh: Shader = load("res://shaders/water_submersion.gdshader") as Shader
	_submerge_mat = ShaderMaterial.new()
	_submerge_mat.shader = sub_sh
	_submerge_mat.set_shader_parameter("submerge_ratio", 0.0)


func _spawn_wade_ripple_trail() -> void:
	if _wade_ripple_tex == null or get_parent() == null:
		return
	var r := Sprite2D.new()
	r.texture = _wade_ripple_tex
	r.global_position = global_position + Vector2(0, 1)
	r.scale = Vector2(0.42, 0.30)
	r.modulate = Color(0.88, 0.97, 1.0, 0.62)
	r.z_index = -1
	get_parent().add_child(r)
	var tw: Tween = r.create_tween()
	tw.tween_property(r, "scale", Vector2(0.95, 0.65), 0.55)
	tw.parallel().tween_property(r, "modulate:a", 0.0, 0.55)
	tw.tween_callback(r.queue_free)


func _apply_palette() -> void:
	if _shader_mat != null:
		GameConfig.apply_survivor_shader(_shader_mat)


func _setup_lantern_texture() -> void:
	if ResourceLoader.exists(LANTERN_TEX_PATH):
		lantern_light.texture = load(LANTERN_TEX_PATH) as Texture2D
		lantern_light.color = Color("#FFE0B5")
		return
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([Color(1, 0.92, 0.78, 1.0), Color(0.95, 0.78, 0.58, 0.25), Color(0.88, 0.64, 0.42, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 160
	tex.height = 160
	lantern_light.texture = tex
	lantern_light.color = Color("#FFE0B5")


func _update_lantern_light() -> void:
	var want_energy: float = TimeManager.get_player_lantern_energy()
	if SaveManager.get_item_count("storm_lantern") > 0 and want_energy > 0.01:
		want_energy = minf(0.55, want_energy * 1.25)
	lantern_light.energy = want_energy
	lantern_light.visible = want_energy > 0.01
