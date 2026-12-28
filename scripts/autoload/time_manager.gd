extends Node

## Manages Tidewood's 24-hour coastal day-night cycle, tide phases, weather state,
## 5-day Crimson Tide schedule, looped CanvasModulate lighting gradient, and
## hour-stepping rest fast-forward.

enum Phase { DAWN, DAY, DUSK, NIGHT }
enum TideState { LOW, RISING, HIGH, FALLING }
enum WeatherState { CLEAR, FOG, RAIN, STORM }

signal minute_changed(hour: int, minute: int)
signal hour_passed(hour: int, day: int)
signal day_changed(new_day: int)
signal phase_changed(new_phase: Phase)
signal tide_changed(new_tide: TideState)
signal weather_changed(new_weather: WeatherState)
signal crimson_tide_started(day: int)
signal crimson_tide_ended(day: int)
signal lanterns_should_ignite_changed(lit: bool)

const SECONDS_PER_DAY: float = 600.0
const HOURS_PER_SECOND: float = 24.0 / SECONDS_PER_DAY
const CRIMSON_TIDE_INTERVAL: int = 5

const DAWN_START: float = 5.0
const DAY_START: float = 8.0
const DUSK_START: float = 17.0
const NIGHT_START: float = 20.0
const LANTERN_ON_HOUR: float = 17.5
const LANTERN_OFF_HOUR: float = 5.5

const COLOR_DAWN: Color = Color("#E6C5A8")
const COLOR_DAY_WARM: Color = Color("#FFFBF2")
const COLOR_DAY: Color = Color("#FFFFFF")
const COLOR_DUSK_EARLY: Color = Color("#EEA662")
const COLOR_DUSK_LATE: Color = Color("#7A6898")
const COLOR_NIGHT: Color = Color("#283652")
const COLOR_CRIMSON_TIDE: Color = Color("#542D3C")

var day: int = 1
var current_hour: float = 10.5
var time_scale: float = 1.0
var paused: bool = false

var current_phase: Phase = Phase.DAY
var current_tide: TideState = TideState.LOW
var current_weather: WeatherState = WeatherState.CLEAR
var crimson_tide_active: bool = false
var crimson_tide_forced: bool = false
var lanterns_lit: bool = false

var _last_emitted_minute: int = -1
var _last_whole_hour: int = 10
var _cycle_gradient: Gradient = null


func _ready() -> void:
	_cycle_gradient = _build_cycle_gradient()
	_sync_all_states(false)


func _process(delta: float) -> void:
	if paused or time_scale <= 0.0:
		return
	advance_hours(delta * HOURS_PER_SECOND * time_scale)


func reset_clock(start_day: int = 1, start_hour: float = 10.5) -> void:
	day = maxi(1, start_day)
	current_hour = wrapf(start_hour, 0.0, 24.0)
	time_scale = 1.0
	paused = false
	crimson_tide_forced = false
	_last_emitted_minute = -1
	_last_whole_hour = int(floor(current_hour))
	_sync_all_states(false)


func get_normalized_time() -> float:
	return wrapf(current_hour / 24.0, 0.0, 1.0)


func get_cycle_gradient() -> Gradient:
	if _cycle_gradient == null:
		_cycle_gradient = _build_cycle_gradient()
	return _cycle_gradient


func get_ambient_color() -> Color:
	var t: float = get_normalized_time()
	var base: Color = get_cycle_gradient().sample(t)
	if crimson_tide_active:
		base = base.lerp(COLOR_CRIMSON_TIDE, 0.88 if not crimson_tide_forced else 1.0)
	elif current_weather == WeatherState.FOG:
		base = base.lerp(Color(0.82, 0.88, 0.90, 1.0), 0.20)
	elif current_weather == WeatherState.RAIN:
		base = base.lerp(Color(0.68, 0.74, 0.84, 1.0), 0.26)
	elif current_weather == WeatherState.STORM:
		base = base.lerp(Color(0.54, 0.52, 0.66, 1.0), 0.34)
	return base


func get_sunbeam_alpha() -> float:
	if crimson_tide_active or current_weather == WeatherState.RAIN or current_weather == WeatherState.STORM:
		return 0.0
	if current_hour >= 8.0 and current_hour <= 16.5:
		return 0.12
	if current_hour >= 6.0 and current_hour < 8.0:
		return lerpf(0.0, 0.12, (current_hour - 6.0) / 2.0)
	if current_hour > 16.5 and current_hour < 18.0:
		return lerpf(0.12, 0.0, (current_hour - 16.5) / 1.5)
	return 0.0


func get_vignette_alpha() -> float:
	if crimson_tide_active:
		return 0.28
	match current_phase:
		Phase.NIGHT:
			return 0.26
		Phase.DUSK:
			return lerpf(0.10, 0.26, clampf((current_hour - DUSK_START) / 3.0, 0.0, 1.0))
		Phase.DAWN:
			return lerpf(0.24, 0.10, clampf((current_hour - DAWN_START) / 3.0, 0.0, 1.0))
		_:
			return 0.10


func is_wet_weather() -> bool:
	return current_weather == WeatherState.RAIN or current_weather == WeatherState.STORM or crimson_tide_active


func get_firefly_intensity() -> float:
	if current_weather == WeatherState.RAIN or current_weather == WeatherState.STORM:
		return 0.0
	if current_hour >= 19.5 or current_hour <= 4.5:
		return 1.0
	if current_hour >= 17.5 and current_hour < 19.5:
		return (current_hour - 17.5) / 2.0
	if current_hour > 4.5 and current_hour < 6.0:
		return 1.0 - (current_hour - 4.5) / 1.5
	return 0.0


func get_hearth_light_energy() -> float:
	if crimson_tide_active:
		return 1.32
	match current_phase:
		Phase.NIGHT:
			return 1.30
		Phase.DUSK:
			return lerpf(0.22, 1.30, clampf((current_hour - DUSK_START) / 3.0, 0.0, 1.0))
		Phase.DAWN:
			return lerpf(1.10, 0.22, clampf((current_hour - DAWN_START) / 3.0, 0.0, 1.0))
		_:
			return 0.18


func get_player_lantern_energy() -> float:
	if crimson_tide_active:
		return 0.38
	match current_phase:
		Phase.NIGHT:
			return 0.38
		Phase.DUSK:
			return lerpf(0.0, 0.38, clampf((current_hour - DUSK_START) / 3.0, 0.0, 1.0))
		Phase.DAWN:
			return lerpf(0.32, 0.0, clampf((current_hour - DAWN_START) / 3.0, 0.0, 1.0))
		_:
			return 0.0


func is_crimson_tide_day(check_day: int = -1) -> bool:
	var target: int = day if check_day < 0 else check_day
	return target > 0 and (target % CRIMSON_TIDE_INTERVAL) == 0


func get_crimson_tide_pips() -> int:
	var rem: int = day % CRIMSON_TIDE_INTERVAL
	return CRIMSON_TIDE_INTERVAL if rem == 0 else rem


func days_until_crimson_tide() -> int:
	var rem: int = day % CRIMSON_TIDE_INTERVAL
	return 0 if rem == 0 else (CRIMSON_TIDE_INTERVAL - rem)


func get_formatted_time() -> String:
	var total_minutes: int = int(floor(wrapf(current_hour, 0.0, 24.0) * 60.0)) % (24 * 60)
	var hh: int = total_minutes / 60
	var mm: int = total_minutes % 60
	return "%02d:%02d" % [hh, mm]


func get_phase_name() -> String:
	match current_phase:
		Phase.DAWN:
			return "Dawn"
		Phase.DAY:
			return "Day"
		Phase.DUSK:
			return "Dusk"
		Phase.NIGHT:
			return "Night"
	return "Day"


func compute_phase(hour: float) -> Phase:
	var h: float = wrapf(hour, 0.0, 24.0)
	if h >= DAWN_START and h < DAY_START:
		return Phase.DAWN
	if h >= DAY_START and h < DUSK_START:
		return Phase.DAY
	if h >= DUSK_START and h < NIGHT_START:
		return Phase.DUSK
	return Phase.NIGHT


func compute_tide(hour: float) -> TideState:
	var h: float = wrapf(hour, 0.0, 24.0)
	if h >= 8.0 and h < 15.0:
		return TideState.LOW
	if h >= 15.0 and h < 19.0:
		return TideState.RISING
	if h >= 19.0 or h < 2.0:
		return TideState.HIGH
	return TideState.FALLING


func compute_lanterns_lit(hour: float) -> bool:
	var h: float = wrapf(hour, 0.0, 24.0)
	return h >= LANTERN_ON_HOUR or h < LANTERN_OFF_HOUR


func set_crimson_tide_forced(forced: bool) -> void:
	crimson_tide_forced = forced
	_sync_all_states(true)


func set_weather(new_weather: WeatherState) -> void:
	if current_weather != new_weather:
		current_weather = new_weather
		weather_changed.emit(current_weather)


func jump_to(new_day: int, new_hour: float, force_crimson: bool = false) -> void:
	crimson_tide_forced = force_crimson
	var target_day: int = maxi(1, new_day)
	var day_diff: bool = target_day != day
	day = target_day
	current_hour = wrapf(new_hour, 0.0, 24.0)
	_last_whole_hour = int(floor(current_hour))
	_last_emitted_minute = -1
	if day_diff:
		day_changed.emit(day)
	_sync_all_states(true)
	_emit_minute_if_changed()


func advance_hours(delta_hours: float) -> void:
	if delta_hours <= 0.0:
		return
	var remaining: float = delta_hours
	# Step in chunks so large deltas never skip whole-hour boundaries or midnight wraps.
	while remaining > 0.0:
		var next_hour_mark: float = floor(current_hour) + 1.0
		var dist_to_hour: float = next_hour_mark - current_hour
		if dist_to_hour <= 0.00001:
			dist_to_hour = 1.0
		var step: float = minf(remaining, dist_to_hour)
		current_hour += step
		remaining -= step

		if current_hour >= 24.0 - 0.00001:
			current_hour = wrapf(current_hour, 0.0, 24.0)
			if current_hour < 0.00001:
				current_hour = 0.0
			day += 1
			_last_whole_hour = 0
			day_changed.emit(day)
			_sync_all_states(true)
			hour_passed.emit(0, day)
		else:
			var whole: int = int(floor(current_hour + 0.00001))
			if whole != _last_whole_hour:
				_last_whole_hour = whole
				_sync_all_states(true)
				hour_passed.emit(whole, day)
			else:
				_sync_all_states(true)

	_emit_minute_if_changed()


func rest_fast_forward(target_hour: float = 6.0) -> int:
	var target: float = wrapf(target_hour, 0.0, 24.0)
	var start_norm: float = wrapf(current_hour, 0.0, 24.0)
	var hours_to_advance: float = target - start_norm
	if hours_to_advance <= 0.05:
		hours_to_advance += 24.0
	var whole_steps: int = int(round(hours_to_advance))
	if whole_steps < 1:
		whole_steps = 1
	crimson_tide_forced = false

	# Align first partial hour cleanly, then step 1 full hour per iteration so every skipped hour fires.
	var first_whole_delta: float = (floor(current_hour) + 1.0) - current_hour
	if first_whole_delta > 0.001 and first_whole_delta < 1.0:
		advance_hours(first_whole_delta)
	var count: int = 1 if (first_whole_delta > 0.001 and first_whole_delta < 1.0) else 0
	var safety: int = 0
	while safety < 25:
		safety += 1
		var dist_remaining: float = wrapf(target - current_hour, 0.0, 24.0)
		if dist_remaining < 0.05:
			break
		if dist_remaining < 1.0:
			advance_hours(dist_remaining)
			break
		advance_hours(1.0)
		count += 1
	return count


func _should_crimson_tide_be_active() -> bool:
	if crimson_tide_forced:
		return true
	# Crimson Tide runs through the 5th night (20:00 Day 5 -> 05:00 Day 6).
	if is_crimson_tide_day(day) and current_hour >= NIGHT_START:
		return true
	if day > 1 and is_crimson_tide_day(day - 1) and current_hour < DAWN_START:
		return true
	return false


func _sync_all_states(emit_signals: bool) -> void:
	var new_phase: Phase = compute_phase(current_hour)
	if new_phase != current_phase:
		current_phase = new_phase
		if emit_signals:
			phase_changed.emit(current_phase)

	var new_tide: TideState = compute_tide(current_hour)
	if new_tide != current_tide:
		current_tide = new_tide
		if emit_signals:
			tide_changed.emit(current_tide)

	var should_crimson: bool = _should_crimson_tide_be_active()
	if should_crimson != crimson_tide_active:
		crimson_tide_active = should_crimson
		if crimson_tide_active:
			set_weather(WeatherState.STORM)
			if emit_signals:
				crimson_tide_started.emit(day)
		else:
			if current_weather == WeatherState.STORM:
				set_weather(WeatherState.CLEAR)
			if emit_signals:
				crimson_tide_ended.emit(day)

	var should_lit: bool = compute_lanterns_lit(current_hour) or crimson_tide_active
	if should_lit != lanterns_lit:
		lanterns_lit = should_lit
		if emit_signals:
			lanterns_should_ignite_changed.emit(lanterns_lit)


func _emit_minute_if_changed() -> void:
	var total_minutes: int = int(floor(wrapf(current_hour, 0.0, 24.0) * 60.0)) % (24 * 60)
	if total_minutes != _last_emitted_minute:
		_last_emitted_minute = total_minutes
		minute_changed.emit(total_minutes / 60, total_minutes % 60)


func _build_cycle_gradient() -> Gradient:
	var g := Gradient.new()
	# Exact looped endpoints: offset 0.0 and 1.0 are both COLOR_NIGHT (#283652).
	g.offsets = PackedFloat32Array([
		0.000,
		0.195,
		0.220,
		0.333,
		0.400,
		0.680,
		0.720,
		0.810,
		0.860,
		1.000,
	])
	g.colors = PackedColorArray([
		COLOR_NIGHT,
		COLOR_NIGHT,
		COLOR_DAWN,
		COLOR_DAY_WARM,
		COLOR_DAY,
		COLOR_DAY,
		COLOR_DUSK_EARLY,
		COLOR_DUSK_LATE,
		COLOR_NIGHT,
		COLOR_NIGHT,
	])
	return g
