extends Control
## HUD
## Clock, date, season and money in the top-right corner, the energy bar in the bottom-right,
## the 10-slot hotbar along the bottom, and short notification messages.

const UI = preload("res://scripts/ui/ui_kit.gd")
const VW := 480.0
const VH := 270.0
const SLOT := 22
const GAP := 2

var _date: Label
var _time: Label
var _weather: TextureRect
var _level_badge: NinePatchRect
var _level_label: Label
var _money: Label
var _mail: Label
var _energy_fill: ColorRect
var _energy_label: Label
var _slots: Array = []        # [{box, icon, qty}]
var _select_frame: TextureRect
var _held_name: Label
var _held_timer := 0.0
var _toasts: VBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# --- clock panel (top right)
	var clock := UI.box(Rect2(VW - 109, 4, 105, 57))
	add_child(clock)
	var band := UI.box(Rect2(3, 3, 99, 17), UI.BOX_DARK)
	clock.add_child(band)
	_date = UI.label("", 10, UI.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_date.position = Vector2(1, 2)
	_date.size = Vector2(98, 12)
	band.add_child(_date)
	UI.artwork(clock, preload("res://assets/interface/weather_window.png"), Vector2(6, 20))
	_weather = UI.icon(null, Vector2(15, 15))
	_weather.position = Vector2(15, 22)
	clock.add_child(_weather)
	_time = UI.label("", 10, UI.INK, HORIZONTAL_ALIGNMENT_RIGHT)
	_time.position = Vector2(40, 23)
	_time.size = Vector2(56, 13)
	clock.add_child(_time)
	var coin := UI.icon(load("res://assets/sunnyside/deco/coin.png"), Vector2(10, 10))
	coin.position = Vector2(44, 39)
	clock.add_child(coin)
	_money = UI.label("", 10, UI.LEAF_INK, HORIZONTAL_ALIGNMENT_RIGHT)
	_money.position = Vector2(54, 37)
	_money.size = Vector2(42, 12)
	clock.add_child(_money)
	_mail = UI.label("New mail!", 10, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_mail.position = Vector2(VW - 96, 63)
	_mail.size = Vector2(88, 10)
	_mail.add_theme_color_override("font_outline_color", UI.INK)
	_mail.add_theme_constant_override("outline_size", 2)
	add_child(_mail)

	# --- energy bar (bottom right)
	var ebox := UI.box(Rect2(VW - 18, VH - 78, 14, 74), UI.BOX_DARK)
	add_child(ebox)
	var back := ColorRect.new()
	back.color = Color("2d3c32")
	back.position = Vector2(4, 4)
	back.size = Vector2(6, 66)
	ebox.add_child(back)
	_energy_fill = ColorRect.new()
	_energy_fill.color = UI.GREEN
	ebox.add_child(_energy_fill)
	_energy_label = UI.label("E", 10, UI.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_energy_label.position = Vector2(VW - 20, VH - 90)
	_energy_label.size = Vector2(18, 10)
	_energy_label.add_theme_color_override("font_outline_color", UI.INK)
	_energy_label.add_theme_constant_override("outline_size", 2)
	add_child(_energy_label)

	# --- hotbar (bottom centre)
	var count := Inventory.HOTBAR
	var bar_w := count * SLOT + (count - 1) * GAP + 8
	var bar := UI.box(Rect2((VW - bar_w) / 2.0, VH - 30, bar_w, 28))
	add_child(bar)
	for i in count:
		var b := UI.box(Rect2(4 + i * (SLOT + GAP), 3, SLOT, SLOT), UI.POCKET)
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.gui_input.connect(_on_slot_input.bind(i))
		bar.add_child(b)
		var ic := UI.icon(null, Vector2(16, 16))
		ic.position = Vector2(3, 3)
		b.add_child(ic)
		var q := UI.prose("", 9, UI.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
		q.position = Vector2(0, 12)
		q.size = Vector2(SLOT - 1, 10)
		q.add_theme_color_override("font_outline_color", UI.INK)
		q.add_theme_constant_override("outline_size", 2)
		b.add_child(q)
		var n := UI.prose(str((i + 1) % 10), 8, UI.INK)
		n.position = Vector2(2, 1)
		n.add_theme_color_override("font_outline_color", UI.PAPER)
		n.add_theme_constant_override("outline_size", 1)
		b.add_child(n)
		_slots.append({"box": b, "icon": ic, "qty": q})
	_select_frame = TextureRect.new()
	_select_frame.texture = load("res://assets/generated/ui/tile_cursor.png")
	_select_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_select_frame.size = Vector2(SLOT, SLOT)
	_select_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(_select_frame)

	_held_name = UI.label("", 10, UI.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_held_name.position = Vector2(0, VH - 44)
	_held_name.size = Vector2(VW, 12)
	_held_name.add_theme_color_override("font_outline_color", UI.INK)
	_held_name.add_theme_constant_override("outline_size", 3)
	add_child(_held_name)

	# --- notifications (left)
	_toasts = VBoxContainer.new()
	_toasts.position = Vector2(5, 26)
	_toasts.size = Vector2(162, 0)
	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toasts)

	# farming level badge, top-left corner
	_level_badge = UI.box(Rect2(4, 4, 67, 18), UI.BOX_DARK)
	add_child(_level_badge)
	_level_label = UI.label("", 10, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_level_label.position = Vector2(2, 4)
	_level_label.size = Vector2(63, 12)
	_level_badge.add_child(_level_label)

	Game.money_changed.connect(_on_money)
	Game.energy_changed.connect(_on_energy)
	Game.message.connect(toast)
	Game.picked_up.connect(_on_pickup)
	Progress.changed.connect(_refresh_level)
	Progress.leveled.connect(func(_l): _refresh_level())
	Clock.time_changed.connect(_on_time)
	Inventory.changed.connect(_refresh_slots)
	Inventory.selected_changed.connect(_on_selected)
	Story.mail_changed.connect(_refresh_mail)
	Weather.changed.connect(func(_w): _refresh_weather())
	_refresh_all()


func _on_money(_m: int) -> void:
	_refresh_money()


func _on_energy(_e: int, _mx: int) -> void:
	_refresh_energy()


func _on_time(_m: int) -> void:
	_refresh_clock()


func _refresh_all() -> void:
	_refresh_clock()
	_refresh_money()
	_refresh_energy()
	_refresh_slots()
	_refresh_mail()
	_refresh_weather()
	_refresh_level()
	_on_selected(Inventory.selected, false)


func _refresh_weather() -> void:
	if _weather:
		_weather.texture = Weather.icon_tex()
		_weather.tooltip_text = Weather.label()


func _refresh_level() -> void:
	if _level_label:
		_level_label.text = "Farm Lv %d" % Progress.level


## Shows a pickup popup (icon + text) that floats up and fades near the player.
func _on_pickup(id: String, qty: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.position = Vector2(VW / 2.0 - 30, VH - 70)
	row.z_index = 5
	add_child(row)
	row.add_child(UI.icon(Data.item_icon(id), Vector2(14, 14)))
	var l := UI.label("+%d %s" % [qty, Data.item_name(id)], 10, UI.WHITE)
	l.add_theme_color_override("font_outline_color", UI.INK)
	l.add_theme_constant_override("outline_size", 3)
	row.add_child(l)
	var tw := row.create_tween()
	tw.set_parallel(true)
	tw.tween_property(row, "position:y", row.position.y - 18.0, 1.1)
	tw.tween_property(row, "modulate:a", 0.0, 1.1).set_delay(0.5)
	tw.chain().tween_callback(row.queue_free)


func _refresh_clock() -> void:
	_date.text = "%s  %s" % [Clock.date_text(), Clock.season_name()]
	_time.text = Clock.time_text()


func _refresh_money() -> void:
	_money.text = "%sg" % Story._commas(Game.money)


func _refresh_energy() -> void:
	var r := clampf(float(Game.energy) / float(maxi(1, Game.max_energy)), 0.0, 1.0)
	var h := 66.0 * r
	_energy_fill.position = Vector2(4, 4 + 66.0 - h)
	_energy_fill.size = Vector2(6, h)
	_energy_fill.color = UI.GREEN if r > 0.5 else (UI.GOLD if r > 0.2 else UI.RED)


func _refresh_mail() -> void:
	_mail.visible = Story.unread_count() > 0


func _refresh_slots() -> void:
	for i in _slots.size():
		var s = Inventory.slots[i]
		var ui: Dictionary = _slots[i]
		if s == null:
			ui.icon.texture = null
			ui.qty.text = ""
		else:
			ui.icon.texture = Data.item_icon(str(s.id))
			ui.qty.text = str(s.qty) if int(s.qty) > 1 else ""
	_show_held_name()


func _on_selected(i: int, show_name := true) -> void:
	for index in _slots.size():
		_slots[index].box.texture = load(UI.SELECTED if i == index else UI.POCKET)
	_select_frame.position = Vector2(4 + i * (SLOT + GAP), 3)
	if show_name:
		_show_held_name()


func _show_held_name() -> void:
	var id := Inventory.held_id()
	_held_name.text = Data.item_name(id) if id != "" else ""
	_held_name.modulate.a = 1.0
	_held_timer = 1.6


func _on_slot_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Inventory.select(i)
		accept_event()


func _process(delta: float) -> void:
	if _held_timer > 0.0:
		_held_timer -= delta
		if _held_timer < 0.5:
			_held_name.modulate.a = maxf(0.0, _held_timer / 0.5)


## Shows a short message on the left that fades out after a few seconds.
func toast(text: String) -> void:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UI.style(UI.BOX_WHITE, 5))
	var l := UI.prose(text, 9, UI.INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(150, 0)
	card.add_child(l)
	_toasts.add_child(card)
	while _toasts.get_child_count() > 3:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var tw := card.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(card, "modulate:a", 0.0, 0.8)
	tw.tween_callback(card.queue_free)
