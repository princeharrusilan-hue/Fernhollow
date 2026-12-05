extends Control
## Tobin's fair stall. A round is three timed throws, one at each marked peg.

signal closed

const UI = preload("res://scripts/ui/ui_kit.gd")
const BOARD := preload("res://assets/generated/lantern_fair/toss_counter.png")
const RING := preload("res://assets/generated/lantern_fair/rope_ring.png")
const PEGS := [58.0, 210.0, 134.0]
const FLIGHT_TIME := 0.65
enum Phase { AIM, FLIGHT, LANDED, FINISHED }

var _phase := Phase.AIM
var _throw := 0
var _score := 0
var _aim_x := 20.0
var _sweep := 0.0
var _time := 0.0
var _hit := false
var _target: Polygon2D
var _ring: TextureRect
var _board: TextureRect
var _readout: Label
var _message: Label
var _button: Button


func _ready() -> void:
	add_child(UI.dim())
	var panel := UI.box(Rect2(83, 29, 314, 212))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	UI.nameplate(panel, Rect2(4, 4, 306, 24), "Tobin's Ring Toss")
	_readout = UI.label("", 10, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_readout.position = Vector2(10, 30)
	_readout.size = Vector2(294, 16)
	panel.add_child(_readout)
	_board = UI.artwork(panel, BOARD, Vector2(23, 50))
	_target = Polygon2D.new()
	_target.polygon = PackedVector2Array([Vector2(-4, -6), Vector2(4, -6), Vector2(0, 0)])
	_target.color = Color("ffdd84")
	_board.add_child(_target)
	_ring = UI.artwork(_board, RING, Vector2.ZERO)
	_message = UI.prose("", 10, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_message.position = Vector2(8, 140)
	_message.size = Vector2(298, 27)
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_message)
	_button = UI.button("Throw", Vector2(102, 23))
	_button.position = Vector2(44, 177)
	_button.pressed.connect(_act)
	panel.add_child(_button)
	var leave := UI.button("Back", Vector2(102, 23))
	leave.position = Vector2(168, 177)
	leave.pressed.connect(func(): closed.emit())
	panel.add_child(leave)
	_start_round()


func _start_round() -> void:
	_throw = 0
	_score = 0
	_sweep = 0.0
	_button.text = "Throw"
	_prepare_throw()
	_button.grab_focus()


func _prepare_throw() -> void:
	_phase = Phase.AIM
	_button.disabled = false
	_target.show()
	_target.position = Vector2(PEGS[_throw], 30)
	_readout.text = "Throw %d of 3    •    %d landed" % [_throw + 1, _score]
	if Game.has_flag("fair_ring_prize_%d" % Clock.year):
		_message.text = "Line up with the marked peg. Can you land all three?"
	else:
		_message.text = "Line up with the marked peg. Land two rings to win 25g."
	_aim()


func _aim() -> void:
	# A constant-speed sweep gives all three pegs the same timing window.
	_aim_x = 20.0 + pingpong(_sweep, 228.0)
	_ring.position = Vector2(roundf(_aim_x) - 11, 67)


func _process(delta: float) -> void:
	match _phase:
		Phase.AIM:
			_sweep += delta * 102.0
			_aim()
		Phase.FLIGHT:
			_time += delta
			var t := minf(1.0, _time / FLIGHT_TIME)
			var landing := 40.0 if _hit else 53.0
			var end_x := float(PEGS[_throw]) if _hit else _aim_x
			var x := lerpf(_aim_x, end_x, t)
			var y := lerpf(72.0, landing, t) - sin(t * PI) * 39.0
			_ring.position = Vector2(roundf(x) - 11, roundf(y) - 5)
			if t >= 1.0:
				_land()
		Phase.LANDED:
			_time += delta
			if _time >= 0.8:
				_throw += 1
				_prepare_throw()


func _act() -> void:
	if _phase == Phase.FINISHED:
		_start_round()
	elif _phase == Phase.AIM:
		_hit = absf(_aim_x - float(PEGS[_throw])) <= 10.0
		_time = 0.0
		_phase = Phase.FLIGHT
		_button.disabled = true
		Audio.play_sfx("fair_rope_swing")


func _land() -> void:
	if _hit:
		_score += 1
		Audio.play_sfx("fair_peg_hit")
	else:
		Audio.play_sfx("fair_ring_drop")
	_message.text = "Right around the peg!" if _hit else "Just wide!"
	_readout.text = "Throw %d of 3    •    %d landed" % [_throw + 1, _score]
	_time = 0.0
	if _throw + 1 < PEGS.size():
		_phase = Phase.LANDED
		return
	_phase = Phase.FINISHED
	_target.hide()
	_button.text = "Play again"
	_button.disabled = false
	_button.grab_focus()
	var prize_key := "fair_ring_prize_%d" % Clock.year
	if _score >= 2 and not Game.has_flag(prize_key):
		Game.set_flag(prize_key)
		Game.add_money(25)
		_message.text = "Tobin tips his cap. You won the 25g fair prize!"
	elif _score >= 2:
		_message.text = "Another winning round! You've collected this year's prize."
	else:
		_message.text = "Tobin gathers the rings. There's time for another go."


func _input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_act()
	elif not (event is InputEventMouseButton) and event.is_action_pressed("ui_accept"):
		# Enter and Space also work while focus returns from the airborne throw.
		var focused := get_viewport().gui_get_focus_owner()
		if focused == null or focused == _button:
			get_viewport().set_input_as_handled()
			_act()
