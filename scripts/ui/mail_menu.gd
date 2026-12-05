extends Control
## Mailbox
## Letters from villagers and the story. Unread letters are marked "new"; opening one hands
## over anything attached to it. Esc closes.

signal closed

const UI = preload("res://scripts/ui/ui_kit.gd")
const W := 400.0
const H := 226.0

var _list: VBoxContainer
var _from: Label
var _subject: Label
var _body: Label
var _attach: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UI.dim())
	var p := UI.box(Rect2((480 - W) / 2.0, (270 - H) / 2.0 - 6, W, H))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(p)
	UI.nameplate(p, Rect2(4, 4, W - 8, 22), "Mailbox", "Esc  Close")
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(8, 31)
	scroll.size = Vector2(130, H - 39)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(scroll)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(124, 0)
	scroll.add_child(_list)
	var paper := UI.box(Rect2(144, 30, W - 152, H - 38), UI.BOX_WHITE)
	p.add_child(paper)
	_from = UI.label("", 10, UI.INK_SOFT)
	_from.position = Vector2(152, 36)
	p.add_child(_from)
	_subject = UI.heading("", 12, UI.LEAF_INK, HORIZONTAL_ALIGNMENT_LEFT)
	_subject.position = Vector2(152, 48)
	p.add_child(_subject)
	var bscroll := ScrollContainer.new()
	bscroll.position = Vector2(152, 66)
	bscroll.size = Vector2(W - 168, H - 111)
	bscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(bscroll)
	_body = UI.prose("", 10)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(W - 176, 0)
	bscroll.add_child(_body)
	_attach = UI.label("", 10, UI.LEAF_INK)
	_attach.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_attach.position = Vector2(152, H - 41)
	_attach.size = Vector2(W - 168, 28)
	p.add_child(_attach)
	_build()


func _build() -> void:
	for c in _list.get_children():
		c.queue_free()
	var first: Button = null
	for i in Story.inbox.size():
		var e: Dictionary = Story.inbox[i]
		var m: Dictionary = Data.mail.get(e.id, {})
		var b := UI.button(("(new) " if not e.read else "") + str(m.get("subject", "Letter")), Vector2(122, 16))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.pressed.connect(_open.bind(i))
		b.focus_entered.connect(_open.bind(i))
		_list.add_child(b)
		if first == null:
			first = b
	if first:
		first.call_deferred("grab_focus")


func _open(i: int) -> void:
	var was_read: bool = Story.inbox[i].read
	var m := Story.open_mail(i)
	_from.text = "From: " + str(m.get("from", ""))
	_subject.text = str(m.get("subject", ""))
	_body.text = Dialogue.format(str(m.get("body", "")))
	var parts: Array = []
	for pair in m.get("items", []):
		parts.append("%s x%d" % [Data.item_name(str(pair[0])), int(pair[1])])
	if int(m.get("money", 0)) > 0:
		parts.append("%dg" % int(m.money))
	_attach.text = ("Attached: " + ", ".join(parts) + (" (added to your bag)" if not was_read else "")) if not parts.is_empty() else ""
	if not was_read:
		var btn: Button = _list.get_child(i)
		btn.text = str(m.get("subject", "Letter"))


func close() -> void:
	closed.emit()


func _input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed():
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close()
