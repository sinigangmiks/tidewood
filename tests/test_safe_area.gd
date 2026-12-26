extends GutTest

## Headless GUT tests for SafeAreaContainer inset math across 16:9 and 20:9 phones.


func test_desktop_fullscreen_returns_minimum_padding() -> void:
	var insets: Dictionary = SafeAreaContainer.compute_insets(
		Vector2(480.0, 270.0),
		Vector2(960.0, 540.0),
		Rect2i(0, 0, 960, 540),
		6.0, 4.0, 6.0, 4.0
	)
	assert_almost_eq(float(insets["left"]), 6.0, 0.01)
	assert_almost_eq(float(insets["top"]), 4.0, 0.01)
	assert_almost_eq(float(insets["right"]), 6.0, 0.01)
	assert_almost_eq(float(insets["bottom"]), 4.0, 0.01)


func test_notched_20_by_9_phone_scales_safe_area_insets() -> void:
	# Simulated 2400x1080 (20:9) Android phone with 96px left camera cutout & 48px gesture bar.
	var insets: Dictionary = SafeAreaContainer.compute_insets(
		Vector2(600.0, 270.0),
		Vector2(2400.0, 1080.0),
		Rect2i(96, 0, 2304, 1032),
		6.0, 4.0, 6.0, 4.0
	)
	assert_almost_eq(float(insets["left"]), 24.0, 0.01)
	assert_almost_eq(float(insets["bottom"]), 12.0, 0.01)
	assert_almost_eq(float(insets["right"]), 6.0, 0.01)
	assert_almost_eq(float(insets["top"]), 4.0, 0.01)


func test_extreme_cutout_is_clamped_safely() -> void:
	var insets: Dictionary = SafeAreaContainer.compute_insets(
		Vector2(600.0, 270.0),
		Vector2(2000.0, 900.0),
		Rect2i(600, 300, 800, 300),
		6.0, 4.0, 6.0, 4.0
	)
	assert_almost_eq(float(insets["left"]), 84.0, 0.01)
	assert_almost_eq(float(insets["right"]), 84.0, 0.01)
	assert_almost_eq(float(insets["top"]), 37.8, 0.01)
	assert_almost_eq(float(insets["bottom"]), 37.8, 0.01)
