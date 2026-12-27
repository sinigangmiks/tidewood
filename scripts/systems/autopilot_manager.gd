class_name AutopilotManager
extends RefCounted

## Smart Autopilot priority controller per AGENTS.md:
## Manual Joystick / WASD (instant override) > Auto-Home > Auto-Fight > Auto-Work.

enum Mode { NONE, WORK, FIGHT, HOME }

signal mode_changed(new_mode: Mode)

var auto_fight: bool = false
var auto_work: bool = false
var auto_home: bool = false
var active_mode: Mode = Mode.NONE


func set_flag(flag_name: String, enabled: bool) -> void:
	match flag_name:
		"fight":
			auto_fight = enabled
		"work":
			auto_work = enabled
		"home":
			auto_home = enabled
	_recompute_active(false)


func toggle_flag(flag_name: String) -> bool:
	match flag_name:
		"fight":
			auto_fight = not auto_fight
			_recompute_active(false)
			return auto_fight
		"work":
			auto_work = not auto_work
			_recompute_active(false)
			return auto_work
		"home":
			auto_home = not auto_home
			_recompute_active(false)
			return auto_home
	return false


func clear_all_on_manual_input() -> bool:
	var had_any: bool = auto_fight or auto_work or auto_home or active_mode != Mode.NONE
	if not had_any:
		return false
	auto_fight = false
	auto_work = false
	auto_home = false
	active_mode = Mode.NONE
	mode_changed.emit(active_mode)
	return true


func resolve_priority(has_enemy: bool, has_work_target: bool, is_near_dusk_or_low_hp: bool) -> Mode:
	if auto_home and is_near_dusk_or_low_hp:
		return Mode.HOME
	if auto_home:
		return Mode.HOME
	if auto_fight and has_enemy:
		return Mode.FIGHT
	if auto_work and has_work_target:
		return Mode.WORK
	return Mode.NONE


func compute_steering(player_pos: Vector2, hearth_pos: Vector2, enemy_pos: Vector2, has_enemy: bool, work_pos: Vector2, has_work: bool, is_dusk_or_low_hp: bool) -> Dictionary:
	var next_mode: Mode = resolve_priority(has_enemy, has_work, is_dusk_or_low_hp)
	if next_mode != active_mode:
		active_mode = next_mode
		mode_changed.emit(active_mode)

	match active_mode:
		Mode.HOME:
			var diff: Vector2 = hearth_pos - player_pos
			if diff.length() < 18.0:
				return {"mode": Mode.HOME, "dir": Vector2.ZERO, "action": "rest"}
			return {"mode": Mode.HOME, "dir": diff.normalized(), "action": ""}
		Mode.FIGHT:
			var diff: Vector2 = enemy_pos - player_pos
			if diff.length() <= 30.0:
				return {"mode": Mode.FIGHT, "dir": Vector2.ZERO, "action": "attack"}
			return {"mode": Mode.FIGHT, "dir": diff.normalized(), "action": ""}
		Mode.WORK:
			var diff: Vector2 = work_pos - player_pos
			if diff.length() <= 26.0:
				return {"mode": Mode.WORK, "dir": Vector2.ZERO, "action": "interact"}
			return {"mode": Mode.WORK, "dir": diff.normalized(), "action": ""}
	return {"mode": Mode.NONE, "dir": Vector2.ZERO, "action": ""}


func _recompute_active(has_any_hint: bool) -> void:
	var nm: Mode = resolve_priority(has_any_hint, has_any_hint, auto_home)
	if nm != active_mode:
		active_mode = nm
		mode_changed.emit(active_mode)
