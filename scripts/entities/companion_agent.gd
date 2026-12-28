class_name CompanionAgent
extends Node2D

## Adult coastal companion AI for Ollie (cat), Fenn (heterochromia cat),
## Chubby (floppy-eared dog), and Forest Wisp (unshaded spirit, zero extra PointLight2D).
## Upgraded v1.0.0: smooth 10-12 FPS 6-frame loops (M4-11/M4-12/M4-13/M4-15),
## M4-10 combat/water poses, M4-14 multi-pet social cuddle scenes, Pet Whistle summon,
## and ~35% smaller ADD-05 overhead emote bubbles so camp stays crisp and cozy.

signal chore_deposited(companion_id: String, item_id: String, qty: int)
signal threat_alerted(companion_id: String, enemy_pos: Vector2)
signal healed_player(amount: float)
signal pet_play_triggered(companion_id: String, play_label: String, pos: Vector2)

enum State { IDLE, FOLLOW, CHORE_FETCH, CHORE_DEPOSIT, ALERT, PLAY, NAP, HEAL, CUDDLE }

const PLAY_BASE_COOLDOWNS: Dictionary = {
	"chubby": 8.0,
	"fenn": 7.0,
	"ollie": 12.0,
	"wisp": 10.0,
}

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
var _ripple: Sprite2D = null
var _emote: Sprite2D = null
var _submerge_mat: ShaderMaterial = null
var _wade_trail_t: float = 0.0
var _state_timer: float = 0.0
var _emote_timer: float = 0.0
var _target_pos: Vector2 = Vector2.ZERO
var _carrying_item: String = ""
var _carrying_qty: int = 0
var _heal_cd: float = 5.0
var _play_cd: float = 0.0
var _bob_t: float = 0.0
var _stuck_timer: float = 0.0
var _last_check_pos: Vector2 = Vector2.ZERO
var _in_water: bool = false
var _play_partner: Node2D = null
var _siblings: Array = []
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
	_shadow.modulate = Color(1, 1, 1, 0.42 if companion_id != "wisp" else 0.18)
	_shadow.scale = Vector2(0.82, 0.68)
	_shadow.z_index = -1
	add_child(_shadow)

	# M1-13 water ripple wake beneath swimming/rafting pets
	_ripple = Sprite2D.new()
	var rip_p: String = "res://assets/art_sliced/vfx/m1_13/r0_c1.png"
	if ResourceLoader.exists(rip_p):
		_ripple.texture = load(rip_p) as Texture2D
	_ripple.modulate = Color(0.85, 0.96, 1.0, 0.72)
	_ripple.scale = Vector2(0.58, 0.44)
	_ripple.position = Vector2(0, 1)
	_ripple.z_index = -1
	_ripple.visible = false
	add_child(_ripple)

	_spr = AnimatedSprite2D.new()
	_spr.sprite_frames = _build_frames(companion_id)
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spr.offset = Vector2(0, -14 if companion_id != "wisp" else -16)
	_spr.scale = Vector2(0.86, 0.86) if companion_id == "chubby" else Vector2(0.82, 0.82)
	if companion_id == "wisp":
		var mat := CanvasItemMaterial.new()
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_spr.material = mat
	else:
		var sub_sh: Shader = load("res://shaders/water_submersion.gdshader") as Shader
		_submerge_mat = ShaderMaterial.new()
		_submerge_mat.shader = sub_sh
		_submerge_mat.set_shader_parameter("submerge_ratio", 0.0)
		_spr.material = _submerge_mat
	add_child(_spr)
	_spr.play(&"idle")

	_emote = Sprite2D.new()
	_emote.position = Vector2(0, -26)
	_emote.scale = Vector2(0.21, 0.21) # ~35% smaller than v0.5.0 (0.32 -> 0.21)
	_emote.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
		State.CUDDLE:
			return "Cuddling"
		State.HEAL:
			return "Healing"
		State.FOLLOW:
			return "Following"
		_:
			return "Camp"


func set_play_partner(partner: Node2D) -> void:
	_play_partner = partner


func summon_to(target_world_pos: Vector2) -> void:
	state = State.FOLLOW
	_target_pos = target_world_pos
	_state_timer = 3.2
	show_emote(EMOTE_HEART, 2.0)
	_play_if_needed(&"run")
	AudioManager.play_pet_sound(companion_id)


func enter_cuddle_pose(duration: float = 4.5) -> void:
	state = State.CUDDLE
	_state_timer = duration
	_play_if_needed(&"cuddle")
	show_emote(EMOTE_HEART, 2.8)


func force_chore_demo(target_world_pos: Vector2, emote_path: String = "") -> void:
	state = State.CHORE_FETCH
	_target_pos = target_world_pos
	_state_timer = 5.0
	_play_chore_anim()
	if not emote_path.is_empty():
		show_emote(emote_path, 4.0)


func show_emote(tex_path: String, duration: float = 2.4) -> void:
	if _emote == null:
		return
	# Cap visible camp emote bubbles to max 1 at a time across the party
	for sib_var in _siblings:
		var sib: Node2D = sib_var as Node2D
		if sib != null and sib != self and is_instance_valid(sib):
			var sib_emote: Sprite2D = sib.get("_emote") as Sprite2D
			if sib_emote != null and sib_emote.visible:
				return
	_emote.texture = load(tex_path) as Texture2D
	_emote.visible = true
	_emote_timer = duration


func execute_deposit_into_camp(camp_tile: Vector2i = ChunkManager.CAMP_HEARTH_TILE) -> bool:
	if _carrying_item.is_empty() or _carrying_qty <= 0:
		_pick_chore_cargo()
	var item_id: String = _carrying_item
	var qty: int = _carrying_qty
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


func get_play_cooldown() -> float:
	return _play_cd


func is_play_ready() -> bool:
	return _play_cd <= 0.0


func trigger_pack_play(player_pos: Vector2, swarm: SwarmManager, combat: CombatManager = null) -> bool:
	if _play_cd > 0.0:
		return false
	var cd_mult: float = 1.0
	var has_paw_shield: bool = false
	var wisp_mult: float = 1.0
	if combat != null and combat.relic_system != null:
		cd_mult = combat.relic_system.get_pet_cd_multiplier()
		has_paw_shield = combat.relic_system.has_relic("guardian_paw_shield")
		wisp_mult = combat.relic_system.get_wisp_heal_multiplier()
	var base_cd: float = float(PLAY_BASE_COOLDOWNS.get(companion_id, 10.0))
	_play_cd = base_cd * cd_mult

	match companion_id:
		"chubby":
			if swarm != null:
				swarm.apply_taunt(global_position, 4.0)
				for eid in swarm.spatial_hash.query_radius(global_position, 82.0):
					swarm.apply_damage(eid, 12.0, Vector2.ZERO, false, true, false)
			if combat != null:
				combat.spawn_animated_burst("taunt_ember", global_position + Vector2(0, -10), 1.15, 0.48)
				combat.spawn_static_proc("chubby_taunt_ring", global_position + Vector2(0, -4), 1.25, 0.55)
				if has_paw_shield:
					combat.bark_shield_hp = maxf(combat.bark_shield_hp, 24.0)
					combat.spawn_static_proc("chubby_bark_shield", player_pos + Vector2(0, -12), 0.92, 0.65)
			state = State.ALERT
			_state_timer = 2.0
			_play_if_needed(&"alert")
			show_emote(EMOTE_ALERT, 1.8)
			AudioManager.play_pet_sound("chubby")
			pet_play_triggered.emit("chubby", "Chubby Taunt!", global_position)
			return true
		"fenn":
			var target_pos: Vector2 = player_pos + Vector2(36, 0)
			if swarm != null:
				var eid: int = swarm.spatial_hash.find_nearest(player_pos, 150.0)
				if eid >= 0:
					target_pos = swarm.spatial_hash.get_position_of(eid)
					swarm.apply_ambush_mark(eid, 5.0)
					swarm.apply_damage(eid, 18.0, (target_pos - global_position), false, false, false)
			if combat != null:
				combat.spawn_static_proc("fenn_ambush_mark", target_pos + Vector2(0, -24), 0.72, 1.1)
				combat.spawn_static_proc("fenn_pounce_slash", target_pos + Vector2(0, -12), 0.92, 0.36)
			state = State.ALERT
			_state_timer = 1.6
			_play_if_needed(&"alert")
			show_emote(EMOTE_ALERT, 1.8)
			AudioManager.play_pet_sound("fenn")
			pet_play_triggered.emit("fenn", "Fenn Ambush!", target_pos)
			return true
		"ollie":
			var healed: bool = false
			if SaveManager.player_hp < 55.0:
				SaveManager.player_hp = minf(100.0, SaveManager.player_hp + 22.0)
				healed = true
				healed_player.emit(22.0)
			var p_tile := Vector2i(int(floor(player_pos.x / 16.0)), int(floor(player_pos.y / 16.0)))
			var repaired_any: bool = false
			for k_var in SaveManager.placed_structures.keys():
				var st: Dictionary = SaveManager.placed_structures[k_var] as Dictionary
				if EnclosureChecker.is_enclosing_structure(st) and float(st.get("hp", 60.0)) < float(st.get("max_hp", 60.0)):
					var wt: Vector2i = SaveManager.parse_tile_key(str(k_var))
					if wt.distance_to(p_tile) <= 14.0:
						BuildManager.repair_structure(wt, 35.0)
						repaired_any = true
						if combat != null:
							combat.spawn_static_proc("ollie_repair_burst", Vector2(float(wt.x * 16 + 8), float(wt.y * 16 + 4)), 0.85, 0.50)
						break
			if combat != null:
				combat.spawn_static_proc("ollie_field_ration" if healed else "ollie_loot_magnet_glint", player_pos + Vector2(0, -14), 0.88, 0.65)
			state = State.CHORE_DEPOSIT
			_state_timer = 1.8
			show_emote(EMOTE_HEART, 2.0)
			AudioManager.play_pet_sound("ollie")
			var lbl: String = "Ollie Ration +22!" if healed else ("Ollie Repair!" if repaired_any else "Ollie Gather!")
			pet_play_triggered.emit("ollie", lbl, player_pos)
			return true
		"wisp":
			var heal_amt: float = 10.0 * wisp_mult
			SaveManager.player_hp = minf(100.0, SaveManager.player_hp + heal_amt)
			SaveManager.player_stamina = minf(100.0, SaveManager.player_stamina + 35.0)
			if swarm != null:
				swarm.set_sanctuary_ward(player_pos, 78.0, 6.0)
			if combat != null:
				combat.spawn_animated_burst("sanctuary_heal", player_pos + Vector2(0, -12), 1.15, 0.55)
				combat.spawn_static_proc("wisp_sanctuary_ward", player_pos + Vector2(0, -6), 1.45, 0.85)
				combat.spawn_static_proc("wisp_heal_ring", player_pos + Vector2(0, -10), 1.0, 0.60)
			state = State.HEAL
			_state_timer = 1.8
			_play_if_needed(&"heal")
			show_emote(EMOTE_HEART, 2.0)
			healed_player.emit(heal_amt)
			AudioManager.play_pet_sound("wisp")
			pet_play_triggered.emit("wisp", "Wisp Ward +%d!" % int(heal_amt), player_pos)
			return true
	return false


func step_companion(delta: float, player_pos: Vector2, swarm: SwarmManager, is_night: bool, siblings: Array = []) -> void:
	_siblings = siblings
	_bob_t += delta * 3.8
	_heal_cd = maxf(0.0, _heal_cd - delta)
	_play_cd = maxf(0.0, _play_cd - delta)
	if companion_id == "wisp" and _spr != null:
		_spr.position.y = sin(_bob_t) * 2.5
	if _ripple != null:
		_ripple.visible = _in_water
		if _in_water:
			var sc: float = 0.56 + sin(_bob_t * 1.4) * 0.12
			_ripple.scale = Vector2(sc, sc * 0.76)
			_ripple.modulate.a = 0.58 + sin(_bob_t * 1.4) * 0.18
	if _shadow != null:
		_shadow.visible = not _in_water
	if _submerge_mat != null:
		var is_shallow: bool = _in_water and (ChunkManager.get_water_depth_field(SaveManager.world_seed, position.x / 16.0, position.y / 16.0, TimeManager.current_tide) < 0.56)
		_submerge_mat.set_shader_parameter("submerge_ratio", 0.30 if is_shallow else 0.0)
		if is_shallow and _spr != null:
			_spr.position.y = 2.0 + sin(_bob_t * 1.2) * 0.9
			_wade_trail_t -= delta
			if _wade_trail_t <= 0.0 and _ripple != null and _ripple.texture != null and get_parent() != null:
				_wade_trail_t = 0.28
				var rt := Sprite2D.new()
				rt.texture = _ripple.texture
				rt.global_position = global_position + Vector2(0, 1)
				rt.scale = Vector2(0.36, 0.25)
				rt.modulate = Color(0.86, 0.96, 1.0, 0.52)
				rt.z_index = -1
				get_parent().add_child(rt)
				var tw: Tween = rt.create_tween()
				tw.tween_property(rt, "scale", Vector2(0.78, 0.52), 0.45)
				tw.parallel().tween_property(rt, "modulate:a", 0.0, 0.45)
				tw.tween_callback(rt.queue_free)
		elif _spr != null and companion_id != "wisp":
			_spr.position.y = 0.0

	# Gentle stuck watchdog: never snap pets across ditches — only rescue extreme runaway distance (>190px)!
	if state == State.FOLLOW:
		if position.distance_to(_last_check_pos) < 2.5:
			_stuck_timer += delta
			if _stuck_timer >= 2.6 and position.distance_to(player_pos) > 190.0:
				_stuck_timer = 0.0
				var off_idx: int = (companion_id.hash() & 3)
				var safe_off := Vector2(-20 + off_idx * 10, 12)
				position = player_pos + safe_off
				_in_water = _is_water_pos(position)
		else:
			_stuck_timer = 0.0
			_last_check_pos = position
	else:
		_stuck_timer = 0.0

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
				_play_if_needed(&"alert")
				threat_alerted.emit(companion_id, e_pos)
			_spr.flip_h = e_pos.x < position.x
			return

	# 2. Forest Wisp emerald healing pulse if survivor HP < 85
	if companion_id == "wisp" and SaveManager.player_hp < 85.0 and _heal_cd <= 0.0 and position.distance_to(player_pos) <= 96.0:
		_heal_cd = 6.5
		state = State.HEAL
		_state_timer = 1.4
		SaveManager.player_hp = clampf(SaveManager.player_hp + 6.0, 0.0, 100.0)
		_play_if_needed(&"heal")
		show_emote(EMOTE_HEART, 1.6)
		healed_player.emit(6.0)
		return

	# 3. Follow player if they wander far from camp (>120px)
	var dist_player: float = position.distance_to(player_pos)
	if dist_player > 120.0 and state != State.FOLLOW:
		state = State.FOLLOW
		_state_timer = 2.5

	_state_timer -= delta
	match state:
		State.FOLLOW:
			var offset := Vector2(-22 if companion_id == "ollie" else (22 if companion_id == "fenn" else -12), 14 if companion_id == "chubby" else -8)
			var dest: Vector2 = player_pos + offset
			_move_toward(dest, 84.0 if companion_id != "wisp" else 96.0, delta)
			_play_if_needed(&"run")
			if position.distance_to(dest) < 16.0:
				state = State.IDLE
				_state_timer = 2.4
				_play_if_needed(&"idle")
		State.CHORE_FETCH:
			_move_toward(_target_pos, 48.0 if companion_id != "wisp" else 58.0, delta)
			_play_chore_anim()
			if position.distance_to(_target_pos) < 10.0 or _state_timer <= 0.0:
				_pick_chore_cargo()
				state = State.CHORE_DEPOSIT
				_target_pos = _find_chest_or_home()
				_state_timer = 4.5
		State.CHORE_DEPOSIT:
			_move_toward(_target_pos, 50.0 if companion_id != "wisp" else 60.0, delta)
			_play_if_needed(&"deposit")
			if position.distance_to(_target_pos) < 16.0 or _state_timer <= 0.0:
				execute_deposit_into_camp()
				state = State.IDLE
				_state_timer = _rng.randf_range(2.8, 4.5)
				_play_if_needed(&"idle")
				show_emote(EMOTE_HEART, 1.5)
		State.NAP:
			_play_if_needed(&"nap")
			if _state_timer <= 0.0:
				state = State.IDLE
				_state_timer = 2.5
		State.CUDDLE:
			_play_if_needed(&"cuddle")
			if _state_timer <= 0.0:
				state = State.IDLE
				_state_timer = 2.8
		State.PLAY:
			if _play_partner != null and is_instance_valid(_play_partner):
				_move_toward(_play_partner.position + Vector2(14, 0), 44.0, delta)
			_play_if_needed(&"play")
			if _state_timer <= 0.0:
				state = State.IDLE
				_state_timer = 3.0
		State.HEAL, State.ALERT:
			if _state_timer <= 0.0:
				state = State.IDLE
				_state_timer = 2.2
				_play_if_needed(&"idle")
		_:
			_play_if_needed(&"idle")
			if _state_timer <= 0.0:
				_choose_next_camp_activity(is_night)


func _choose_next_camp_activity(is_night: bool) -> void:
	if is_night and _rng.randf() < 0.40:
		state = State.CUDDLE if (_rng.randf() < 0.5 and companion_id != "wisp") else State.NAP
		_state_timer = _rng.randf_range(3.5, 5.5)
		show_emote(EMOTE_ZZZ, 2.5)
		return
	var roll: float = _rng.randf()
	if roll < 0.54:
		state = State.CHORE_FETCH
		var angle: float = _rng.randf_range(0.0, TAU)
		var rad: float = _rng.randf_range(26.0, 56.0)
		_target_pos = home_pos + Vector2(cos(angle) * rad, sin(angle) * rad * 0.6)
		_state_timer = 3.8
	elif roll < 0.78 and companion_id != "wisp":
		state = State.PLAY
		_state_timer = 2.8
		show_emote(EMOTE_PLAY, 2.0)
	else:
		state = State.NAP
		_state_timer = 3.0
		show_emote(EMOTE_ZZZ, 2.0)


func _pick_chore_cargo() -> void:
	match companion_id:
		"ollie":
			_carrying_item = "raw_fish" if _rng.randf() < 0.45 else "driftwood"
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


func _is_water_pos(wpos: Vector2) -> bool:
	var tx_f: float = wpos.x / 16.0
	var ty_f: float = wpos.y / 16.0
	var nt := Vector2i(int(floor(tx_f)), int(floor(ty_f)))
	var on_bridge: bool = ChunkManager.is_bridge_tile(nt.x, nt.y, SaveManager.world_seed) or ChunkManager.is_ford_tile(nt.x, nt.y, SaveManager.world_seed)
	if on_bridge:
		return false
	if ChunkManager.is_river_tile(nt.x, nt.y, SaveManager.world_seed):
		return true
	# Exact same depth field threshold (0.41) as ocean shader & hero controller!
	return ChunkManager.get_water_depth_field(SaveManager.world_seed, tx_f, ty_f, TimeManager.current_tide) >= 0.41


func _nearest_bridge_world_x(from_x: float) -> float:
	var best_x: float = 19.5 * 16.0
	var best_d: float = absf(from_x - best_x)
	for bx in [-2.0 * 16.0, 40.0 * 16.0]:
		var d: float = absf(from_x - bx)
		if d < best_d:
			best_d = d
			best_x = bx
	return best_x


func _move_toward(target: Vector2, speed: float, delta: float) -> void:
	var dir: Vector2 = target - position
	if dir.length_squared() < 2.0:
		return
	var desired: Vector2 = dir.normalized()
	# Gentle separation steering (26px radius) so pets never dogpile
	var sep := Vector2.ZERO
	for sib_var in _siblings:
		var sib: Node2D = sib_var as Node2D
		if sib != null and sib != self and is_instance_valid(sib):
			var away: Vector2 = position - sib.position
			var d: float = away.length()
			if d > 0.1 and d < 26.0:
				sep += (away / d) * ((26.0 - d) / 26.0) * 1.55
	# Keep pets cleanly outside the Campfire Hearth stone ring (never walk into fire flames!)
	var from_fire: Vector2 = position - home_pos
	var fire_d: float = from_fire.length()
	if fire_d > 0.1 and fire_d < 24.0:
		sep += (from_fire / fire_d) * 2.2
	if sep.length_squared() > 0.01:
		desired = (desired + sep).normalized()

	var step_pos: Vector2 = position + desired * speed * delta
	# Hard keep-out clamp around Campfire Hearth stone ring
	if step_pos.distance_to(home_pos) < 19.0:
		var push: Vector2 = (step_pos - home_pos).normalized() if step_pos != home_pos else Vector2.DOWN
		step_pos = home_pos + push * 19.0
	var cur_water: bool = _is_water_pos(position)
	var next_water: bool = _is_water_pos(step_pos)

	if companion_id != "wisp":
		if state == State.FOLLOW and next_water:
			# Cross river/water gracefully on M4-10 raft/rowboat/swim instead of getting stuck!
			_in_water = true
			if absf(desired.x) > 0.05:
				_spr.flip_h = desired.x < 0.0
			position = step_pos
			_play_if_needed(&"water_travel")
			return
		elif next_water and not cur_water:
			# During casual camp chores, steer toward the nearest bridge OR slide cleanly along shore!
			var bx: float = _nearest_bridge_world_x(position.x)
			var slide_dir := Vector2(1.0 if bx > position.x else -1.0, 0.0)
			if absf(position.x - bx) < 12.0:
				slide_dir = Vector2(0.0, desired.y)
			var alt_pos: Vector2 = position + slide_dir * speed * delta
			if not _is_water_pos(alt_pos):
				step_pos = alt_pos
				desired = slide_dir
				_in_water = false
			else:
				# Cross directly via M4-10 raft/swim if shore slide also blocked
				_in_water = true
		else:
			_in_water = next_water
	else:
		_in_water = false

	if absf(desired.x) > 0.05:
		_spr.flip_h = desired.x < 0.0
	position = step_pos
	if _in_water and companion_id != "wisp":
		_play_if_needed(&"water_travel")


func _play_if_needed(anim: StringName) -> void:
	if _spr != null and _spr.sprite_frames != null and _spr.sprite_frames.has_animation(anim):
		if _in_water and anim != &"water_travel" and companion_id != "wisp" and _spr.sprite_frames.has_animation(&"water_travel"):
			anim = &"water_travel"
		if _spr.animation != anim or not _spr.is_playing():
			_spr.play(anim)


func _add_seq(f: SpriteFrames, anim: StringName, paths: Array[String], fps: float = 10.0) -> void:
	f.add_animation(anim)
	f.set_animation_loop(anim, true)
	f.set_animation_speed(anim, fps)
	for p in paths:
		if ResourceLoader.exists(p):
			var tx: Texture2D = load(p) as Texture2D
			if tx != null:
				f.add_frame(anim, tx)


func _add_row6(f: SpriteFrames, anim: StringName, sheet_dir: String, row: int, fps: float = 11.0) -> void:
	var paths: Array[String] = []
	for c in range(6):
		paths.append("res://assets/art_sliced/characters/%s/r%d_c%d.png" % [sheet_dir, row, c])
	_add_seq(f, anim, paths, fps)


func _build_frames(cid: String) -> SpriteFrames:
	var f := SpriteFrames.new()
	match cid:
		"ollie":
			# Smooth 10-12 FPS 6-frame M4-11 + M4-10 combat + M4-14 cuddle
			_add_row6(f, &"walk", "m4_11", 0, 11.0)
			_add_row6(f, &"run", "m4_11", 1, 12.0)
			_add_row6(f, &"idle", "m4_11", 2, 10.0)
			_add_row6(f, &"play", "m4_11", 3, 11.0)
			_add_seq(f, &"chore", ["res://assets/art_sliced/characters/m4_06/r0_c0.png", "res://assets/art_sliced/characters/m4_06/r0_c1.png"], 4.0)
			_add_seq(f, &"deposit", ["res://assets/art_sliced/characters/m4_06/r0_c1.png", "res://assets/art_sliced/characters/m4_06/r0_c2.png"], 4.0)
			_add_seq(f, &"alert", ["res://assets/art_sliced/characters/m4_10/r0_c0.png", "res://assets/art_sliced/characters/m4_10/r0_c1.png"], 6.0)
			_add_seq(f, &"nap", ["res://assets/art_sliced/characters/m4_10/r0_c3.png"], 1.5)
			_add_seq(f, &"water_travel", ["res://assets/art_sliced/characters/m4_10/r0_c2.png"], 4.0)
			_add_seq(f, &"cuddle", ["res://assets/art_sliced/characters/m4_14/r0_c0.png", "res://assets/art_sliced/characters/m4_14/r0_c2.png"], 2.5)
		"fenn":
			# Smooth 10-12 FPS 6-frame M4-12 + M4-10 + M4-14
			_add_row6(f, &"walk", "m4_12", 0, 11.0)
			_add_row6(f, &"run", "m4_12", 1, 12.0)
			_add_row6(f, &"idle", "m4_12", 2, 10.0)
			_add_row6(f, &"play", "m4_12", 3, 11.0)
			_add_seq(f, &"chore", ["res://assets/art_sliced/characters/m4_06/r1_c0.png", "res://assets/art_sliced/characters/m4_06/r1_c1.png"], 4.0)
			_add_seq(f, &"deposit", ["res://assets/art_sliced/characters/m4_06/r1_c1.png", "res://assets/art_sliced/characters/m4_06/r1_c2.png"], 4.0)
			_add_seq(f, &"alert", ["res://assets/art_sliced/characters/m4_10/r1_c0.png", "res://assets/art_sliced/characters/m4_10/r1_c1.png"], 6.0)
			_add_seq(f, &"nap", ["res://assets/art_sliced/characters/m4_10/r1_c3.png"], 1.5)
			_add_seq(f, &"water_travel", ["res://assets/art_sliced/characters/m4_10/r1_c2.png"], 4.0)
			_add_seq(f, &"cuddle", ["res://assets/art_sliced/characters/m4_14/r0_c1.png", "res://assets/art_sliced/characters/m4_14/r0_c3.png"], 2.5)
		"chubby":
			# Smooth 10-12 FPS 6-frame M4-13 + M4-10 + M4-14
			_add_row6(f, &"walk", "m4_13", 0, 10.5)
			_add_row6(f, &"run", "m4_13", 1, 12.0)
			_add_row6(f, &"idle", "m4_13", 2, 10.0)
			_add_row6(f, &"play", "m4_13", 3, 11.0)
			_add_seq(f, &"chore", ["res://assets/art_sliced/characters/m4_06/r2_c0.png", "res://assets/art_sliced/characters/m4_06/r2_c1.png"], 4.0)
			_add_seq(f, &"deposit", ["res://assets/art_sliced/characters/m4_06/r2_c1.png", "res://assets/art_sliced/characters/m4_06/r2_c2.png"], 4.0)
			_add_seq(f, &"alert", ["res://assets/art_sliced/characters/m4_10/r2_c0.png", "res://assets/art_sliced/characters/m4_10/r2_c1.png"], 6.0)
			_add_seq(f, &"nap", ["res://assets/art_sliced/characters/m4_10/r2_c3.png"], 1.5)
			_add_seq(f, &"water_travel", ["res://assets/art_sliced/characters/m4_10/r2_c2.png", "res://assets/art_sliced/characters/m4_10/r2_c3.png"], 3.5)
			_add_seq(f, &"cuddle", ["res://assets/art_sliced/characters/m4_14/r1_c0.png", "res://assets/art_sliced/characters/m4_14/r1_c1.png"], 2.5)
		"wisp":
			# Smooth 10-12 FPS 6-frame M4-15
			_add_row6(f, &"idle", "m4_15", 0, 10.0)
			_add_row6(f, &"walk", "m4_15", 0, 10.0)
			_add_row6(f, &"run", "m4_15", 1, 12.0)
			_add_row6(f, &"chore", "m4_15", 1, 10.0)
			_add_row6(f, &"deposit", "m4_15", 1, 10.0)
			_add_row6(f, &"heal", "m4_15", 2, 10.0)
			_add_row6(f, &"play", "m4_15", 2, 10.0)
			_add_row6(f, &"nap", "m4_15", 0, 6.0)
			_add_row6(f, &"cuddle", "m4_15", 2, 8.0)
	return f
