extends Node
## Weather (autoload)
## Each day has a weather type. Rainy and stormy days water every tilled tile for free,
## so crops grow without the watering can. The HUD shows today's weather and the morning
## summary shows tomorrow's forecast. Weather is rolled one day ahead so the forecast is real.

signal changed(today: String)

## type -> {chance, name, tint (screen modulate), rain (waters crops)}
const TYPES := {
	"sunny":  {"name": "Sunny",  "tint": "#ffffff", "rain": false},
	"cloudy": {"name": "Cloudy", "tint": "#e8ecf0", "rain": false},
	"rainy":  {"name": "Rainy",  "tint": "#afc0d8", "rain": true},
	"storm":  {"name": "Stormy", "tint": "#8fa2c4", "rain": true},
}

var today := "sunny"
var tomorrow := "sunny"


func reset() -> void:
	today = "sunny"              # day 1 is always a clear morning
	tomorrow = _roll()
	changed.emit(today)


## Called at the start of every new day (from World.end_day). Shifts the forecast in and
## rolls a fresh forecast for the day after.
func advance_day() -> void:
	today = tomorrow
	# festivals are never rained out
	if not Clock.festival_today().is_empty():
		today = "sunny"
	tomorrow = _roll()
	changed.emit(today)


func _roll() -> String:
	var chances: Dictionary = Data.cfg("weather_chances", {"sunny": 0.5, "cloudy": 0.25, "rainy": 0.2, "storm": 0.05})
	var total := 0.0
	for k in chances: total += float(chances[k])
	var r := randf() * total
	for k in chances:
		r -= float(chances[k])
		if r <= 0.0:
			return k
	return "sunny"


func is_rain(w := "") -> bool:
	if w == "": w = today
	return bool(TYPES.get(w, {}).get("rain", false))


func tint(w := "") -> Color:
	if w == "": w = today
	return Color(str(TYPES.get(w, {}).get("tint", "#ffffff")))


func label(w := "") -> String:
	if w == "": w = today
	return str(TYPES.get(w, {}).get("name", "Clear"))


func icon_tex(w := "") -> Texture2D:
	if w == "": w = today
	var p := "res://assets/generated/ui/weather_%s.png" % w
	return load(p) if ResourceLoader.exists(p) else null


func to_dict() -> Dictionary:
	return {"today": today, "tomorrow": tomorrow}


func from_dict(d: Dictionary) -> void:
	today = str(d.get("today", "sunny"))
	tomorrow = str(d.get("tomorrow", "sunny"))
	changed.emit(today)
