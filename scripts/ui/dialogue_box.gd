extends Control
## DialogueBox
## The box at the bottom of the screen: portrait on the left, name tag, and text that types
## itself out. Press E, Space, Enter or click to finish the line / go to the next one.
## Choices appear as buttons above the box. Driven by the Dialogue autoload.

const UI = preload("res://scripts/ui/ui_kit.gd")
const VW := 480.0
const VH := 270.0
const CHARS_PER_SEC := 45.0

signal _advanced
signal _chosen(index: int)

var _panel: NinePatchRect
var _portrait_frame: NinePatchRect
var _portrait: TextureRect
var _name_tag: NinePatchRect
var _name: Label
var _text: Label
var _arrow: TextureRect
var _choices_box: NinePatchRect
var _choices: VBoxContainer

var _typing := false
var _shown := 0.0
var _mode := ""      # "line" or "choice"
var _time := 0.0
var _blip := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	_panel = UI.box(Rect2(14, VH - 84, VW - 28, 80))
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.gui_input.connect(_on_panel_input)
	add_child(_panel)

	var paper := UI.box(Rect2(6, 6, VW - 40, 68), UI.BOX_WHITE)
	_panel.add_child(paper)
	_portrait_frame = UI.box(Rect2(6, 6, 68, 68), UI.BOX_DARK)
	_panel.add_child(_portrait_frame)
	_portrait = UI.icon(null, Vector2(64, 64))
	_portrait.position = Vector2(2, 2)
	_portrait_frame.add_child(_portrait)

	_name_tag = UI.box(Rect2(17, VH - 99, 86, 18), "res://assets/interface/oak_button.png")
	add_child(_name_tag)
	_name = UI.heading("", 12, Color("703d32"), HORIZONTAL_ALIGNMENT_CENTER)
	_name.position = Vector2(1, 2)
	_name.size = Vector2(84, 12)
	_name_tag.add_child(_name)

	_text = UI.prose("")
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_panel.add_child(_text)

	_arrow = UI.icon(load("res://assets/sunnyside/ui/indicator.png"), Vector2(8, 6))
	_arrow.position = Vector2(VW - 28 - 16, 80 - 12)
	_panel.add_child(_arrow)

	_choices_box = UI.box(Rect2(VW - 284, VH - 84 - 69, 270, 65))
	_choices_box.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_choices_box)
	_choices = VBoxContainer.new()
	_choices.position = Vector2(5, 5)
	_choices.size = Vector2(260, 0)
	_choices_box.add_child(_choices)
	_choices_box.visible = false


func _setup(speaker: String, text: String, emotion: String) -> void:
	visible = true
	var tex: Texture2D = UI.portrait(speaker, emotion) if speaker != "" else null
	_portrait_frame.visible = tex != null
	_portrait.texture = tex
	_name_tag.visible = speaker != ""
	_name.text = Data.npc_name(speaker) if speaker != "" else ""
	var left := 83.0 if tex != null else 14.0
	_text.position = Vector2(left, 11)
	_text.size = Vector2(VW - 28 - left - 14, 63)
	_text.text = text
	_text.visible_characters = 0
	_shown = 0.0
	_typing = true
	_arrow.visible = false


## Shows one line and waits until the player presses a key.
func show_line(speaker: String, text: String, emotion := "neutral") -> void:
	_mode = "line"
	_choices_box.visible = false
	_setup(speaker, text, emotion)
	await _advanced


## Shows a question with buttons and returns the chosen index.
func show_choice(speaker: String, prompt: String, emotion: String, options: Array) -> int:
	_mode = "choice"
	_setup(speaker, prompt, emotion)
	for c in _choices.get_children():
		_choices.remove_child(c)
		c.queue_free()
	var h := 10 + options.size() * 20
	_choices_box.size = Vector2(270, h)
	_choices_box.position = Vector2(VW - 284, VH - 86 - h)
	var buttons: Array = []
	for i in options.size():
		var b := UI.button(str(options[i]), Vector2(260, 18))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func(): _chosen.emit(i))
		_choices.add_child(b)
		buttons.append(b)
	_choices_box.visible = true
	if not buttons.is_empty():
		buttons[0].call_deferred("grab_focus")
	var idx: int = await _chosen
	_choices_box.visible = false
	return idx


func hide_box() -> void:
	visible = false
	_choices_box.visible = false
	_mode = ""


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	if _typing:
		_shown += CHARS_PER_SEC * Settings.text_speed * delta
		var total := _text.get_total_character_count()
		_text.visible_characters = int(_shown)
		if int(_shown) / 3 != _blip:
			_blip = int(_shown) / 3
			Audio.play_sfx("text_blip")
		if int(_shown) >= total:
			_finish_typing()
	elif _mode == "line":
		_arrow.visible = true
		_arrow.position.y = 80 - 12 + sin(_time * 6.0) * 1.5


func _finish_typing() -> void:
	_typing = false
	_text.visible_characters = -1


func _confirm_pressed(event: InputEvent) -> bool:
	if event.is_echo():
		return false
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or event.is_action_pressed("use_tool"):
		return true
	return false


func _input(event: InputEvent) -> void:
	if not visible or _mode == "":
		return
	if _mode == "line":
		if _confirm_pressed(event):
			get_viewport().set_input_as_handled()
			if _typing:
				_finish_typing()
			else:
				_advanced.emit()
	elif _mode == "choice":
		if _typing and _confirm_pressed(event):
			get_viewport().set_input_as_handled()
			_finish_typing()
		elif event.is_action_pressed("interact") and not event.is_echo():
			# E presses the highlighted answer (Enter/Space/click work through the buttons).
			var f := get_viewport().gui_get_focus_owner()
			if f is Button and _choices.is_ancestor_of(f):
				get_viewport().set_input_as_handled()
				f.emit_signal("pressed")


func _on_panel_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _mode == "line":
		accept_event()
		if _typing:
			_finish_typing()
		else:
			_advanced.emit()
