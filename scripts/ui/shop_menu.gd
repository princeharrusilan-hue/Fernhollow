extends Control
## Shop menu
## Opened by talking to a shopkeeper at the counter. Buy tab lists today's stock with icon,
## name and price (greyed out when you can't afford it); Sell tab lists what the shop buys
## from your inventory. Choose a quantity with the - / + buttons or Left / Right keys.
## Keys: Up/Down choose, Left/Right quantity, E or Enter buy/sell, Tab switch tab, Esc close.

signal closed

const UI = preload("res://scripts/ui/ui_kit.gd")
const W := 426.0
const H := 242.0

var shop_id := ""
var _tab := 0                  # 0 = buy, 1 = sell
var _rows: Array = []          # [{"entry" or "item", "button"}]
var _sel := 0
var _qty := 1
var _panel: NinePatchRect
var _keeper: TextureRect
var _keeper_name: Label
var _hours: Label
var _title: Label
var _money: Label
var _tab_buy: Button
var _tab_sell: Button
var _list: VBoxContainer
var _scroll: ScrollContainer
var _d_icon: TextureRect
var _d_name: Label
var _d_desc: Label
var _d_qty: Label
var _d_total: Label
var _act: Button
var _msg: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UI.dim())
	_panel = UI.box(Rect2((480 - W) / 2.0, (270 - H) / 2.0 - 6, W, H))
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	var wood := UI.box(Rect2(4, 8, W - 8, 53), UI.BOX_DARK)
	_panel.add_child(wood)
	var frame := UI.box(Rect2(11, 12, 48, 47), "res://assets/interface/oak_button.png")
	_panel.add_child(frame)
	_keeper = UI.icon(null, Vector2(42, 42))
	_keeper.position = Vector2(3, 2)
	frame.add_child(_keeper)
	_title = UI.heading("", 18, UI.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	_title.position = Vector2(67, 23)
	_title.size = Vector2(259, 19)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_panel.add_child(_title)
	_keeper_name = UI.label("", 10, UI.PAPER)
	_keeper_name.position = Vector2(67, 43)
	_panel.add_child(_keeper_name)
	var coin := UI.icon(preload("res://assets/sunnyside/deco/coin.png"), Vector2(13, 13))
	coin.position = Vector2(W - 85, 34)
	_panel.add_child(coin)
	_money = UI.label("", 10, UI.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	_money.position = Vector2(W - 71, 35)
	_money.size = Vector2(55, 13)
	_panel.add_child(_money)
	UI.artwork(_panel, preload("res://assets/interface/market_awning.png"), Vector2(0, -2))

	_tab_buy = UI.button("Buy", Vector2(50, 14))
	_tab_buy.position = Vector2(9, 63)
	_tab_buy.toggle_mode = true
	_tab_buy.pressed.connect(func(): _set_tab(0))
	_panel.add_child(_tab_buy)
	_tab_sell = UI.button("Sell", Vector2(50, 14))
	_tab_sell.position = Vector2(61, 63)
	_tab_sell.toggle_mode = true
	_tab_sell.pressed.connect(func(): _set_tab(1))
	_panel.add_child(_tab_sell)

	var list_bg := UI.box(Rect2(8, 82, 217, H - 91), UI.BOX_WHITE)
	_panel.add_child(list_bg)
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(12, 86)
	_scroll.size = Vector2(209, H - 123)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(204, 0)
	_list.add_theme_constant_override("separation", 1)
	_scroll.add_child(_list)

	_hours = UI.prose("", 9, UI.INK_SOFT)
	_hours.position = Vector2(17, H - 28)
	_hours.size = Vector2(198, 13)
	_panel.add_child(_hours)

	# details on the right
	var dx := 231.0
	var dbox := UI.box(Rect2(dx, 65, W - dx - 8, H - 74), UI.BOX_WHITE)
	_panel.add_child(dbox)
	_d_icon = UI.icon(null, Vector2(32, 32))
	_d_icon.position = Vector2(dx + 8, 72)
	_panel.add_child(_d_icon)
	_d_name = UI.heading("", 12, UI.LEAF_INK, HORIZONTAL_ALIGNMENT_LEFT)
	_d_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_d_name.position = Vector2(dx + 45, 73)
	_d_name.size = Vector2(W - dx - 62, 28)
	_panel.add_child(_d_name)
	_d_desc = UI.prose("", 10)
	_d_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_d_desc.position = Vector2(dx + 10, 109)
	_d_desc.size = Vector2(W - dx - 28, 52)
	_panel.add_child(_d_desc)

	var minus := UI.button("-", Vector2(18, 14))
	minus.position = Vector2(dx + 11, 163)
	minus.pressed.connect(func(): _change_qty(-1))
	_panel.add_child(minus)
	_d_qty = UI.label("1", 10, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_d_qty.position = Vector2(dx + 32, 164)
	_d_qty.size = Vector2(30, 12)
	_panel.add_child(_d_qty)
	var plus := UI.button("+", Vector2(18, 14))
	plus.position = Vector2(dx + 63, 163)
	plus.pressed.connect(func(): _change_qty(1))
	_panel.add_child(plus)
	_d_total = UI.label("", 10, UI.INK)
	_d_total.position = Vector2(dx + 88, 164)
	_d_total.size = Vector2(70, 12)
	_panel.add_child(_d_total)
	_act = UI.button("Buy", Vector2(W - dx - 32, 20))
	_act.position = Vector2(dx + 12, 184)
	_act.pressed.connect(_do_action)
	_panel.add_child(_act)
	_msg = UI.label("", 10, UI.RED)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.position = Vector2(dx + 12, 209)
	_msg.size = Vector2(W - dx - 30, 20)
	_panel.add_child(_msg)

	var hint := UI.prose("Tab  Buy / Sell", 9, UI.INK_SOFT)
	hint.position = Vector2(126, 66)
	_panel.add_child(hint)

	Game.money_changed.connect(_on_money)


func _on_money(_m: int) -> void:
	_refresh_money()


func open_shop(id: String) -> void:
	shop_id = id
	var s := Shops.shop(id)
	_title.text = str(s.get("name", "Shop"))
	var keeper_id := str(s.get("keeper", ""))
	_keeper.texture = UI.portrait(keeper_id)
	_hours.text = "%s – %s" % [Clock.format_hhmm(int(s.open)), Clock.format_hhmm(int(s.close))] if s.has("open") and s.has("close") else ""
	_keeper_name.text = Data.npc_name(keeper_id) if keeper_id != "" else ""
	_tab_sell.visible = float(s.get("buy_rate", 0.0)) > 0.0
	_refresh_money()
	_set_tab(0)


func _refresh_money() -> void:
	_money.text = "%sg" % Story._commas(Game.money)


func _set_tab(t: int) -> void:
	if t == 1 and not _tab_sell.visible:
		t = 0
	_tab = t
	_tab_buy.set_pressed_no_signal(t == 0)
	_tab_sell.set_pressed_no_signal(t == 1)
	_act.text = "Buy" if t == 0 else "Sell"
	_sel = 0
	_build_rows()


func _build_rows() -> void:
	for c in _list.get_children():
		c.queue_free()
	_rows.clear()
	if _tab == 0:
		for e in Shops.stock(shop_id):
			_add_row({"entry": e}, Shops.entry_icon(e), Shops.entry_name(e), int(e.get("price", 0)), "")
	else:
		var seen := {}
		for s in Inventory.slots:
			if s == null or seen.has(s.id):
				continue
			seen[s.id] = true
			var price := Shops.sell_price(shop_id, str(s.id))
			if price > 0:
				_add_row({"item": str(s.id)}, Data.item_icon(str(s.id)), Data.item_name(str(s.id)), price, "x%d" % Inventory.count(str(s.id)))
	if _rows.is_empty():
		var l := UI.label("Nothing to sell." if _tab == 1 else "Nothing in stock today.", 10, UI.INK_SOFT)
		_list.add_child(l)
	_sel = clampi(_sel, 0, maxi(0, _rows.size() - 1))
	_select(_sel, true)


func _add_row(data: Dictionary, tex: Texture2D, name: String, price: int, extra: String) -> void:
	var b := Button.new()
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(204, 20)
	b.focus_mode = Control.FOCUS_ALL
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("f9ebcb") if _rows.size() % 2 == 0 else Color("f1dab0")
	paper.border_width_bottom = 1
	paper.border_color = Color("dcc399")
	b.add_theme_stylebox_override("normal", paper)
	var highlight := paper.duplicate() as StyleBoxFlat
	highlight.bg_color = Color("f3cd85")
	highlight.border_width_left = 3
	highlight.border_color = Color("98612f")
	for state in ["focus", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, highlight)
	var hb := HBoxContainer.new()
	hb.position = Vector2(3, 2)
	hb.size = Vector2(198, 16)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)
	hb.add_child(UI.icon(tex, Vector2(16, 16)))
	var n := UI.label(name + ("  " + extra if extra != "" else ""), 10, UI.INK)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(n)
	var p := UI.label("%dg" % price, 10, UI.INK, HORIZONTAL_ALIGNMENT_RIGHT)
	p.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.custom_minimum_size = Vector2(44, 16)
	hb.add_child(p)
	var index := _rows.size()
	b.focus_entered.connect(func(): _select(index, false))
	b.pressed.connect(func():
		_select(index, false)
		_do_action())
	_list.add_child(b)
	data["button"] = b
	data["price"] = price
	_rows.append(data)
	if _tab == 0 and Game.money < price:
		b.self_modulate = Color("ded4bb")


func _select(i: int, grab: bool) -> void:
	if _rows.is_empty():
		_d_icon.texture = null
		_d_name.text = ""
		_d_desc.text = ""
		_d_total.text = ""
		_act.disabled = true
		return
	if i != _sel:
		_qty = 1
	_sel = clampi(i, 0, _rows.size() - 1)
	for index in _rows.size():
		_rows[index].button.set_pressed_no_signal(index == _sel)
	var r: Dictionary = _rows[_sel]
	if grab:
		r.button.call_deferred("grab_focus")
	if r.has("entry"):
		var e: Dictionary = r.entry
		_d_icon.texture = Shops.entry_icon(e)
		_d_name.text = Shops.entry_name(e)
		var desc := Shops.entry_desc(e)
		if not e.has("upgrade"):
			var have := Inventory.count(str(e.item))
			desc += "\n\nIn your bag: %d" % have
		_d_desc.text = desc
	else:
		var id := str(r.item)
		_d_icon.texture = Data.item_icon(id)
		_d_name.text = Data.item_name(id)
		_d_desc.text = str(Data.item(id).get("desc", "")) + "\n\nYou have: %d" % Inventory.count(id)
	_msg.text = ""
	_update_qty()


func _max_qty() -> int:
	if _rows.is_empty():
		return 1
	var r: Dictionary = _rows[_sel]
	if r.has("entry"):
		return Shops.max_qty(r.entry)
	return maxi(1, Inventory.count(str(r.item)))


func _change_qty(d: int) -> void:
	_qty = clampi(_qty + d, 1, _max_qty())
	_update_qty()
	Audio.play_sfx("select")


func _update_qty() -> void:
	if _rows.is_empty():
		return
	var r: Dictionary = _rows[_sel]
	_qty = clampi(_qty, 1, _max_qty())
	_d_qty.text = str(_qty)
	var total := int(r.price) * _qty
	_d_total.text = "= %dg" % total
	if _tab == 0:
		_act.disabled = Game.money < total
		_d_total.add_theme_color_override("font_color", UI.RED if Game.money < total else UI.INK)
	else:
		_act.disabled = false
		_d_total.add_theme_color_override("font_color", UI.INK)


func _do_action() -> void:
	if _rows.is_empty():
		return
	var r: Dictionary = _rows[_sel]
	var err := ""
	if _tab == 0:
		err = Shops.buy(shop_id, r.entry, _qty)
	else:
		err = Shops.sell(shop_id, str(r.item), _qty)
	if err != "":
		_msg.text = err
		Audio.play_sfx("error")
		return
	Audio.play_sfx("buy")
	var keep := _sel
	_qty = 1
	_build_rows()
	if not _rows.is_empty():
		_select(clampi(keep, 0, _rows.size() - 1), true)
	_msg.add_theme_color_override("font_color", UI.LEAF_INK)
	_msg.text = "Thank you!"


func close() -> void:
	closed.emit()


func _input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed():
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		close()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
		_change_qty(-1)
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
		_change_qty(1)
	elif event.is_action_pressed("interact"):
		_do_action()
	elif event is InputEventKey and event.keycode == KEY_TAB:
		_set_tab(1 - _tab)
	else:
		return
	get_viewport().set_input_as_handled()
