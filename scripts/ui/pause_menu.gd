extends Control
## Pause menu (Esc). The game saves automatically when you sleep, so quitting loses only
## what happened since you last went to bed.

signal closed

const UI = preload("res://scripts/ui/ui_kit.gd")

var _controls: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UI.dim(0.55))
	var p := UI.box(Rect2(120, 60, 240, 150))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(p)
	UI.nameplate(p, Rect2(5, 5, 230, 24), "Paused")
	var v := VBoxContainer.new()
	v.position = Vector2(40, 35)
	v.size = Vector2(160, 77)
	p.add_child(v)
	var resume := UI.button("Resume", Vector2(160, 18))
	resume.pressed.connect(close)
	v.add_child(resume)
	var ctrl := UI.button("Controls", Vector2(160, 18))
	ctrl.pressed.connect(func():
		_controls.visible = not _controls.visible
		p.size.y = 208 if _controls.visible else 150
		p.position.y = 31 if _controls.visible else 60)
	v.add_child(ctrl)
	var title := UI.button("Quit to title", Vector2(160, 18))
	title.pressed.connect(_quit_title)
	v.add_child(title)
	var quit := UI.button("Quit game", Vector2(160, 18))
	quit.pressed.connect(func(): get_tree().quit())
	v.add_child(quit)
	var note := UI.prose("The game saves each night when you sleep.", 9, UI.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.position = Vector2(10, 122)
	note.size = Vector2(220, 14)
	p.add_child(note)
	_controls = UI.prose("WASD / arrows: move\nSpace / left click: use tool or item\nE: talk, interact, harvest, eat, pet animals\nG: give held item as a gift\n1-0 / wheel: hotbar   I: inventory   J: journal", 9, UI.INK)
	_controls.position = Vector2(17, 141)
	_controls.size = Vector2(208, 57)
	_controls.visible = false
	p.add_child(_controls)
	resume.call_deferred("grab_focus")


func _quit_title() -> void:
	closed.emit()
	World.quit_to_title()


func close() -> void:
	closed.emit()


func _input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed():
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
