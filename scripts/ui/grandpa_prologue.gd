extends ColorRect
## A bedside memory that plays before the first morning on a new farm.

signal finished

const UI = preload("res://scripts/ui/ui_kit.gd")

var _sequence: Tween
var _closing := false


func _ready() -> void:
	var speaker := UI.heading("Grandpa Ambrose", 12, UI.GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	$DialogueBand/Caption.add_child(speaker)
	var line := UI.prose("When you get there, lift the handle a little.\nThat farmhouse door always did stick.", 10, UI.PAPER)
	line.position.y = 16
	$DialogueBand/Caption.add_child(line)
	$DialogueBand/Skip.pressed.connect(_finish)
	$Room.resized.connect(_fit_room)
	_fit_room()

	modulate.a = 0.0
	$DialogueBand/Caption.modulate.a = 0.0
	_sequence = create_tween()
	_sequence.tween_property(self, "modulate:a", 1.0, 1.0)
	_sequence.tween_interval(1.2)
	_sequence.tween_property($DialogueBand/Caption, "modulate:a", 1.0, 0.6)
	_sequence.tween_interval(5.8)
	_sequence.tween_callback(_finish)


func _fit_room() -> void:
	var room: Control = $Room
	var bed: AnimatedSprite2D = $Room/Grandpa
	var frame_size := bed.sprite_frames.get_frame_texture(bed.animation, 0).get_size()
	var zoom := maxf(room.size.x / frame_size.x, room.size.y / frame_size.y)
	bed.scale = Vector2.ONE * zoom
	# Trim mostly the empty wall above the lamp and keep the quilt in view.
	var spare := room.size - frame_size * zoom
	bed.position = (spare * Vector2(0.5, 0.8)).round()


func _input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if _closing:
		return
	_closing = true
	_sequence.kill()
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.65)
	await fade.finished
	finished.emit()
