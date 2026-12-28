extends Control

## Golden Sunrise Victory Screen (UI-12 + UI-08 Victory Ribbon) for Tidewood v1.0.0.
## Triggered when all 3 Apex Bosses are defeated OR the Tier 3 Coastal Lighthouse is lit.

signal continue_exploring

@onready var banner_lbl: Label = $TopRibbon/BannerLabel
@onready var stats_card: PanelContainer = $BottomWrap/VBox/StatsCard
@onready var stats_lbl: Label = $BottomWrap/VBox/StatsCard/StatsLabel
@onready var continue_btn: Button = $BottomWrap/VBox/BtnRow/ContinueBtn
@onready var menu_btn: Button = $BottomWrap/VBox/BtnRow/MenuBtn


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stats_card.add_theme_stylebox_override("panel", TidewoodUITheme.make_parchment_style(10.0, 6.0, Color(1.0, 0.97, 0.92, 0.94)))
	TidewoodUITheme.style_label(banner_lbl, 12, TidewoodUITheme.COL_INK, 0)
	TidewoodUITheme.style_parchment_label(stats_lbl, 7)
	TidewoodUITheme.style_small_button(continue_btn, TidewoodUITheme.COL_GOLD, true, 12.0, 3.0)
	TidewoodUITheme.style_small_button(menu_btn, TidewoodUITheme.COL_BRASS, false, 12.0, 3.0)
	continue_btn.add_theme_constant_override("outline_size", 3)
	menu_btn.add_theme_constant_override("outline_size", 3)
	continue_btn.add_theme_font_size_override("font_size", 6)
	menu_btn.add_theme_font_size_override("font_size", 6)

	continue_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		visible = false
		continue_exploring.emit()
	)
	menu_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	)


func open_victory() -> void:
	stats_lbl.text = "Hero: %s   ·   Days Survived: %d   ·   Homestead: Tier %d\nApex Bosses: %d/3   ·   Landmarks Restored: %d/4   ·   Tide-Coins: %d" % [
		str(GameConfig.get_active_hero()["name"]),
		TimeManager.day,
		SaveManager.homestead_tier,
		SaveManager.bosses_defeated.size(),
		SaveManager.landmarks_restored.size(),
		SaveManager.coins,
	]
	visible = true
	AudioManager.play_victory_fanfare()
