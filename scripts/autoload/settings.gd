extends Node
## Settings (autoload)
## Player options kept separate from the save file (they persist across games):
## master volume, music/sfx toggles, fullscreen and text speed. Saved to
## user://fernhollow_settings.json and applied on boot.

const UI = preload("res://scripts/ui/ui_kit.gd")
const PATH := "user://fernhollow_settings.json"

signal changed

var master_volume := 0.8        # 0..1
var music_on := true
var sfx_on := true
var fullscreen := false
var text_speed := 1.0           # multiplier on the dialogue typewriter


func _ready() -> void:
	get_tree().root.theme = UI.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	apply()


func apply() -> void:
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_mute(bus, master_volume <= 0.001)
		AudioServer.set_bus_volume_db(bus, linear_to_db(clampf(master_volume, 0.001, 1.0)))
	# window mode (skipped while headless)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	changed.emit()


func set_master_volume(v: float) -> void:
	master_volume = clampf(v, 0.0, 1.0)
	apply()
	save_settings()


func set_music_on(on: bool) -> void:
	music_on = on
	save_settings()
	changed.emit()


func set_sfx_on(on: bool) -> void:
	sfx_on = on
	save_settings()
	changed.emit()


func toggle_fullscreen() -> void:
	fullscreen = not fullscreen
	apply()
	save_settings()


func set_text_speed(mult: float) -> void:
	text_speed = clampf(mult, 0.3, 3.0)
	save_settings()
	changed.emit()


func text_speed_name() -> String:
	if text_speed < 0.85:
		return "Slow"
	if text_speed > 1.3:
		return "Fast"
	return "Normal"


func cycle_text_speed() -> void:
	var order := [0.6, 1.0, 1.8]
	var i := 0
	for k in order.size():
		if abs(order[k] - text_speed) < 0.2:
			i = k
	set_text_speed(order[(i + 1) % order.size()])


func load_settings() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_DICTIONARY:
		return
	master_volume = float(d.get("master_volume", master_volume))
	music_on = bool(d.get("music_on", music_on))
	sfx_on = bool(d.get("sfx_on", sfx_on))
	fullscreen = bool(d.get("fullscreen", fullscreen))
	text_speed = float(d.get("text_speed", text_speed))


func save_settings() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"master_volume": master_volume, "music_on": music_on, "sfx_on": sfx_on,
		"fullscreen": fullscreen, "text_speed": text_speed}))
	f.close()
