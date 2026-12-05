extends Node
## Relationships (autoload)
## Friendship points with every villager. 100 points = 1 heart (see config "friendship").
## Romance NPCs stop at 8 hearts until the player gives them a bouquet and they become
## the player's partner; after that they can reach 10.

signal changed(npc: String)

var points := {}       # npc -> int
var talked := {}       # npc -> true if talked to today
var gifted := {}       # npc -> true if given a gift today
var met := {}          # npc -> true once introduced
var events_seen := {}  # heart event id -> true


func reset() -> void:
	points.clear()
	talked.clear()
	gifted.clear()
	met.clear()
	events_seen.clear()


func _fcfg(key: String, default_value):
	return Data.cfg("friendship", {}).get(key, default_value)


func points_per_heart() -> int:
	return int(_fcfg("points_per_heart", 100))


func max_hearts(npc: String) -> int:
	var cap := int(_fcfg("max_hearts", 10))
	if is_romance(npc) and not is_partner(npc):
		var b: Dictionary = Data.romance.get(npc, {}).get("bouquet", {})
		return mini(cap, int(b.get("min_hearts", 8)))
	return cap


func hearts(npc: String) -> int:
	return int(points.get(npc, 0)) / points_per_heart()


func get_points(npc: String) -> int:
	return int(points.get(npc, 0))


func add_points(npc: String, amount: int) -> void:
	if npc == "" or not Data.npcs.has(npc):
		return
	var cap := max_hearts(npc) * points_per_heart()
	points[npc] = clampi(int(points.get(npc, 0)) + amount, 0, cap)
	changed.emit(npc)


func is_romance(npc: String) -> bool:
	return bool(Data.npc(npc).get("romance", false)) and Data.romance.has(npc)


func is_partner(npc: String) -> bool:
	if npc == "":
		return false
	var flag := str(Data.romance.get(npc, {}).get("bouquet", {}).get("flag", "partner_" + npc))
	return Game.has_flag(flag)


## Counts a daily chat. Returns true the first time per day.
func record_talk(npc: String) -> bool:
	met[npc] = true
	if talked.has(npc):
		return false
	talked[npc] = true
	add_points(npc, int(_fcfg("talk", 12)))
	return true


func is_birthday(npc: String) -> bool:
	var b = Data.npc(npc).get("birthday", null)
	return b is Array and b.size() >= 2 and int(b[0]) == Clock.season and int(b[1]) == Clock.day


## "loved", "liked", "neutral" or "disliked"
func gift_taste(npc: String, item_id: String) -> String:
	var tastes: Dictionary = Data.romance.get(npc, {}).get("gift_tastes", Data.npc(npc).get("gifts", {}))
	for taste in ["loved", "liked", "disliked"]:
		if item_id in tastes.get(taste, []):
			return taste
	return "neutral"


## Applies a gift. Returns {"taste", "points", "birthday"}. Call can_gift() first.
func give_gift(npc: String, item_id: String) -> Dictionary:
	var taste := gift_taste(npc, item_id)
	var table: Dictionary = _fcfg("gift", {"loved": 80, "liked": 45, "neutral": 20, "disliked": -40})
	var pts := int(table.get(taste, 20))
	var bday := is_birthday(npc)
	if bday and pts > 0:
		pts *= int(_fcfg("birthday_multiplier", 3))
	gifted[npc] = true
	met[npc] = true
	add_points(npc, pts)
	return {"taste": taste, "points": pts, "birthday": bday}


func can_gift(npc: String) -> bool:
	return not gifted.has(npc)


## Label for the relationship tab, e.g. "Friend". Romance NPCs use their heart_levels list.
func label(npc: String) -> String:
	if is_partner(npc):
		return str(Data.romance.get(npc, {}).get("partner_label", "Partner"))
	var levels: Array = Data.romance.get(npc, {}).get("heart_levels", [])
	if levels.is_empty():
		levels = [{"min": 0, "label": "Stranger"}, {"min": 2, "label": "Acquaintance"}, {"min": 4, "label": "Friend"}, {"min": 7, "label": "Good friend"}]
	var h := hearts(npc)
	var out := ""
	for l in levels:
		if h >= int(l.get("min", 0)):
			out = str(l.get("label", ""))
	return out


func new_day() -> void:
	talked.clear()
	gifted.clear()


func to_dict() -> Dictionary:
	return {"points": points, "met": met, "events_seen": events_seen, "talked": talked, "gifted": gifted}


func from_dict(d: Dictionary) -> void:
	reset()
	var p: Dictionary = d.get("points", {})
	for k in p.keys():
		points[k] = int(p[k])
	met = d.get("met", {})
	events_seen = d.get("events_seen", {})
	talked = d.get("talked", {})
	gifted = d.get("gifted", {})
