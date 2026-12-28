class_name HitFeel
extends Node2D

## 6-Layer Mobile-Safe Hit Feel Controller (v1.3.0):
##   1. Safe 40ms hitstop (wall-clock guarded, immune to overlapping hits)
##   2. Directional knockback tween helper
##   3. Crisp white hit-flash helper
##   4. Micro squash-and-stretch helper
##   5. Pooled floating damage numbers (zero per-hit allocation churn)
##   6. Light trauma camera shake

const HITSTOP_TIME_SCALE: float = 0.08
const MAX_POPUPS: int = 20

var trauma: float = 0.0
var _hitstop_end_ms: int = 0
var _hitstop_active: bool = false
var _popup_pool: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 20
	_rng.seed = 2026130
	for i in range(MAX_POPUPS):
		var lbl := Label.new()
		lbl.visible = false
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 7)
		lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.12, 0.96))
		lbl.add_theme_constant_override("outline_size", 2)
		var mat := CanvasItemMaterial.new()
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		lbl.material = mat
		add_child(lbl)
		_popup_pool.append({"label": lbl, "t": 0.0, "dur": 0.55, "vel": Vector2.ZERO, "active": false})


func _exit_tree() -> void:
	if _hitstop_active:
		Engine.time_scale = 1.0
		_hitstop_active = false
	_popup_pool.clear()


func trigger_hitstop(duration_sec: float = 0.04) -> void:
	# Wall-clock end timestamp ensures overlapping hits extend cleanly & NEVER lock time_scale!
	var now_ms: int = Time.get_ticks_msec()
	var dur_ms: int = clampi(int(round(duration_sec * 1000.0)), 15, 70)
	_hitstop_end_ms = maxi(_hitstop_end_ms, now_ms + dur_ms)
	if not _hitstop_active:
		_hitstop_active = true
		Engine.time_scale = HITSTOP_TIME_SCALE


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func get_shake_offset() -> Vector2:
	if trauma <= 0.01:
		return Vector2.ZERO
	var shake: float = trauma * trauma * 5.0
	return Vector2(_rng.randf_range(-shake, shake), _rng.randf_range(-shake, shake))


func spawn_damage_number(world_pos: Vector2, amount: float, color: Color = Color.WHITE, is_crit: bool = false) -> void:
	for p in _popup_pool:
		if bool(p["active"]):
			continue
		var lbl: Label = p["label"] as Label
		lbl.text = ("%d!" if is_crit else "%d") % int(round(maxf(1.0, amount)))
		lbl.add_theme_color_override("font_color", color)
		lbl.scale = Vector2(1.22, 1.22) if is_crit else Vector2.ONE
		lbl.position = world_pos + Vector2(_rng.randf_range(-6.0, 6.0) - 10.0, -24.0)
		lbl.modulate.a = 1.0
		lbl.visible = true
		p["t"] = 0.0
		p["dur"] = 0.58 if is_crit else 0.48
		p["vel"] = Vector2(_rng.randf_range(-10.0, 10.0), -36.0 if is_crit else -28.0)
		p["active"] = true
		return


func apply_node_flash_and_squash(target_spr: CanvasItem, flash_tint: Color = Color(2.2, 2.2, 2.2, 1.0)) -> void:
	if target_spr == null or not is_instance_valid(target_spr):
		return
	var orig_mod: Color = target_spr.modulate
	target_spr.modulate = flash_tint
	var tw: Tween = target_spr.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(target_spr, "modulate", orig_mod, CombatProfiles.HIT_FLASH_DURATION)
	if target_spr is Node2D:
		var n2d := target_spr as Node2D
		var base_sc: Vector2 = n2d.scale
		n2d.scale = Vector2(base_sc.x * 1.2, base_sc.y * 0.82)
		var stw: Tween = n2d.create_tween()
		stw.set_ignore_time_scale(true)
		stw.tween_property(n2d, "scale", base_sc, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	# Recover real wall-clock hitstop safely even when Engine.time_scale < 1
	if _hitstop_active and Time.get_ticks_msec() >= _hitstop_end_ms:
		Engine.time_scale = 1.0
		_hitstop_active = false

	var real_dt: float = clampf(delta / maxf(0.05, Engine.time_scale), 0.0, 0.1)
	trauma = maxf(0.0, trauma - 2.6 * real_dt)

	for p in _popup_pool:
		if not bool(p["active"]):
			continue
		var lbl: Label = p["label"] as Label
		var t: float = float(p["t"]) + real_dt
		var dur: float = float(p["dur"])
		p["t"] = t
		if t >= dur:
			lbl.visible = false
			p["active"] = false
			continue
		var v: Vector2 = p["vel"] as Vector2
		lbl.position += v * real_dt
		p["vel"] = v * (1.0 - 2.8 * real_dt)
		var u: float = t / dur
		lbl.modulate.a = 1.0 - maxf(0.0, (u - 0.5) / 0.5)
