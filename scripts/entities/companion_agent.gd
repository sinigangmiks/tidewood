class_name CompanionAgent
extends Node2D

## Adult coastal companion AI for Ollie (cat), Fenn (heterochromia cat),
## Chubby (floppy-eared dog), and Forest Wisp (unshaded spirit, zero extra PointLight2D).
## Uses M4-02, redone v2 M4-05, redone v2 M4-06, and ADD-05 overhead emote bubbles.

signal chore_deposited(companion_id: String, item_id: String, qty: int)
signal threat_alerted(companion_id: String, enemy_pos: Vector2)
signal healed_player(amount: float)

enum State { IDLE, FOLLOW, CHORE_FETCH, CHORE_DEPOSIT, ALERT, PLAY, NAP, HEAL }

const EMOTE_HEART: String = "res://assets/art_sliced/ui/add_05/r1_c0.png"
const EMOTE_ALERT: String = "res://assets/art_sliced/ui/add_05/r1_c1.png"
const EMOTE_ZZZ: String = "res://assets/art_sliced/ui/add_05/r1_c2.png"
const EMOTE_PLAY: String = "res://assets/art_sliced/ui/add_05/r1_c3.png"

var companion_id: String = "ollie"
var display_name: String = "Ollie"
var state: State = State.IDLE
var home_pos: Vector2 = Vector2(320, 152)

var _spr: AnimatedSprite2D = null
var _shadow: Sprite2D = null
var _emote: Sprite2D = null
var _state_timer: float = 0.0
var _emote_timer: float = 0.0
var _target_pos: Vector2 = Vector2.ZERO
var _carrying_item: String = ""
var _carrying_qty: int = 0
var _heal_cd: float = 5.0
var _bob_t: float = 0.0
var _play_partner: Node2D = null
var _rng := RandomNumberGenerator.new()


func setup(cid: String, start_pos: Vector2, camp_home: Vector2, seed_offset: int = 0) -> void:
	companion_id = cid
	home_pos = camp_home
	position = start_pos
	_rng.seed = 4082026 + cid.hash() + seed_offset

	match companion_id:
		"ollie":
			display_name = "Ollie"
		"fenn":
			display_name = "Fenn"
		"chubby":
			display_name = "Chubby"
		"wisp":
			display_name = "Wisp"

	_shadow = Sprite2D.new()
	_shadow.texture = load("res://assets/art_sliced/vfx/m0_07/shadow_sm.png") as Texture2D
	_shadow.modulate = Color(1, 1, 1, 0.45 if companion_id != "wisp" else 0.22)
	_shadow.scale = Vector2(0.85, 0.72)
	_shadow.z_index = -1
	add_child(_shadow)

	_spr = AnimatedSprite2D.new()
	_spr.sprite_frames = _build_frames(companion_id)
	_spr.offset = Vector2(0, -14 if companion_id != "wisp" else -16)
	_spr.scale = Vector2(0.86, 0.86) if companion_id == "chubby" else Vector2(0.82, 0.82)
	if companion_id == "wisp":
		var mat := CanvasItemMaterial.new()
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_spr.material = mat
	add_child(_spr)
	_spr.play(&"idle")

	_emote = Sprite2D.new()
	_emote.position = Vector2(0, -30)
	_emote.scale = Vector2(0.32, 0.32)
	_emote.z_index = 6
	var e_mat := CanvasItemMaterial.new()
	e_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_emote.material = e_mat
	_emote.visible = false
	add_child(_emote)

	_state_timer = _rng.randf_range(1.6, 3.8)


func get_state_label() -> String:
	match state:
		State.CHORE_FETCH:
			return "Foraging" if companion_id == "fenn" else ("Hauling" if companion_id == "chubby" else ("Scouting" if companion_id == "wisp" else "Fetching"))
		State.CHORE_DEPOSIT:
			return "Storing"
		State.ALERT:
			return "Alert!"
		State.PLAY:
			return "Playing"
		State.NAP:
			return "Napping"
		State.HEAL:
			return "Healing"
		State.FOLLOW:
			return "Following"
		_:
			return "Camp"


func set_play_partner(partner: Node2D) -> void:
	_play_partner = partner


func force_chore_demo(target_world_pos: Vector2, emote_path: String = "") -> void:
	state = State.CHORE_FETCH
	_target_pos = target_world_pos
	_state_timer = 5.0
	_play_chore_anim()
	if not emote_path.is_empty():
		show_emote(emote_path, 4.0)


func show_emote(tex_path: String, duration: float = 2.6) -> void:
	if _emote == null:
		return
	_emote.texture = load(tex_path) as Texture2D
	_emote.visible = true
	_emote_timer = duration


func execute_deposit_into_camp(camp_tile: Vector2i = ChunkManager.CAMP_HEARTH_TILE) -> bool:
	if _carrying_item.is_empty() or _carrying_qty <= 0:
		_pick_chore_cargo()
	var item_id: String = _carrying_item
	var qty: int = _carrying_qty
	# Deposit directly into nearest camp Storage Chest if one exists; otherwise player backpack
	var deposited_to_chest: bool = false
	for k_var in SaveManager.placed_structures.keys():
		var st: Dictionary = SaveManager.placed_structures[k_var] as Dictionary
		if str(st.get("id", "")) == "chest":
			var ct: Vector2i = SaveManager.parse_tile_key(str(k_var))
			if ct.distance_to(camp_tile) <= 14.0:
				deposited_to_chest = SaveManager.add_item_to_chest(ct, item_id, qty)
				if deposited_to_chest:
					break
	if not deposited_to_chest:
		SaveManager.add_item(item_id, qty)
	chore_deposited.emit(companion_id, item_id, qty)
	_carrying_item = ""
	_carrying_qty = 0
	return true


func step_companion(delta: float, player_pos: Vector2, swarm: SwarmManager, is_night: bool) -> void:
	_bob_t += delta * 3.8
	_heal_cd = maxf(0.0, _heal_cd - delta)
	if companion_id == "wisp":
		_spr.position.y = sin(_bob_t) * 2.5

	if _emote_timer > 0.0:
		_emote_timer -= delta
		if _emote_timer <= 0.0 and _emote != null:
			_emote.visible = false

	# 1. Alert check for Fenn (hiss) & Chubby (guard bark) when nocturnal enemies draw close
	if (companion_id == "fenn" or companion_id == "chubby") and swarm != null:
		var near_id: int = swarm.spatial_hash.find_nearest(position, 92.0)
		if near_id >= 0:
			var e_pos: Vector2 = swarm.spatial_hash.get_position_of(near_id)
			if state != State.ALERT:
				state = State.ALERT
				_state_timer = 1.8
				show_emote(EMOTE_ALERT, 1.8)
				_spr.play(&"alert")
				threat_alerted.emit(companion_id, e_pos)
			_spr.flip_h = e_pos.x < position.x
			return

	# 2. Forest Wisp emerald healing pulse if survivor HP < 85
	if companion_id == "wisp" and SaveManager.player_hp < 85.0 and _heal_cd <= 0.0 and position.distance_to(player_pos) <= 96.0:
		_heal_cd = 6.5
		state = State.HEAL
		_state_timer = 1.4
		SaveManager.player_hp = clampf(SaveManager.player_hp + 6.0, 0.0, 100.0)
		_spr.play(&"heal")
		show_emote(EMOTE_HEART, 1.6)
		healed_player.emit(6.0)
		return

	# 3. Follow player if they wander far from camp (>110px)
	var dist_player: float = position.distance_to(player_pos)
	if dist_player > 120.0 and state != State.FOLLOW:
		state = State.FOLLOW
		_state_timer = 2.5

	_state_timer -= delta
	match state:
		State.FOLLOW:
			var offset := Vector2(-22 if companion_id == "ollie" else (22 if companion_id == "fenn" else -12), 14 if companion_id == "chubby" else -8)
			var dest: Vector2 = player_pos + offset
			_move_toward(dest, 78.0 if companion_id != "wisp" else 92.0, delta)
			_play_if_needed(&"walk")
			if position.distance_to(dest) < 16.0:
				state = State.IDLE
				_state_timer = 2.4
				_spr.play(&"idle")
		State.CHORE_FETCH:
			_move_toward(_target_pos, 46.0 if companion_id != "wisp" else 56.0, delta)
			_play_chore_anim()
			if position.distance_to(_target_pos) < 10.0 or _state_timer <= 0.0:
				_pick_chore_cargo()
				state = State.CHORE_DEPOSIT
				_target_pos = _find_chest_or_home()
				_state_timer = 4.5
		State.CHORE_DEPOSIT:
			_move_toward(_target_pos, 48.0 if companion_id != "wisp" else 58.0, delta)
			_play_if_needed(&"deposit")
			if position.distance_to(_target_pos) < 16.0 or _state_timer <= 0.0:
				execute_deposit_into_camp()
				state = State.IDLE
				_state_timer = _rng.randf_range(2.8, 4.5)
				_spr.play(&"idle")
				show_emote(EMOTE_HEART, 1.5)
		State.NAP:
			_play_if_needed(&"nap")
			if _state_timer <= 0.0:
				state = State.IDLE
				_state_timer = 2.5
		State.PLAY:
			if _play_partner != null and is_instance_valid(_play_partner):
				_move_toward(_play_partner.position + Vector2(14, 0), 40.0, delta)
			_play_if_needed(&"play")
			if _state_timer <= 0.0:
				state = State.IDLE
				_state_timer = 3.0
		State.HEAL, State.ALERT:
			if _state_timer <= 0.0:
				state = State.IDLE
				_state_timer = 2.2
				_spr.play(&"idle")
		_:
			_play_if_needed(&"idle")
			if _state_timer <= 0.0:
				_choose_next_camp_activity(is_night)


func _choose_next_camp_activity(is_night: bool) -> void:
	if is_night and _rng.randf() < 0.35:
		state = State.NAP
		_state_timer = _rng.randf_range(3.5, 5.5)
		show_emote(EMOTE_ZZZ, 2.8)
		return
	var roll: float = _rng.randf()
	if roll < 0.58:
		state = State.CHORE_FETCH
		var angle: float = _rng.randf_range(0.0, TAU)
		var rad: float = _rng.randf_range(26.0, 56.0)
		_target_pos = home_pos + Vector2(cos(angle) * rad, sin(angle) * rad * 0.6)
		_state_timer = 3.8
	elif roll < 0.78 and companion_id != "wisp":
		state = State.PLAY
		_state_timer = 2.8
		show_emote(EMOTE_PLAY, 2.2)
	else:
		state = State.NAP
		_state_timer = 3.0
		show_emote(EMOTE_ZZZ, 2.2)


func _pick_chore_cargo() -> void:
	match companion_id:
		"ollie":
			if _rng.randf() < 0.45:
				_carrying_item = "raw_fish"
				_carrying_qty = 1
			else:
				_carrying_item = "driftwood"
				_carrying_qty = 1
		"fenn":
			_carrying_item = "berries"
			_carrying_qty = 1
		"chubby":
			_carrying_item = "redwood_log"
			_carrying_qty = 1
		"wisp":
			_carrying_item = "sea_crystal" if _rng.randf() < 0.2 else "driftwood"
			_carrying_qty = 1


func _find_chest_or_home() -> Vector2:
	for k_var in SaveManager.placed_structures.keys():
		var st: Dictionary = SaveManager.placed_structures[k_var] as Dictionary
		if str(st.get("id", "")) == "chest":
			var ct: Vector2i = SaveManager.parse_tile_key(str(k_var))
			return Vector2(float(ct.x * 16 + 8), float(ct.y * 16 + 10))
	return home_pos + Vector2(-18, 12)


func _play_chore_anim() -> void:
	_play_if_needed(&"chore")


func _move_toward(target: Vector2, speed: float, delta: float) -> void:
	var dir: Vector2 = target - position
	if dir.length_squared() < 2.0:
		return
	if absf(dir.x) > 0.5:
		_spr.flip_h = dir.x < 0.0
	position = position.move_toward(target, speed * delta)


func _play_if_needed(anim: StringName) -> void:
	if _spr != null and _spr.sprite_frames != null and _spr.sprite_frames.has_animation(anim):
		if _spr.animation != anim or not _spr.is_playing():
			_spr.play(anim)


func _add_seq(f: SpriteFrames, anim: StringName, paths: Array[String], fps: float = 4.0) -> void:
	f.add_animation(anim)
	f.set_animation_loop(anim, true)
	f.set_animation_speed(anim, fps)
	for p in paths:
		var tx: Texture2D = load(p) as Texture2D
		if tx != null:
			f.add_frame(anim, tx)


func _build_frames(cid: String) -> SpriteFrames:
	var f := SpriteFrames.new()
	match cid:
		"ollie":
			_add_seq(f, &"idle", ["res://assets/art_sliced/characters/m4_02/r0_c0.png", "res://assets/art_sliced/characters/m4_02/r0_c9.png"], 1.5)
			_add_seq(f, &"walk", ["res://assets/art_sliced/characters/m4_02/r0_c1.png", "res://assets/art_sliced/characters/m4_02/r0_c2.png", "res://assets/art_sliced/characters/m4_02/r0_c3.png", "res://assets/art_sliced/characters/m4_02/r0_c4.png"], 6.0)
			_add_seq(f, &"chore", ["res://assets/art_sliced/characters/m4_06/r0_c0.png", "res://assets/art_sliced/characters/m4_06/r0_c1.png"], 3.0)
			_add_seq(f, &"fish", ["res://assets/art_sliced/characters/m4_05/r0_c0.png", "res://assets/art_sliced/characters/m4_05/r0_c1.png", "res://assets/art_sliced/characters/m4_05/r0_c2.png", "res://assets/art_sliced/characters/m4_05/r0_c3.png"], 2.8)
			_add_seq(f, &"deposit", ["res://assets/art_sliced/characters/m4_06/r0_c1.png", "res://assets/art_sliced/characters/m4_06/r0_c2.png"], 2.5)
			_add_seq(f, &"nap", ["res://assets/art_sliced/characters/m4_06/r0_c3.png"], 1.0)
			_add_seq(f, &"play", ["res://assets/art_sliced/characters/m4_02/r0_c6.png", "res://assets/art_sliced/characters/m4_02/r0_c7.png"], 3.5)
			_add_seq(f, &"alert", ["res://assets/art_sliced/characters/m4_02/r0_c5.png"], 2.0)
		"fenn":
			_add_seq(f, &"idle", ["res://assets/art_sliced/characters/m4_02/r1_c0.png", "res://assets/art_sliced/characters/m4_06/r1_c3.png"], 1.5)
			_add_seq(f, &"walk", ["res://assets/art_sliced/characters/m4_02/r1_c1.png", "res://assets/art_sliced/characters/m4_02/r1_c2.png", "res://assets/art_sliced/characters/m4_02/r1_c3.png", "res://assets/art_sliced/characters/m4_02/r1_c4.png"], 6.0)
			_add_seq(f, &"chore", ["res://assets/art_sliced/characters/m4_06/r1_c0.png", "res://assets/art_sliced/characters/m4_06/r1_c1.png"], 3.0)
			_add_seq(f, &"deposit", ["res://assets/art_sliced/characters/m4_06/r1_c1.png", "res://assets/art_sliced/characters/m4_06/r1_c2.png"], 2.5)
			_add_seq(f, &"alert", ["res://assets/art_sliced/characters/m4_05/r1_c2.png"], 2.0)
			_add_seq(f, &"nap", ["res://assets/art_sliced/characters/m4_02/r1_c9.png"], 1.0)
			_add_seq(f, &"play", ["res://assets/art_sliced/characters/m4_02/r1_c6.png", "res://assets/art_sliced/characters/m4_02/r1_c7.png"], 3.5)
		"chubby":
			_add_seq(f, &"idle", ["res://assets/art_sliced/characters/m4_02/r2_c0.png", "res://assets/art_sliced/characters/m4_06/r2_c3.png"], 1.5)
			_add_seq(f, &"walk", ["res://assets/art_sliced/characters/m4_02/r2_c1.png", "res://assets/art_sliced/characters/m4_02/r2_c2.png", "res://assets/art_sliced/characters/m4_02/r2_c3.png", "res://assets/art_sliced/characters/m4_02/r2_c4.png"], 6.0)
			_add_seq(f, &"chore", ["res://assets/art_sliced/characters/m4_06/r2_c0.png", "res://assets/art_sliced/characters/m4_06/r2_c1.png"], 3.0)
			_add_seq(f, &"deposit", ["res://assets/art_sliced/characters/m4_06/r2_c1.png", "res://assets/art_sliced/characters/m4_06/r2_c2.png"], 2.5)
			_add_seq(f, &"alert", ["res://assets/art_sliced/characters/m4_05/r2_c1.png"], 2.0)
			_add_seq(f, &"nap", ["res://assets/art_sliced/characters/m4_02/r2_c8.png"], 1.0)
			_add_seq(f, &"play", ["res://assets/art_sliced/characters/m4_02/r2_c6.png", "res://assets/art_sliced/characters/m4_02/r2_c7.png"], 3.5)
		"wisp":
			_add_seq(f, &"idle", ["res://assets/art_sliced/characters/m4_05/r3_c0.png"], 2.0)
			_add_seq(f, &"walk", ["res://assets/art_sliced/characters/m4_05/r3_c2.png"], 4.0)
			_add_seq(f, &"chore", ["res://assets/art_sliced/characters/m4_06/r3_c0.png", "res://assets/art_sliced/characters/m4_06/r3_c1.png"], 2.8)
			_add_seq(f, &"deposit", ["res://assets/art_sliced/characters/m4_06/r3_c2.png"], 2.0)
			_add_seq(f, &"heal", ["res://assets/art_sliced/characters/m4_05/r3_c1.png", "res://assets/art_sliced/characters/m4_05/r3_c3.png"], 3.0)
			_add_seq(f, &"nap", ["res://assets/art_sliced/characters/m4_06/r3_c3.png"], 1.0)
			_add_seq(f, &"play", ["res://assets/art_sliced/characters/m4_05/r3_c2.png", "res://assets/art_sliced/characters/m4_05/r3_c3.png"], 3.5)
	return f
