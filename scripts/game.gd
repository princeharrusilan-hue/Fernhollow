extends Node
## Game scene
## Holds the current map, the night-time darkening, the HUD, the dialogue box, menus and the
## black fade used between maps. World (autoload) drives everything; this script just provides
## the pieces and opens menus.
##
## Keys handled here: I = inventory, J = journal, Esc = pause, F1-F6 = debug helpers
## (turn them off with "debug_keys": false in data/config.json).

const UI = preload("res://scripts/ui/ui_kit.gd")
const MENUS := {
	"ring_toss": "res://scenes/ui/ring_toss.tscn",
	"inventory": "res://scenes/ui/inventory_menu.tscn",
	"shop": "res://scenes/ui/shop_menu.tscn",
	"mail": "res://scenes/ui/mail_menu.tscn",
	"calendar": "res://scenes/ui/calendar_menu.tscn",
	"pause": "res://scenes/ui/pause_menu.tscn",
	"letter": "res://scenes/ui/letter_view.tscn",
	"summary": "res://scenes/ui/day_summary.tscn",
	"ending": "res://scenes/ui/ending_card.tscn",
}
## These appear above the black fade (they are shown while the screen is dark).
const TOP_MENUS := ["summary", "ending"]

var map_holder: Node2D
var night: CanvasModulate
var ui_root: Control
var top_root: Control
var hud: Control
var dialogue_box: Control
var fader: ColorRect
var menu: Control = null
var rain: CPUParticles2D
var _flash: ColorRect
var _storm_acc := 0.0


func _ready() -> void:
	map_holder = Node2D.new()
	map_holder.name = "MapHolder"
	add_child(map_holder)

	night = CanvasModulate.new()
	add_child(night)

	var ui_layer := CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)
	ui_root = Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = UI.theme()
	ui_layer.add_child(ui_root)
	hud = load("res://scenes/ui/hud.tscn").instantiate()
	ui_root.add_child(hud)
	dialogue_box = load("res://scenes/ui/dialogue_box.tscn").instantiate()
	ui_root.add_child(dialogue_box)
	Dialogue.box = dialogue_box
	dialogue_box.visibility_changed.connect(_refresh_hud_visibility)

	# weather overlay: rain particles and a storm flash, above the map but below the UI
	var weather_layer := CanvasLayer.new()
	weather_layer.layer = 5
	add_child(weather_layer)
	_flash = ColorRect.new()
	_flash.color = Color(0.9, 0.95, 1.0, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weather_layer.add_child(_flash)
	rain = CPUParticles2D.new()
	rain.texture = _rain_drop_tex()
	rain.emitting = false
	rain.amount = 170
	rain.lifetime = 0.9
	rain.position = Vector2(240, -10)
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = Vector2(300, 6)
	rain.direction = Vector2(-0.25, 1)
	rain.spread = 0.0
	rain.gravity = Vector2(0, 600)
	rain.initial_velocity_min = 260.0
	rain.initial_velocity_max = 320.0
	rain.scale_amount_min = 1.0
	rain.scale_amount_max = 1.6
	weather_layer.add_child(rain)

	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 20
	add_child(fade_layer)
	fader = ColorRect.new()
	fader.color = Color.BLACK
	fader.set_anchors_preset(Control.PRESET_FULL_RECT)
	fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(fader)

	var top_layer := CanvasLayer.new()
	top_layer.layer = 30
	add_child(top_layer)
	top_root = Control.new()
	top_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	top_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_root.theme = UI.theme()
	top_layer.add_child(top_root)

	Clock.time_changed.connect(_on_time_changed)
	Weather.changed.connect(func(_w): _refresh_weather())
	World.on_game_ready(self)


func _exit_tree() -> void:
	if Dialogue.box == dialogue_box:
		Dialogue.box = null


# ------------------------------------------------------------------ map & lighting

func on_map_loaded(_m: Node) -> void:
	update_lighting()
	_refresh_weather()


## Builds a small light-blue droplet texture for the rain particles.
func _rain_drop_tex() -> Texture2D:
	var img := Image.create(2, 7, false, Image.FORMAT_RGBA8)
	for y in 7:
		var a := 0.75 - float(y) * 0.07
		for x in 2:
			img.set_pixel(x, y, Color(0.78, 0.86, 1.0, a))
	return ImageTexture.create_from_image(img)


## Turns rain on outdoors on wet days and sets its strength for rain vs storm.
func _refresh_weather() -> void:
	if rain == null:
		return
	var wet: bool = World.is_outdoor() and Weather.is_rain()
	rain.emitting = wet
	if wet:
		var storm: bool = Weather.today == "storm"
		rain.amount = 300 if storm else 170
		rain.initial_velocity_min = 320.0 if storm else 260.0
		rain.direction = Vector2(-0.5 if storm else -0.25, 1)
	update_lighting()


func _process(delta: float) -> void:
	if Weather.today == "storm" and World.is_outdoor() and not World.busy:
		_storm_acc -= delta
		if _storm_acc <= 0.0:
			_storm_acc = randf_range(6.0, 14.0)
			_lightning()


func _lightning() -> void:
	if _flash == null:
		return
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.5, 0.06)
	tw.tween_property(_flash, "color:a", 0.0, 0.5)


func _on_time_changed(_m: int) -> void:
	update_lighting()


## Darkens the screen in the evening (outdoors fully, indoors a little).
func update_lighting() -> void:
	var dusk := Data.hhmm_to_min(Data.cfg("dusk_start", 1800))
	var full := Data.hhmm_to_min(Data.cfg("night_full", 2100))
	var t := clampf(float(Clock.minutes - dusk) / float(maxi(1, full - dusk)), 0.0, 1.0)
	var night_col := Color(str(Data.cfg("night_color", "#6672b8")))
	if World.current_map and World.current_map.has_method("set_night"):
		World.current_map.set_night(t if World.is_outdoor() else 0.0)
	if not World.is_outdoor():
		t *= 0.35
	var base := Color.WHITE.lerp(night_col, t)
	if World.is_outdoor() and Weather.is_rain():
		base *= Weather.tint()
	night.color = base


# ------------------------------------------------------------------ fades

func fade_out(seconds := 0.3) -> void:
	var tw := create_tween()
	tw.tween_property(fader, "color:a", 1.0, seconds)
	await tw.finished


func fade_in(seconds := 0.3) -> void:
	var tw := create_tween()
	tw.tween_property(fader, "color:a", 0.0, seconds)
	await tw.finished


# ------------------------------------------------------------------ menus

## Opens a menu by name (see MENUS). Returns it, or null if another menu is open.
func open_menu(name: String) -> Control:
	if menu != null or not MENUS.has(name):
		return null
	var m: Control = load(MENUS[name]).instantiate()
	(top_root if name in TOP_MENUS else ui_root).add_child(m)
	menu = m
	hud.visible = false
	Game.lock("menu")
	Audio.play_sfx("menu_open")
	m.closed.connect(_on_menu_closed.bind(m))
	return m


func _refresh_hud_visibility() -> void:
	hud.visible = menu == null and not dialogue_box.visible


func _on_menu_closed(m: Control) -> void:
	if menu == m:
		menu = null
	_refresh_hud_visibility()
	m.queue_free()
	Game.unlock("menu")
	Audio.play_sfx("menu_close")
	Dialogue.closed_at_msec = Time.get_ticks_msec()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed():
		return
	if menu != null or Game.is_locked() or World.busy:
		return
	if event.is_action_pressed("inventory"):
		var m = open_menu("inventory")
		if m: m.show_tab(0)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("journal"):
		var m = open_menu("inventory")
		if m: m.show_tab(m.TAB_NAMES.find("Journal"))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		open_menu("pause")
		get_viewport().set_input_as_handled()
	elif bool(Data.cfg("debug_keys", false)) and event is InputEventKey:
		_debug_key(event.keycode)


## Testing helpers.
func _debug_key(key: int) -> void:
	match key:
		KEY_F1:
			Game.add_money(1000)
			Game.notify("[debug] +1000g")
		KEY_F2:
			Clock.advance_minutes(60)
			Game.notify("[debug] +1 hour")
		KEY_F3:
			Game.set_energy(Game.max_energy)
			Game.notify("[debug] energy refilled")
		KEY_F4:
			Relationships.add_points("wren", 100)
			Game.notify("[debug] Wren +1 heart (%d)" % Relationships.hearts("wren"))
		KEY_F5:
			for c in Farm.tiles.keys():
				Farm.tiles[c].watered = true
			Farm.all_changed.emit()
			Game.notify("[debug] all soil watered")
		KEY_F6:
			for c in Farm.tiles.keys():
				var t: Dictionary = Farm.tiles[c]
				if str(t.crop) != "":
					t.growth = Data.crops[t.crop].stages.size() - 1
			Farm.all_changed.emit()
			Game.notify("[debug] all crops grown")
