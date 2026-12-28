class_name AbyssalMonarchBoss
extends Node2D

## Sea Cave Grotto Apex Boss: Abyssal Crystal Shell Monarch (M5-04 + M5-07 row 2).
## Summons shatter rings, crystal walls, and frost puddles.

signal hp_changed(hp: float, max_hp: float, boss_name: String)
signal defeated(pos: Vector2)
signal fired_crystal_lance(start_pos: Vector2, dir: Vector2, damage: float)
signal crystal_shatter(pos: Vector2, radius: float, damage: float)

const BOSS_NAME: String = "ABYSSAL MONARCH"
const DEFAULT_MAX_HP: float = 1150.0

var max_hp: float = DEFAULT_MAX_HP
var hp: float = DEFAULT_MAX_HP
var phase: int = 1
var active: bool = false

var _sprite: AnimatedSprite2D = null
var _shadow: Sprite2D = null
var _action_cd: float = 1.7
var _state_timer: float = 0.0
var _hit_flash: float = 0.0


func _ready() -> void:
	visible = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shadow = Sprite2D.new()
	_shadow.texture = load("res://assets/art_sliced/vfx/m0_07/shadow_lg.png") as Texture2D
	_shadow.modulate = Color(0.7, 0.9, 1.0, 0.56)
	_shadow.scale = Vector2(1.5, 1.05)
	_shadow.z_index = -1
	add_child(_shadow)

	var frames := SpriteFrames.new()
	for a in [[&"walk", 0, 4.0, true], [&"slam", 1, 6.0, false], [&"roar", 2, 5.0, false]]:
		var aname: StringName = a[0] as StringName
		frames.add_animation(aname)
		frames.set_animation_speed(aname, float(a[2]))
		frames.set_animation_loop(aname, bool(a[3]))
		for c in range(4):
			var tex: Texture2D = load("res://assets/art_sliced/enemies/m5_04/r%d_c%d.png" % [int(a[1]), c]) as Texture2D
			if tex != null:
				frames.add_frame(aname, tex)
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames
	_sprite.offset = Vector2(0, -34)
	_sprite.scale = Vector2(1.20, 1.20)
	_sprite.play(&"walk")
	add_child(_sprite)


func is_alive() -> bool:
	return active and hp > 0.0


func spawn_boss(pos: Vector2, p_max_hp: float = DEFAULT_MAX_HP) -> void:
	position = pos
	max_hp = maxf(200.0, p_max_hp)
	hp = max_hp
	phase = 1
	active = true
	visible = true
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
		_state_timer = 0.65
		if _sprite != null:
			_sprite.play(&"roar")
	hp_changed.emit(hp, max_hp, BOSS_NAME)
	if hp <= 0.0:
		active = false
		visible = false
		SaveManager.record_boss_defeat("abyssal_monarch")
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
		_sprite.modulate = Color(1.2, 1.6, 1.8, 1.0) if _hit_flash > 0.0 else Color.WHITE
		_sprite.flip_h = (target_pos.x < position.x)
	if _state_timer > 0.0:
		_state_timer -= delta
		if _state_timer <= 0.0 and _sprite != null:
			_sprite.play(&"walk")
		return

	_action_cd -= delta
	var to_p: Vector2 = target_pos - position
	var dist: float = to_p.length()
	var spd: float = 28.0 if phase == 1 else 38.0

	if _action_cd <= 0.0:
		if dist <= 74.0:
			_state_timer = 0.72
			_action_cd = 2.4 if phase == 1 else 1.75
			if _sprite != null:
				_sprite.play(&"slam")
			crystal_shatter.emit(global_position, 76.0, 20.0 if phase == 1 else 26.0)
			return
		_state_timer = 0.55
		_action_cd = 2.1 if phase == 1 else 1.45
		if _sprite != null:
			_sprite.play(&"roar")
		var dvec: Vector2 = to_p.normalized()
		fired_crystal_lance.emit(global_position + Vector2(0, -30), dvec, 14.0)
		fired_crystal_lance.emit(global_position + Vector2(0, -30), dvec.rotated(-0.22), 12.0)
		fired_crystal_lance.emit(global_position + Vector2(0, -30), dvec.rotated(0.22), 12.0)
		return

	if dist > 48.0:
		position += to_p.normalized() * spd * delta
