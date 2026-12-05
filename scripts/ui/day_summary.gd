extends Control
## Morning summary: what the shipping bin sold overnight, plus any news
## (season change, withered crops, passing out). E or Enter continues.

signal closed

const UI = preload("res://scripts/ui/ui_kit.gd")

var _list: VBoxContainer
var _opened_at := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for layer in ["dawn", "valley", "meadow"]:
		var scene_layer := Sprite2D.new()
		scene_layer.centered = false
		scene_layer.texture = load("res://assets/generated/title/%s.png" % layer)
		add_child(scene_layer)
	add_child(UI.dim(0.48))
	var p := UI.artwork(self, preload("res://assets/interface/shipping_receipt.png"), Vector2(85, 14))
	var nameplate := UI.heading("Shipping receipt", 16, UI.LEAF_INK, HORIZONTAL_ALIGNMENT_RIGHT)
	nameplate.position = Vector2(143, 8)
	nameplate.size = Vector2(151, 17)
	p.add_child(nameplate)
	var date := UI.label("%s, %s %d · Year %d" % [Clock.weekday_name(true), Clock.season_name(), Clock.day, Clock.year], 10, UI.INK_SOFT, HORIZONTAL_ALIGNMENT_RIGHT)
	date.position = Vector2(114, 26)
	date.size = Vector2(180, 12)
	p.add_child(date)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(16, 48)
	scroll.size = Vector2(278, 150)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(scroll)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(268, 0)
	scroll.add_child(_list)
	var cont := UI.button("Continue (E)", Vector2(120, 16))
	cont.position = Vector2(95, 212)
	cont.pressed.connect(close)
	p.add_child(cont)
	cont.call_deferred("grab_focus")
	_opened_at = Time.get_ticks_msec()


## sold = result of Farm.sell_bin(); notes = list of strings.
func setup(sold: Dictionary, notes: Array) -> void:
	var wrow := HBoxContainer.new()
	wrow.add_theme_constant_override("separation", 4)
	var wicon := Weather.icon_tex()
	if wicon:
		wrow.add_child(UI.icon(wicon, Vector2(14, 14)))
	wrow.add_child(UI.label("Today: %s" % Weather.label(), 10, UI.INK))
	_list.add_child(wrow)
	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 4)
	var ficon := Weather.icon_tex(Weather.tomorrow)
	if ficon:
		frow.add_child(UI.icon(ficon, Vector2(12, 12)))
	frow.add_child(UI.label("Tomorrow's forecast: %s" % Weather.label(Weather.tomorrow), 10, UI.INK_SOFT))
	_list.add_child(frow)
	_list.add_child(UI.label(" ", 4))
	_list.add_child(UI.heading("Shipped overnight", 13, UI.LEAF_INK, HORIZONTAL_ALIGNMENT_LEFT))
	var lines: Array = sold.get("lines", [])
	if lines.is_empty():
		_list.add_child(UI.label("Nothing was in the shipping bin.", 10, UI.INK_SOFT))
	for l in lines:
		var row := HBoxContainer.new()
		row.add_child(UI.icon(Data.item_icon(str(l.id)), Vector2(14, 14)))
		var tag := "  [%s]" % str(l.mastery) if l.has("mastery") else ""
		var n := UI.label("%s  x%d  (%dg each)%s" % [Data.item_name(str(l.id)), int(l.qty), int(l.each), tag], 10, UI.INK)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(n)
		row.add_child(UI.label("%dg" % int(l.total), 10, UI.INK))
		_list.add_child(row)
	_list.add_child(UI.label("Total earned: %sg" % Story._commas(int(sold.get("total", 0))), 10, UI.LEAF_INK))
	_list.add_child(UI.label("Money: %sg" % Story._commas(Game.money), 10, UI.INK))
	_list.add_child(UI.label(" ", 4))
	var bar := Progress.level_bar()
	_list.add_child(UI.label("Farming: Level %d  (%d/%d XP)" % [Progress.level, int(bar[0]), int(bar[1])], 10, UI.INK))
	_list.add_child(UI.label("Ribbons: %d / %d" % [Progress.ribbon_count(), Progress.total_ribbons()], 10, UI.INK_SOFT))
	if not notes.is_empty():
		_list.add_child(UI.label(" ", 4))
		for n in notes:
			var l := UI.label(str(n), 10, UI.INK_SOFT)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(266, 0)
			_list.add_child(l)


func close() -> void:
	closed.emit()


func _input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed() or Time.get_ticks_msec() - _opened_at < 400:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close()
