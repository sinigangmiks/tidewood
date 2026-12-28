class_name CrimsonBoss
extends Node2D

## Day-5 Crimson Tide Reef Leviathan Apex Boss (M3-02 glow mask + M3-04 3x4 combat animations).
## Performs stomping pursuit, double-claw ground slam shockwaves, and coral spike volleys (M3-10).

signal hp_changed(hp: float, max_hp: float, boss_name: String)
signal defeated(pos: Vector2)
signal fired_coral_spike(start_pos: Vector2, dir: Vector2, damage: float)
signal slam_shockwave(pos: Vector2, radius: float, damage: float)

const BOSS_NAME: String = "REEF LEVIATHAN"
const DEFAULT_MAX_HP: float = 650.0

var max_hp: float = DEFAULT_MAX_HP
var hp: float = DEFAULT_MAX_HP
var phase: int = 1
var active: bool = false

var _sprite: AnimatedSprite2D = null
var _glow_sprite: Sprite2D = null
var _shadow: Sprite2D = null
var _action_cd: float = 1.6
var _state: String = "walk"
var _state_timer: float = 0.0
var _hit_flash: float = 0.0


func _ready() -> void:
	visible = false
	_shadow = Sprite2D.new()
	_shadow.texture = load("res://assets/art_sliced/vfx/m0_07/shadow_lg.png") as Texture2D
	_shadow.modulate = Color(1, 1, 1, 0.58)
	_shadow.scale = Vector2(1.4, 1.0)
	_shadow.z_index = -1
	add_child(_shadow)

	var frames := SpriteFrames.new()
	var anims: Array[Array] = [
		[&"walk", 0, 4.0, true],
		[&"slam", 1, 6.0, false],
		[&"roar", 2, 5.0, false],
	]
	for a in anims:
		var aname: StringName = a[0] as StringName
		var row: int = int(a[1])
		frames.add_animation(aname)
		frames.set_animation_speed(aname, float(a[2]))
		frames.set_animation_loop(aname, bool(a[3]))
		for c in range(4):
			var tex: Texture2D = load("res://assets/art_sliced/enemies/m3_04/r%d_c%d.png" % [row, c]) as Texture2D
			if tex != null:
				frames.add_frame(aname, tex)

	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames
	_sprite.offset = Vector2(0, -32)
	_sprite.scale = Vector2(1.18, 1.18)
	_sprite.play(&"walk")
	add_child(_sprite)

	# Unshaded crimson eye & chest rune glow mask from M3-02 (zero extra PointLight2D!)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_glow_sprite = Sprite2D.new()
	_glow_sprite.texture = load("res://assets/art_sliced/enemies/m3_02/boss_crimson_emit.png") as Texture2D
	_glow_sprite.material = add_mat
	_glow_sprite.position = Vector2(0, -34)
	_glow_sprite.scale = Vector2(1.05, 1.05)
	_glow_sprite.modulate = Color(1.0, 0.9, 0.9, 0.92)
	add_child(_glow_sprite)


func is_alive() -> bool:
	return active and hp > 0.0


func spawn_boss(pos: Vector2, p_max_hp: float = DEFAULT_MAX_HP) -> void:
	position = pos
	max_hp = maxf(100.0, p_max_hp)
	hp = max_hp
	phase = 1
	active = true
	visible = true
	_state = "walk"
	_state_timer = 0.0
	_action_cd = 1.6
	if _sprite != null:
		_sprite.play(&"walk")
	hp_changed.emit(hp, max_hp, BOSS_NAME)


func take_damage(amount: float) -> bool:
	if not is_alive():
		return false
	hp = maxf(0.0, hp - maxf(0.0, amount))
	_hit_flash = 0.14
	if phase == 1 and hp <= max_hp * 0.5 and hp > 0.0:
		phase = 2
		_state = "roar"
		_state_timer = 0.65
		if _sprite != null:
			_sprite.play(&"roar")
	hp_changed.emit(hp, max_hp, BOSS_NAME)
	if hp <= 0.0:
		active = false
		visible = false
		SaveManager.record_boss_defeat("crimson_leviathan")
		defeated.emit(global_position)
		return true
	return false


func dismiss() -> void:
	active = false
	visible = false


func step_boss(delta: float, target_pos: Vector2) -> void:
	if not is_alive():
		return

	_hit_flash = maxf(0.0, _hit_flash - delta)
	if _sprite != null:
		_sprite.modulate = Color(1.6, 1.2, 1.2, 1.0) if _hit_flash > 0.0 else Color.WHITE
		_sprite.flip_h = (target_pos.x < position.x)

	if _glow_sprite != null:
		_glow_sprite.modulate.a = 0.72 + 0.25 * sin(Time.get_ticks_msec() * 0.008)

	if _state_timer > 0.0:
		_state_timer -= delta
		if _state_timer <= 0.0:
			_state = "walk"
			if _sprite != null:
				_sprite.play(&"walk")
		return

	_action_cd -= delta
	var to_p: Vector2 = target_pos - position
	var dist: float = to_p.length()
	var spd: float = 28.0 if phase == 1 else 36.0

	if _action_cd <= 0.0:
		if dist <= 64.0:
			_state = "slam"
			_state_timer = 0.72
			_action_cd = 2.6 if phase == 1 else 1.85
			if _sprite != null:
				_sprite.play(&"slam")
			slam_shockwave.emit(global_position, 68.0, 16.0 if phase == 1 else 22.0)
			return
		else:
			_state = "roar"
			_state_timer = 0.55
			_action_cd = 2.4 if phase == 1 else 1.65
			if _sprite != null:
				_sprite.play(&"roar")
			var base_dir: Vector2 = to_p.normalized()
			fired_coral_spike.emit(global_position + Vector2(0, -28), base_dir, 11.0)
			if phase == 2:
				fired_coral_spike.emit(global_position + Vector2(0, -28), base_dir.rotated(-0.22), 10.0)
				fired_coral_spike.emit(global_position + Vector2(0, -28), base_dir.rotated(0.22), 10.0)
			return

	if dist > 44.0:
		position += to_p.normalized() * spd * delta
