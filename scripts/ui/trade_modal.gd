extends Control

## Carved UI-00 + UI-09 Trader Shop modal (Buy / Sell / Rare Stock).
## Zero flat solid-color panels or buttons.

signal closed
signal action_feedback(msg: String)

const TEX_COIN: Texture2D = preload("res://assets/art_sliced/ui/ui_09/r0_c3.png")

@onready var header_label: Label = $CenterContainer/Panel/HeaderLabel
@onready var close_btn: TextureButton = $CenterContainer/Panel/CloseBtn
@onready var portrait_tex: TextureRect = $CenterContainer/Panel/Pad/VBox/TopRow/PortraitFrame/Portrait
@onready var greeting_lbl: Label = $CenterContainer/Panel/Pad/VBox/TopRow/GreetingLbl
@onready var coin_lbl: Label = $CenterContainer/Panel/Pad/VBox/TopRow/CoinWrap/HBox/CoinLbl
@onready var coin_wrap: PanelContainer = $CenterContainer/Panel/Pad/VBox/TopRow/CoinWrap
@onready var tab_buy: Button = $CenterContainer/Panel/Pad/VBox/TabsRow/TabBuy
@onready var tab_sell: Button = $CenterContainer/Panel/Pad/VBox/TabsRow/TabSell
@onready var tab_rare: Button = $CenterContainer/Panel/Pad/VBox/TabsRow/TabRare
@onready var list_card: PanelContainer = $CenterContainer/Panel/Pad/VBox/ListCard
@onready var list_vbox: VBoxContainer = $CenterContainer/Panel/Pad/VBox/ListCard/Scroll/ListVBox
@onready var trader_switch_btn: Button = $CenterContainer/Panel/Pad/VBox/TopRow/SwitchTraderBtn

var _trader_id: String = "merchant"
var _active_tab: String = "buy"


func _ready() -> void:
	list_card.add_theme_stylebox_override("panel", TidewoodUITheme.make_parchment_style(6.0, 4.0))
	coin_wrap.add_theme_stylebox_override("panel", TidewoodUITheme.make_strip_style(6.0, 2.0))
	TidewoodUITheme.style_label(header_label, 9, TidewoodUITheme.COL_GOLD, 2)
	TidewoodUITheme.style_label(greeting_lbl, 6, TidewoodUITheme.COL_CREAM, 1)
	TidewoodUITheme.style_label(coin_lbl, 7, TidewoodUITheme.COL_GOLD, 2)
	TidewoodUITheme.style_brass_close_btn(close_btn)
	TidewoodUITheme.style_small_button(trader_switch_btn, TidewoodUITheme.COL_BRASS, false, 12.0, 2.0)
	trader_switch_btn.custom_minimum_size = Vector2(72, 22)
	trader_switch_btn.add_theme_font_size_override("font_size", 5)

	close_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		visible = false
		closed.emit()
	)
	trader_switch_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		_trader_id = "herbalist" if _trader_id == "merchant" else "merchant"
		_refresh()
	)
	tab_buy.pressed.connect(func() -> void: _switch_tab("buy"))
	tab_sell.pressed.connect(func() -> void: _switch_tab("sell"))
	tab_rare.pressed.connect(func() -> void: _switch_tab("rare"))
	SaveManager.coins_changed.connect(func(_c: int) -> void:
		if visible:
			_refresh()
	)


func open_trader(trader_id: String = "merchant", tab: String = "buy") -> void:
	_trader_id = trader_id if TraderCatalog.TRADERS.has(trader_id) else "merchant"
	_active_tab = tab
	_refresh()
	visible = true


func _switch_tab(tab: String) -> void:
	AudioManager.play_ui_tap()
	_active_tab = tab
	_refresh()


func _refresh() -> void:
	var tdata: Dictionary = TraderCatalog.TRADERS[_trader_id] as Dictionary
	header_label.text = str(tdata["name"])
	greeting_lbl.text = str(tdata["greeting"])
	portrait_tex.texture = load(str(tdata["portrait"])) as Texture2D
	coin_lbl.text = str(SaveManager.coins)
	trader_switch_btn.text = "Herbalist" if _trader_id == "merchant" else "Old Salt"

	TidewoodUITheme.style_small_button(tab_buy, TidewoodUITheme.COL_GOLD if _active_tab == "buy" else TidewoodUITheme.COL_BRASS, _active_tab == "buy", 6.0, 2.0)
	TidewoodUITheme.style_small_button(tab_sell, TidewoodUITheme.COL_GOLD if _active_tab == "sell" else TidewoodUITheme.COL_BRASS, _active_tab == "sell", 6.0, 2.0)
	TidewoodUITheme.style_small_button(tab_rare, TidewoodUITheme.COL_GOLD if _active_tab == "rare" else TidewoodUITheme.COL_BRASS, _active_tab == "rare", 6.0, 2.0)
	for tb in [tab_buy, tab_sell, tab_rare]:
		tb.add_theme_font_size_override("font_size", 6)

	for ch in list_vbox.get_children():
		ch.queue_free()

	var entries: Array = tdata.get(_active_tab, []) as Array
	for e_var in entries:
		var ed: Dictionary = e_var as Dictionary
		var row := _build_row(ed)
		list_vbox.add_child(row)


func _build_row(ed: Dictionary) -> Control:
	var item_id: String = str(ed["item"])
	var qty: int = int(ed["qty"])
	var price: int = int(ed["price"])
	var rare_id: String = str(ed.get("id", ""))
	var sold_out: bool = (not rare_id.is_empty() and bool(SaveManager.trader_bought_rare.get(rare_id, false)))

	var wrap := PanelContainer.new()
	wrap.add_theme_stylebox_override("panel", TidewoodUITheme.make_parchment_style(4.0, 2.0, Color(0.95, 0.90, 0.80, 1.0)))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	wrap.add_child(hb)

	var ic := TextureRect.new()
	ic.custom_minimum_size = Vector2(18, 18)
	ic.texture = load(RecipeCatalog.get_item_icon(item_id)) as Texture2D
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hb.add_child(ic)

	var name_lbl := Label.new()
	var owned: int = SaveManager.get_item_count(item_id)
	var label_txt: String = str(ed.get("label", RecipeCatalog.get_item_name(item_id)))
	name_lbl.text = "%dx %s (Bag: %d)" % [qty, label_txt, owned]
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TidewoodUITheme.style_parchment_label(name_lbl, 6)
	hb.add_child(name_lbl)

	var coin_ic := TextureRect.new()
	coin_ic.custom_minimum_size = Vector2(11, 11)
	coin_ic.texture = TEX_COIN
	coin_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hb.add_child(coin_ic)

	var p_lbl := Label.new()
	p_lbl.text = str(price)
	p_lbl.custom_minimum_size = Vector2(18, 0)
	TidewoodUITheme.style_parchment_label(p_lbl, 6, Color("#7A3E18"))
	hb.add_child(p_lbl)

	var act := Button.new()
	act.custom_minimum_size = Vector2(64, 22)
	act.add_theme_font_size_override("font_size", 5)
	if sold_out:
		act.text = "Owned"
		act.disabled = true
		TidewoodUITheme.style_small_button(act, TidewoodUITheme.COL_BRASS, false, 12.0, 2.0)
	elif _active_tab == "sell":
		act.text = "Sell"
		act.disabled = owned < qty
		TidewoodUITheme.style_small_button(act, TidewoodUITheme.COL_GOLD, owned >= qty, 12.0, 2.0)
		act.pressed.connect(func() -> void:
			AudioManager.play_craft_done()
			var res: Dictionary = TraderCatalog.sell_item(item_id, qty, price)
			action_feedback.emit("Sold %dx %s for %d coins!" % [qty, label_txt, price] if bool(res["ok"]) else str(res["reason"]))
			_refresh()
		)
	else:
		act.text = "Buy"
		act.disabled = SaveManager.coins < price
		TidewoodUITheme.style_small_button(act, TidewoodUITheme.COL_GOLD, SaveManager.coins >= price, 12.0, 2.0)
		act.pressed.connect(func() -> void:
			AudioManager.play_craft_done()
			var res: Dictionary = TraderCatalog.buy_item(item_id, qty, price, rare_id)
			action_feedback.emit("Bought %dx %s!" % [qty, label_txt] if bool(res["ok"]) else str(res["reason"]))
			_refresh()
		)
	hb.add_child(act)
	return wrap
