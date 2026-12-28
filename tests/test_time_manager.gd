extends GutTest

## Headless GUT tests for TimeManager:
## 24h looped gradient wrap, phase boundaries, Day-5 Crimson Tide,
## lantern auto-ignite, and hour-stepping rest fast-forward.

var _tm: Node = null


func before_each() -> void:
	_tm = load("res://scripts/autoload/time_manager.gd").new()
	add_child_autofree(_tm)
	_tm.paused = true
	_tm.reset_clock(1, 10.5)


func test_cycle_gradient_wraps_seamlessly() -> void:
	var grad: Gradient = _tm.get_cycle_gradient()
	var c0: Color = grad.sample(0.0)
	var c1: Color = grad.sample(1.0)
	assert_true(c0.is_equal_approx(c1), "Gradient offset 0.0 must equal 1.0 for seamless 24h wrap.")
	assert_true(c0.is_equal_approx(Color("#283652")), "Midnight ambient color should be #283652.")
	assert_almost_eq(_tm.get_normalized_time(), 10.5 / 24.0, 0.0001)


func test_soft_cinematic_lighting_caps_and_vignette() -> void:
	_tm.jump_to(1, 11.0, false)
	assert_almost_eq(_tm.get_vignette_alpha(), 0.10, 0.01)
	assert_almost_eq(_tm.get_player_lantern_energy(), 0.0, 0.01)
	assert_true(_tm.get_hearth_light_energy() <= 0.22)

	_tm.jump_to(1, 22.0, false)
	assert_almost_eq(_tm.get_vignette_alpha(), 0.26, 0.01)
	assert_almost_eq(_tm.get_hearth_light_energy(), 1.30, 0.01)
	assert_almost_eq(_tm.get_player_lantern_energy(), 0.38, 0.01)

	_tm.jump_to(5, 22.0, true)
	assert_almost_eq(_tm.get_vignette_alpha(), 0.28, 0.01)
	assert_true(_tm.is_wet_weather())
	assert_almost_eq(_tm.get_hearth_light_energy() + _tm.get_player_lantern_energy(), 1.70, 0.01)


func test_phase_boundaries() -> void:
	assert_eq(_tm.compute_phase(4.99), _tm.Phase.NIGHT)
	assert_eq(_tm.compute_phase(5.0), _tm.Phase.DAWN)
	assert_eq(_tm.compute_phase(7.99), _tm.Phase.DAWN)
	assert_eq(_tm.compute_phase(8.0), _tm.Phase.DAY)
	assert_eq(_tm.compute_phase(16.99), _tm.Phase.DAY)
	assert_eq(_tm.compute_phase(17.0), _tm.Phase.DUSK)
	assert_eq(_tm.compute_phase(19.99), _tm.Phase.DUSK)
	assert_eq(_tm.compute_phase(20.0), _tm.Phase.NIGHT)
	assert_eq(_tm.compute_phase(0.0), _tm.Phase.NIGHT)
	assert_eq(_tm.compute_phase(24.0), _tm.Phase.NIGHT)


func test_lanterns_auto_ignite_at_1730_dusk() -> void:
	assert_false(_tm.compute_lanterns_lit(17.49))
	assert_true(_tm.compute_lanterns_lit(17.5))
	assert_true(_tm.compute_lanterns_lit(23.0))
	assert_true(_tm.compute_lanterns_lit(5.0))
	assert_false(_tm.compute_lanterns_lit(5.5))

	var lit_events: Array[bool] = []
	_tm.lanterns_should_ignite_changed.connect(func(lit: bool) -> void: lit_events.append(lit))
	_tm.jump_to(1, 17.25)
	_tm.advance_hours(0.30)
	assert_true(_tm.lanterns_lit)
	assert_eq(lit_events, [true])


func test_ten_real_minutes_per_day_and_midnight_wrap() -> void:
	var day_events: Array[int] = []
	_tm.day_changed.connect(func(d: int) -> void: day_events.append(d))
	_tm.jump_to(1, 23.0)
	# 600 real seconds = 24 game hours -> 25s = 1 game hour.
	assert_almost_eq(_tm.SECONDS_PER_DAY, 600.0, 0.001)
	_tm.advance_hours(1.0)
	assert_eq(_tm.day, 2)
	assert_almost_eq(_tm.current_hour, 0.0, 0.01)
	assert_eq(day_events, [2])


func test_day_5_crimson_tide_lifecycle() -> void:
	var started: Array[int] = []
	var ended: Array[int] = []
	_tm.crimson_tide_started.connect(func(d: int) -> void: started.append(d))
	_tm.crimson_tide_ended.connect(func(d: int) -> void: ended.append(d))

	assert_false(_tm.is_crimson_tide_day(4))
	assert_true(_tm.is_crimson_tide_day(5))
	assert_eq(_tm.get_crimson_tide_pips(), 1)

	_tm.jump_to(5, 19.5)
	assert_false(_tm.crimson_tide_active)
	assert_eq(_tm.get_crimson_tide_pips(), 5)

	_tm.advance_hours(0.6) # 20:06 Day 5 -> Crimson Tide begins!
	assert_true(_tm.crimson_tide_active)
	assert_eq(_tm.current_weather, _tm.WeatherState.STORM)
	assert_eq(started, [5])

	# Survive past midnight into Day 6 02:00 -> still active until Dawn
	_tm.advance_hours(5.9)
	assert_eq(_tm.day, 6)
	assert_true(_tm.crimson_tide_active)

	# Reach 05:00 Dawn Day 6 -> Crimson Tide ends cleanly
	_tm.advance_hours(3.1)
	assert_false(_tm.crimson_tide_active)
	assert_eq(ended, [6])


func test_rest_fast_forward_emits_every_skipped_hour() -> void:
	var passed_hours: Array[int] = []
	var day_events: Array[int] = []
	_tm.hour_passed.connect(func(h: int, _d: int) -> void: passed_hours.append(h))
	_tm.day_changed.connect(func(d: int) -> void: day_events.append(d))

	_tm.jump_to(1, 22.0)
	var advanced: int = _tm.rest_fast_forward(6.0)
	assert_eq(advanced, 8)
	assert_eq(_tm.day, 2)
	assert_almost_eq(_tm.current_hour, 6.0, 0.05)
	assert_eq(_tm.current_phase, _tm.Phase.DAWN)
	assert_eq(passed_hours, [23, 0, 1, 2, 3, 4, 5, 6])
	assert_eq(day_events, [2])
