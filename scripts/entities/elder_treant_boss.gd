class_name ElderTreantBoss
extends Node2D

## Day-10 Deep Redwood Apex Boss: Elder Redwood Treant Guardian (M5-03 + M3-13 BR glow + M5-07 row 1).
## Emits root-slam telegraphs, thorn snares, leaf vortices, and spore pods.

signal hp_changed(hp: float, max_hp: float, boss_name: String)
signal defeated(pos: Vector2)
signal fired_spore_orb(start_pos: Vector2, dir: Vector2, damage: float)
signal root_slam(pos: Vector2, radius: float, damage: float)

const BOSS_NAME: String = "ELDER TREANT"
const DEFAULT_MAX_HP: float = 920.0

var max_hp: float = DEFAULT_MAX_HP
var hp: float = DEFAULT_MAX_HP
var phase: int = 1
var active: bool = false

var _sprite: AnimatedSprite2D = null
var _glow_sprite: Sprite2D = null
var _shadow: Sprite2D = null
var _action_cd: float = 1.9
var _state_timer: float = 0.0
var _hit_flash: float = 0.0


func _ready() -> void:
	visible = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shadow = Sprite2D.new()
	_shadow.texture = load("res://assets/art_sliced/vfx/m0_07/shadow_lg.png") as Texture2D
	_shadow.modulate = Color(1, 1, 1, 0.56)
	_shadow.scale = Vector2(1.45, 1.0)
	_shadow.z_index = -1
	add_child(_shadow)

	var frames := SpriteFrames.new()
	for a in [[&"walk", 0, 4.0, true], [&"slam", 1, 5.5, false], [&"roar", 2, 5.0, false]]:
		var aname: StringName = a[0] as StringName
		frames.add_animation(aname)
		frames.set_animation_speed(aname, float(a[2]))
		frames.set_animation_loop(aname, bool(a[3]))
		for c in range(4):
			var tex: Texture2D = load("res://assets/art_sliced/enemies/m5_03/r%d_c%d.png" % [int(a[1]), c]) as Texture2D
			if tex != null:
				frames.add_frame(aname, tex)
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames
	_sprite.offset = Vector2(0, -34)
	_sprite.scale = Vector2(1.16, 1.16)
	_sprite.play(&"walk")
	add_child(_sprite)

	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_glow_sprite = Sprite2D.new()
	_glow_sprite.texture = load("res://assets/art_sliced/enemies/m3_13/r1_c1.png") as Texture2D
	_glow_sprite.material = add_mat
	_glow_sprite.position = Vector2(0, -32)
	_glow_sprite.scale = Vector2(0.95, 0.95)
	_glow_sprite.modulate = Color(0.82, 1.0, 0.88, 0.85)
	add_child(_glow_sprite)


func is_alive() -> bool:
	return active and hp > 0.0


func spawn_boss(pos: Vector2, p_max_hp: float = DEFAULT_MAX_HP) -> void:
	position = pos
	max_hp = maxf(150.0, p_max_hp)
	hp = max_hp
	phase = 1
	active = true
	visible = true
	_state_timer = 0.0
	_action_cd = 1.8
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
		SaveManager.record_boss_defeat("elder_treant")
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
		_sprite.modulate = Color(1.5, 1.4, 1.1, 1.0) if _hit_flash > 0.0 else Color.WHITE
		_sprite.flip_h = (target_pos.x < position.x)
	if _glow_sprite != null:
		_glow_sprite.modulate.a = 0.68 + 0.25 * sin(Time.get_ticks_msec() * 0.006)
	if _state_timer > 0.0:
		_state_timer -= delta
		if _state_timer <= 0.0 and _sprite != null:
			_sprite.play(&"walk")
		return

	_action_cd -= delta
	var to_p: Vector2 = target_pos - position
	var dist: float = to_p.length()
	var spd: float = 24.0 if phase == 1 else 32.0

	if _action_cd <= 0.0:
		if dist <= 72.0:
			_state_timer = 0.72
			_action_cd = 2.7 if phase == 1 else 1.9
			if _sprite != null:
				_sprite.play(&"slam")
			root_slam.emit(global_position, 72.0, 18.0 if phase == 1 else 24.0)
			return
		_state_timer = 0.55
		_action_cd = 2.3 if phase == 1 else 1.65
		if _sprite != null:
			_sprite.play(&"roar")
		var dvec: Vector2 = to_p.normalized()
		fired_spore_orb.emit(global_position + Vector2(0, -30), dvec, 12.0)
		if phase == 2:
			fired_spore_orb.emit(global_position + Vector2(0, -30), dvec.rotated(-0.28), 11.0)
			fired_spore_orb.emit(global_position + Vector2(0, -30), dvec.rotated(0.28), 11.0)
		return

	if dist > 48.0:
		position += to_p.normalized() * spd * delta
