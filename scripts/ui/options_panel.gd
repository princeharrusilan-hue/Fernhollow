extends Control
## Reusable options panel (volume, music, sound, fullscreen, text speed).
## Embedded in the pause/game menu's Options tab and shown from the title screen.
## Call build(width) after adding it to the tree.

const UI = preload("res://scripts/ui/ui_kit.gd")

var _rows := {}
var _segments: Array[ColorRect] = []


func build(width := 300.0) -> void:
	var y := 0
	_row("Master volume", "volume", width, y, func(): Settings.set_master_volume(Settings.master_volume - 0.1),
		func(): Settings.set_master_volume(Settings.master_volume + 0.1)); y += 22
	_toggle("Music", "music", width, y, func(): Settings.set_music_on(not Settings.music_on)); y += 22
	_toggle("Sound effects", "sfx", width, y, func(): Settings.set_sfx_on(not Settings.sfx_on)); y += 22
	_toggle("Fullscreen", "fullscreen", width, y, func(): Settings.toggle_fullscreen()); y += 22
	_cycle("Text speed", "text", width, y, func(): Settings.cycle_text_speed()); y += 22
	custom_minimum_size = Vector2(width, y)
	_refresh()


func _label_row(title: String, width: float, y: int) -> void:
	var divider := ColorRect.new()
	divider.color = Color("d5be96")
	divider.position = Vector2(0, y + 18)
	divider.size = Vector2(width, 1)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(divider)
	var l := UI.label(title, 10, UI.INK)
	l.position = Vector2(0, y + 3)
	l.size = Vector2(width * 0.55, 12)
	add_child(l)


func _row(title: String, key: String, width: float, y: int, dec: Callable, inc: Callable) -> void:
	_label_row(title, width, y)
	var minus := UI.button("-", Vector2(16, 16))
	minus.position = Vector2(width - 120, y)
	minus.pressed.connect(func(): dec.call(); _refresh())
	add_child(minus)
	var val := UI.label("", 10, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	val.position = Vector2(width - 58, y + 3)
	val.size = Vector2(36, 12)
	for i in 10:
		var segment := ColorRect.new()
		segment.mouse_filter = Control.MOUSE_FILTER_IGNORE
		segment.position = Vector2(width - 100 + i * 4, y + 5)
		segment.size = Vector2(3, 7)
		add_child(segment)
		_segments.append(segment)
	add_child(val)
	var plus := UI.button("+", Vector2(16, 16))
	plus.position = Vector2(width - 18, y)
	plus.pressed.connect(func(): inc.call(); _refresh())
	add_child(plus)
	_rows[key] = val


func _toggle(title: String, key: String, width: float, y: int, act: Callable) -> void:
	_label_row(title, width, y)
	var b := UI.button("", Vector2(56, 16))
	b.position = Vector2(width - 58, y)
	b.toggle_mode = true
	b.tooltip_text = title
	b.pressed.connect(func(): act.call(); _refresh())
	add_child(b)
	_rows[key] = b


func _cycle(title: String, key: String, width: float, y: int, act: Callable) -> void:
	_label_row(title, width, y)
	var b := UI.button("", Vector2(118, 16))
	b.position = Vector2(width - 120, y)
	b.tooltip_text = title
	b.pressed.connect(func(): act.call(); _refresh())
	add_child(b)
	_rows[key] = b


func _refresh() -> void:
	if _rows.has("volume"):
		_rows["volume"].text = "%d%%" % int(round(Settings.master_volume * 100.0))
		for i in _segments.size():
			_segments[i].color = UI.LEAF_INK if i < roundi(Settings.master_volume * 10.0) else Color("b89b74")
	if _rows.has("music"):
		_rows["music"].set_pressed_no_signal(Settings.music_on)
		_rows["music"].text = "On" if Settings.music_on else "Off"
	if _rows.has("sfx"):
		_rows["sfx"].set_pressed_no_signal(Settings.sfx_on)
		_rows["sfx"].text = "On" if Settings.sfx_on else "Off"
	if _rows.has("fullscreen"):
		_rows["fullscreen"].set_pressed_no_signal(Settings.fullscreen)
		_rows["fullscreen"].text = "On" if Settings.fullscreen else "Off"
	if _rows.has("text"):
		_rows["text"].text = Settings.text_speed_name()
