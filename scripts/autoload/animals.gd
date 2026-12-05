extends Node
## Animals (autoload)
## Looks after the farm animals listed in data/maps/farm.json ("animals") using the rules in
## data/animals.json: petting once a day raises friendship, and an animal that was petted the
## day before has its product ready the next morning (eggs appear on the ground by the coop;
## milk, wool and truffles are taken by pressing E on the animal).

signal changed

## animal id -> {"points": int, "petted": bool (today), "cared": bool (petted yesterday),
##               "ready": item id or "", "days": days since it last produced}
var state := {}


func cfg(key: String, default_value):
	return Data.animals.get(key, default_value)


func kind_of(def: Dictionary) -> Dictionary:
	return Data.animals.get("kinds", {}).get(str(def.get("kind", "")), {})


## Every farm animal definition (id, kind, name, position...).
func farm_animals() -> Array:
	var out: Array = []
	for a in Data.map("farm").get("animals", []):
		if bool(a.get("farm", false)):
			out.append(a)
	return out


func find(id: String) -> Dictionary:
	for map_id in ["farm", "town"]:
		for a in Data.map(map_id).get("animals", []):
			if str(a.get("id", "")) == id:
				return a
	return {}


func reset() -> void:
	state.clear()
	# Grandpa's animals were well looked after: everything has a product waiting on day 1.
	for a in farm_animals():
		var k := kind_of(a)
		state[a.id] = {"points": int(cfg("points_per_heart", 200)), "petted": false, "cared": true,
			"ready": str(k.get("product", "")), "days": 0}
	changed.emit()


func _st(id: String) -> Dictionary:
	if not state.has(id):
		state[id] = {"points": 0, "petted": false, "cared": false, "ready": "", "days": 0}
	return state[id]


func hearts(id: String) -> int:
	return int(_st(id).points) / maxi(1, int(cfg("points_per_heart", 200)))


func petted_today(id: String) -> bool:
	return bool(_st(id).petted)


func ready_item(id: String) -> String:
	return str(_st(id).ready)


## Pets an animal. Returns the line to show (or "" if it was already petted today).
func pet(id: String) -> String:
	var a := find(id)
	var k := kind_of(a)
	if not bool(a.get("farm", false)):
		var lines: Array = Data.animals.get("town_pet", ["{name} seems to like you."])
		return str(lines[randi() % lines.size()]).replace("{name}", str(a.get("name", "")))
	var s := _st(id)
	if s.petted:
		return ""
	s.petted = true
	_add_points(id, int(cfg("pet_points", 30)))
	var lines: Array = k.get("pet", ["{name} seems happy."])
	changed.emit()
	return str(lines[randi() % lines.size()]).replace("{name}", str(a.get("name", "")))


## Takes the animal's product if it has one ready. Returns the item id or "".
func collect(id: String) -> String:
	var s := _st(id)
	var item := str(s.ready)
	if item == "":
		return ""
	if not Inventory.can_add(item, 1):
		Game.notify("Your inventory is full.")
		return ""
	Inventory.add(item, 1)
	s.ready = ""
	_add_points(id, int(cfg("collect_points", 5)))
	changed.emit()
	return item


func _add_points(id: String, n: int) -> void:
	var cap := int(cfg("max_hearts", 5)) * int(cfg("points_per_heart", 200))
	var s := _st(id)
	s.points = clampi(int(s.points) + n, 0, cap)


## Overnight: animals cared for today produce tomorrow; neglected ones lose friendship.
func new_day() -> void:
	for a in farm_animals():
		var s := _st(a.id)
		var k := kind_of(a)
		s.cared = bool(s.petted)
		if not s.petted:
			_add_points(a.id, int(cfg("neglect_points", -20)))
		s.petted = false
		s.days = int(s.days) + 1
		if s.cared and str(s.ready) == "" and int(s.days) >= int(k.get("every_days", 1)):
			if randf() <= float(k.get("chance", 1.0)):
				var large := str(k.get("large", ""))
				s.ready = large if large != "" and hearts(a.id) >= int(cfg("large_at_hearts", 3)) else str(k.get("product", ""))
				s.days = 0
	changed.emit()


func to_dict() -> Dictionary:
	return {"state": state}


func from_dict(d: Dictionary) -> void:
	state.clear()
	var saved: Dictionary = d.get("state", {})
	for id in saved.keys():
		var s: Dictionary = saved[id]
		state[id] = {"points": int(s.get("points", 0)), "petted": bool(s.get("petted", false)), "cared": bool(s.get("cared", false)),
			"ready": str(s.get("ready", "")), "days": int(s.get("days", 0))}
	if state.is_empty():
		reset()
	changed.emit()
