extends Control
## Shows one of Grandpa's letters on a sheet of paper. E, Enter, Esc or a click closes it.

signal closed

const UI = preload("res://scripts/ui/ui_kit.gd")

var _title: Label
var _body: Label
var _opened_at := 0
var _scroll: ScrollContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var d := UI.dim(0.6)
	d.gui_input.connect(_on_click)
	add_child(d)
	var paper := UI.artwork(self, preload("res://assets/interface/letter_stock.png"), Vector2(58, 9))
	paper.mouse_filter = Control.MOUSE_FILTER_STOP
	paper.gui_input.connect(_on_click)
	_title = UI.heading("", 16, Color("774837"), HORIZONTAL_ALIGNMENT_LEFT)
	_title.position = Vector2(23, 13)
	_title.size = Vector2(260, 19)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	paper.add_child(_title)
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(23, 45)
	_scroll.size = Vector2(314, 168)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paper.add_child(_scroll)
	_body = UI.prose("")
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_body)
	_scroll.focus_mode = Control.FOCUS_ALL
	_scroll.call_deferred("grab_focus")
	_scroll.gui_input.connect(_on_click)
	var hint := UI.prose("Scroll to read    E  Close", 9, UI.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	hint.position = Vector2(80, 230)
	hint.size = Vector2(320, 10)
	add_child(hint)
	_opened_at = Time.get_ticks_msec()


func show_letter(id: String) -> void:
	var l := Story.letter(id)
	_title.text = str(l.get("title", "A letter"))
	_body.text = Dialogue.format(str(l.get("body", "")))


func close() -> void:
	closed.emit()


func _on_click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and Time.get_ticks_msec() - _opened_at > 300:
		accept_event()
		close()


func _input(event: InputEvent) -> void:
	if not event.is_pressed():
		return
	if event.is_action_pressed("ui_down", true) or event.is_action_pressed("ui_up", true):
		_scroll.scroll_vertical += 16 if event.is_action_pressed("ui_down", true) else -16
		get_viewport().set_input_as_handled()
		return
	if event.is_echo() or Time.get_ticks_msec() - _opened_at < 300:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
