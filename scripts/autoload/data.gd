extends Node
## Data (autoload)
## Loads every JSON file in res://data once, so other scripts can read game content
## (items, crops, shops, NPCs, dialogue...) without touching files themselves.
## To add content, edit the JSON files. You should not need to change this script.

var config: Dictionary = {}
var items: Dictionary = {}
var crops: Dictionary = {}
var shops: Dictionary = {}
var npcs: Dictionary = {}
var dialogue: Dictionary = {}
var romance: Dictionary = {}
var story: Dictionary = {}
var mail: Dictionary = {}
var requests: Dictionary = {}
var calendar: Dictionary = {}
var audio: Dictionary = {}
var animals: Dictionary = {}
var progress: Dictionary = {}

var _maps: Dictionary = {}       # map id -> parsed map JSON (loaded on first use)
var _textures: Dictionary = {}   # res:// path -> Texture2D cache


func _ready() -> void:
	reload()


## (Re)loads every data file.
func reload() -> void:
	config = load_json("res://data/config.json")
	items = load_json("res://data/items.json")
	crops = load_json("res://data/crops.json")
	shops = load_json("res://data/shops.json")
	npcs = load_json("res://data/npcs.json")
	dialogue = load_json("res://data/dialogue.json")
	romance = load_json("res://data/romance.json")
	story = load_json("res://data/story.json")
	mail = load_json("res://data/mail.json")
	requests = load_json("res://data/requests.json")
	calendar = load_json("res://data/calendar.json")
	audio = load_json("res://data/audio.json")
	animals = load_json("res://data/animals.json")
	progress = load_json("res://data/progress.json")
	_maps.clear()


## Reads a JSON file and returns it as a Dictionary. The "_about" note at the top is removed.
func load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Data file missing: " + path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Could not parse JSON (check for a missing comma or quote): " + path)
		return {}
	parsed.erase("_about")
	return parsed


## Map layout (collision, doors, spots...) for one map id, e.g. "farm".
func map(id: String) -> Dictionary:
	if not _maps.has(id):
		_maps[id] = load_json("res://data/maps/%s.json" % id)
	return _maps[id]


# ------------------------------------------------------------------ items

func item(id: String) -> Dictionary:
	return items.get(id, {})


func item_name(id: String) -> String:
	return str(items.get(id, {}).get("name", id))


func item_type(id: String) -> String:
	return str(items.get(id, {}).get("type", ""))


func item_icon(id: String) -> Texture2D:
	return tex(str(items.get(id, {}).get("icon", "")))


func stack_size(id: String) -> int:
	return int(items.get(id, {}).get("stack", 999))


# ------------------------------------------------------------------ npcs

func npc(id: String) -> Dictionary:
	return npcs.get(id, {})


func npc_name(id: String) -> String:
	if id == "player":
		return Game.player_name
	return str(npcs.get(id, {}).get("name", id.capitalize()))


func npc_ids() -> Array:
	return npcs.keys()


# ------------------------------------------------------------------ helpers

## Loads (and caches) a texture. Returns null for an empty or missing path.
func tex(path: String) -> Texture2D:
	if path == "":
		return null
	if _textures.has(path):
		return _textures[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	if t == null:
		push_warning("Texture not found: " + path)
	_textures[path] = t
	return t


## Converts a time written as HHMM (e.g. 930 or 1730) to minutes after midnight.
static func hhmm_to_min(hhmm) -> int:
	var v := int(hhmm)
	return int(v / 100) * 60 + v % 100


func cfg(key: String, default_value = null):
	return config.get(key, default_value)
