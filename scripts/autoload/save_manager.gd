extends Node
## Nightly saves belong to the current farm slot. Shipped checkpoints are read-only.

const SLOT_COUNT := 3
const VERSION := 1
const SAVE_PATH := "user://fernhollow_save.json"  # Original, single-slot format.
const CHECKPOINT_NAMES := ["Wren’s heart events", "The Lantern Fair", "Grandpa’s last letter"]
var active_slot := 1
var arrival := {"map": "house", "spawn": "bed"}


func _slot_path(slot: int) -> String:
	return "user://fernhollow_slot_%d.json" % slot


func _personal_path(slot: int) -> String:
	var path := _slot_path(slot)
	if slot == 1 and not FileAccess.file_exists(path) and FileAccess.file_exists(SAVE_PATH):
		return SAVE_PATH
	return path


func has_save(slot := 0) -> bool:
	var index := active_slot if slot == 0 else slot
	return index >= 1 and index <= SLOT_COUNT and FileAccess.file_exists(_personal_path(index))


func _read(slot: int, checkpoint: bool) -> Dictionary:
	if slot < 1 or slot > SLOT_COUNT:
		return {}
	var path := _personal_path(slot)
	if checkpoint or not FileAccess.file_exists(path):
		path = "res://data/checkpoints/slot_%d.json" % slot
	if not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or int(data.get("version", 1)) != VERSION:
		return {}
	if not data.get("game") is Dictionary or not data.get("clock") is Dictionary:
		return {}
	for field in ["story", "inventory", "farm", "relationships", "progress", "weather", "animals", "checkpoint_start"]:
		if data.has(field) and not data[field] is Dictionary:
			return {}
	return data


func save_info(slot := 0, checkpoint := false) -> Dictionary:
	var index := active_slot if slot == 0 else slot
	var data := _read(index, checkpoint)
	if data.is_empty():
		return {}
	var g: Dictionary = data.game
	var c: Dictionary = data.clock
	return {"player_name": str(g.get("player_name", "Robin")),
		"farm_name": Game.display_farm_name(str(g.get("farm_name", ""))),
		"money": int(g.get("money", 0)), "day": int(c.get("day", 1)),
		"season": Clock.season_name(int(c.get("season", 0))), "year": int(c.get("year", 1))}


func save_game(slot := 0) -> bool:
	var index := active_slot if slot == 0 else slot
	if index < 1 or index > SLOT_COUNT:
		return false
	var data := {
		"version": VERSION,
		"game": Game.to_dict(),
		"clock": Clock.to_dict(),
		"inventory": Inventory.to_dict(),
		"farm": Farm.to_dict(),
		"animals": Animals.to_dict(),
		"weather": Weather.to_dict(),
		"progress": Progress.to_dict(),
		"relationships": Relationships.to_dict(),
		"story": Story.to_dict(),
	}
	var path := _slot_path(index)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	var payload := JSON.stringify(data, "\t")
	f.store_string(payload)
	var complete := f.get_position() == payload.to_utf8_buffer().size()
	f.flush()
	var err := f.get_error()
	f.close()
	if not complete or err != OK or DirAccess.rename_absolute(tmp, path) != OK:
		DirAccess.remove_absolute(tmp)
		return false
	active_slot = index
	return true


func load_game(slot := 0, checkpoint := false) -> bool:
	var index := active_slot if slot == 0 else slot
	var parsed := _read(index, checkpoint)
	if parsed.is_empty():
		return false
	Game.from_dict(parsed.get("game", {}))
	Clock.from_dict(parsed.get("clock", {}))
	Inventory.from_dict(parsed.get("inventory", {}))
	Farm.from_dict(parsed.get("farm", {}))
	Animals.from_dict(parsed.get("animals", {}))
	Weather.from_dict(parsed.get("weather", {}))
	Progress.from_dict(parsed.get("progress", {}))
	Relationships.from_dict(parsed.get("relationships", {}))
	Story.from_dict(parsed.get("story", {}))
	active_slot = index
	arrival = {"map": "house", "spawn": "bed"}
	var start: Dictionary = parsed.get("checkpoint_start", {})
	var map_id := str(start.get("map", ""))
	if map_id in ["town", "farm"]:
		arrival = {"map": map_id, "spawn": str(start.get("spawn", "default"))}
		Clock.minutes = clampi(int(start.get("minutes", 360)), 360, 1439)
	return true
