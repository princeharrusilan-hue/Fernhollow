extends Node2D
## Installed on the town map for Autumn 7. The counters remain set up for the
## whole day; their activities and the sky follow the calendar's opening hours.

const UI = preload("res://scripts/ui/ui_kit.gd")
const PAPER := preload("res://assets/generated/lantern_fair/paper_lanterns.png")
const PAPERS := ["Marigold", "Rose", "Sage"]
const DUSK_FLIGHT_TIME := 19 * 60
const PROMPTS := {"lantern": "Fold a lantern", "bakery": "Honey buns", "rings": "Ring toss", "hearth": "Wishing hearth"}

var stations := {}  # Cell-centred positions from the town's physical stall footprints.
var is_open := false
var _map: Node2D
var _flights := Node2D.new()
var _hint: Label
var _until_next := 0.0
var _rng := RandomNumberGenerator.new()
var _halo := GradientTexture2D.new()
var _light := CanvasItemMaterial.new()


class PaperFlight extends Sprite2D:
	var start := Vector2.ZERO
	var age := 0.0
	var duration := 8.0
	var height := 96.0
	var wind := 20.0
	var phase := 0.0
	var halo: Sprite2D

	func travel(delta: float) -> void:
		age += delta
		var t := clampf(age / duration, 0.0, 1.0)
		var sway := (sin(phase + t * TAU * 1.3) - sin(phase)) * 4.0
		position = (start + Vector2(wind * t + sway, -height * t)).round()
		modulate.a = smoothstep(0.0, 0.045, t) * (1.0 - smoothstep(0.72, 1.0, t))
		halo.modulate.a = 0.65 + sin(phase + age * 4.0) * 0.12
		if age >= duration:
			queue_free()


func open_site(map: Node2D) -> void:
	_map = map
	_rng.randomize()
	_flights.z_index = 13
	add_child(_flights)
	_halo.width = 37
	_halo.height = 37
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1, 0.5)
	_halo.gradient = Gradient.new()
	_halo.gradient.colors = PackedColorArray([Color("ffd07eaa"), Color("e59b5800")])
	_light.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_hint = UI.label("", 10, Color("fff1c5"), HORIZONTAL_ALIGNMENT_CENTER)
	_hint.size = Vector2(130, 15)
	_hint.add_theme_color_override("font_outline_color", Color("43303d"))
	_hint.add_theme_constant_override("outline_size", 3)
	_hint.z_index = 18
	_hint.hide()
	add_child(_hint)
	Clock.ten_minutes.connect(_update_hours)
	_update_hours(Clock.minutes)


func _update_hours(minute: int) -> void:
	var active := Clock.festival_running()
	if active and minute == DUSK_FLIGHT_TIME and not Game.has_flag("fair_evening_flight_%d" % Clock.year):
		Game.notify("Gather at the stone hearth for the evening lantern flight.")
	if is_open == active:
		return
	is_open = active
	_flights.visible = active
	if is_open:
		for i in 4:
			_ambient(float(i + 1) / 6.0)
		_until_next = 2.3
	else:
		for flight in _flights.get_children():
			flight.queue_free()


func _process(delta: float) -> void:
	if _map == null:
		return
	for flight in _flights.get_children():
		flight.travel(delta)
	if is_open:
		_until_next -= delta
		if _until_next <= 0.0:
			_ambient()
			_until_next = _rng.randf_range(2.5, 4.2)
	_hint.hide()
	if Game.is_locked() or World.busy:
		return
	var player = _map.player
	var entry: Dictionary = _map.interact_at(player.target_cell())
	if entry.get("type") == "fair_booth" and _map.npc_in_front(player.position, Vector2(player.facing)).is_empty():
		var label_text: String = PROMPTS.get(str(entry.activity), "")
		if entry.activity == "hearth" and _evening_flight_ready():
			label_text = "Evening lantern flight"
		_hint.text = "E  " + (label_text if is_open else "Fair hours")
		_hint.position = player.position.round() + Vector2(-65, -42)
		_hint.show()


func _ambient(age_fraction := 0.0) -> void:
	var from: Vector2 = stations["hearth"]
	from += Vector2(_rng.randf_range(-86, 36), _rng.randf_range(-20, 0))
	_launch(from, _rng.randi_range(0, 2), age_fraction)


func _launch(at: Vector2, colour: int, age_fraction := 0.0) -> void:
	var lamp := PaperFlight.new()
	lamp.texture = PAPER
	lamp.hframes = 3
	lamp.frame = colour
	lamp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lamp.start = at
	lamp.duration = _rng.randf_range(8.5, 11.0)
	lamp.height = _rng.randf_range(96.0, 125.0)
	lamp.wind = _rng.randf_range(18.0, 45.0)
	lamp.phase = _rng.randf_range(0.0, TAU)
	lamp.halo = Sprite2D.new()
	lamp.halo.texture = _halo
	lamp.halo.material = _light
	lamp.halo.show_behind_parent = true
	lamp.add_child(lamp.halo)
	_flights.add_child(lamp)
	lamp.travel(lamp.duration * age_fraction)


## Hattie's letter scene already holds the dialogue and cutscene locks.
func ceremony(at: Vector2) -> void:
	Audio.play_sfx("fair_lantern_rise")
	_launch(at, 0)
	for i in 5:
		await get_tree().create_timer(0.26).timeout
		var offset := Vector2([-22, 25, -38, 41, 12][i], [0, -4, 3, -6, 7][i])
		_launch(at + offset, (i + 1) % 3)
	await get_tree().create_timer(1.7).timeout


func visit(activity: String) -> void:
	if not is_open:
		var festival := Clock.festival_today()
		await Dialogue.narrate("The stall sign gives the fair hours: %s to %s." % [
			Clock.format_hhmm(festival.start), Clock.format_hhmm(festival.end)])
		return
	match activity:
		"lantern":
			await _fold_paper()
		"bakery":
			await _bakery()
		"rings":
			World.game.open_menu("ring_toss")
		"hearth":
			await _visit_hearth()


func _fold_paper() -> void:
	var pick := await Dialogue.choose("wren", "#happy Here, pinch these corners together. Which paper would you like?",
		PAPERS + ["Maybe later"])
	if pick < 0 or pick >= PAPERS.size():
		return
	Game.flags["fair_folded_lantern"] = {"year": Clock.year, "colour": pick}
	Audio.play_sfx("letter")
	await Dialogue.say("wren", "#happy A " + PAPERS[pick].to_lower() + " lantern. Take it to the stone hearth on the east side of the square.")


func _bakery() -> void:
	var key := "fair_honey_bun_%d" % Clock.year
	if Game.has_flag(key):
		await Dialogue.say("odette", "#happy Found the honey in the middle? That's the best bite.")
		return
	var pick := await Dialogue.choose("odette", "#happy One warm honey bun for every fairgoer. Shall I wrap yours?", ["Take a bun", "Maybe later"])
	if pick != 0:
		return
	if Inventory.add("honey_bun", 1) != 0:
		await Dialogue.say("odette", "No room in your bag? I'll keep one on the tray for you.")
		return
	Game.set_flag(key)
	Audio.play_sfx("gift")
	Game.pickup("honey_bun", 1)


func _evening_flight_ready() -> bool:
	return is_open and Clock.minutes >= DUSK_FLIGHT_TIME and not Game.has_flag("fair_evening_flight_%d" % Clock.year)


func _visit_hearth() -> void:
	if _evening_flight_ready():
		var pick := await Dialogue.choose("hattie", "#happy See them waiting by the stalls? Give us the word and we'll send them up together.",
			["Start the evening flight", "Use the hearth on my own", "Maybe later"])
		if pick == 0:
			Game.lock("fair_flight")
			Game.set_flag("fair_evening_flight_%d" % Clock.year)
			Audio.play_sfx("shop_bell")
			_launch(_map.player.position + Vector2(0, -15), 0)
			var stalls := ["lantern", "bakery", "rings"]
			for wave in 2:
				for i in stalls.size():
					await get_tree().create_timer(0.24).timeout
					var at: Vector2 = stations[stalls[i]]
					_launch(at + Vector2(12 * wave, -24), (wave + i) % 3)
			await get_tree().create_timer(1.8).timeout
			Game.unlock("fair_flight")
			return
		if pick != 1:
			return
	await _wish()


func _wish() -> void:
	var paper: Dictionary = Game.flags.get("fair_folded_lantern", {})
	if int(paper.get("year", 0)) != Clock.year:
		await Dialogue.narrate("Warm air rises from the stone hearth. Wren has paper for folding lanterns at the green stall. The town gathers here after 7 PM for the evening flight.")
		return
	var pick := await Dialogue.choose("", "Your folded paper opens in the warm air. What wish will it carry?",
		["A good year for {farm}", "For someone I miss", "Keep my lantern"])
	if pick < 0 or pick > 1:
		return
	Game.flags.erase("fair_folded_lantern")
	Game.lock("fair_wish")
	Audio.play_sfx("fair_lantern_rise")
	_launch(_map.player.position + Vector2(0, -15), clampi(int(paper.colour), 0, 2))
	await get_tree().create_timer(1.5).timeout
	Game.unlock("fair_wish")
	if pick == 0:
		Game.notify(Dialogue.format("A wish for {farm} rises over the square."))
	else:
		Game.notify("Your lantern drifts toward the river.")
