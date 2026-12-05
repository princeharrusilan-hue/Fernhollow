extends Node
## Game (autoload)
## The player's core state: name, money, energy, tool levels, story flags and counters.
## Also checks the "conditions" used all over the data files (seasons, story stage, hearts...).

signal money_changed(amount: int)
signal energy_changed(energy: int, max_energy: int)
signal message(text: String)   # short notifications shown by the HUD
signal picked_up(id: String, qty: int)   # item gained, shown by the HUD with an icon

const DEFAULT_FARM_NAME := "Hallo Farm"

var player_name := "Robin"
var farm_name := DEFAULT_FARM_NAME


static func display_farm_name(raw: String) -> String:
	var clean := raw.strip_edges()
	return str(Data.cfg("default_farm_name", DEFAULT_FARM_NAME)) if clean.is_empty() else clean

## Character-creator choices. hair is a style key from the player sheets
## (bowl/short/mop/spikey/curly/long/bald); the three colours drive the recolor shader.
var appearance := {"hair": "bowl", "hair_col": "#6b4330", "shirt_col": "#c63344", "pants_col": "#334069"}
var money := 500
var energy := 100
var max_energy := 100
var tool_levels := {"hoe": 1, "watering_can": 1}
var flags := {}                 # free-form story/romance flags, e.g. "partner_wren": true
var stats := {"harvested": 0, "shipped_total": 0, "days_played": 1}

## Anything that should freeze the player and the clock (menus, dialogue, cutscenes,
## screen transitions) adds a named lock. The game runs normally when no locks are held.
var _locks := {}


func new_game(name: String, look: Dictionary = {}, farm: String = "") -> void:
	player_name = name if name.strip_edges() != "" else str(Data.cfg("default_player_name", "Robin"))
	farm_name = display_farm_name(farm)
	if not look.is_empty():
		for k in look.keys():
			appearance[k] = look[k]
	money = int(Data.cfg("start_money", 500))
	max_energy = int(Data.cfg("max_energy", 100))
	energy = max_energy
	tool_levels = {"hoe": 1, "watering_can": 1}
	flags = {}
	stats = {"harvested": 0, "shipped_total": 0, "days_played": 1}
	_locks.clear()
	money_changed.emit(money)
	energy_changed.emit(energy, max_energy)


# ------------------------------------------------------------------ locks

func lock(reason: String) -> void:
	_locks[reason] = true


func unlock(reason: String) -> void:
	_locks.erase(reason)


func is_locked() -> bool:
	return not _locks.is_empty()


func has_lock(reason: String) -> bool:
	return _locks.has(reason)


func clear_locks() -> void:
	_locks.clear()


# ------------------------------------------------------------------ money & energy

func add_money(amount: int) -> void:
	money = max(0, money + amount)
	money_changed.emit(money)


## Takes money if the player has enough. Returns false (and takes nothing) otherwise.
func spend(amount: int) -> bool:
	if money < amount:
		return false
	money -= amount
	money_changed.emit(money)
	return true


## Uses energy for a tool action. Returns false if the player is too tired.
func use_energy(amount: int) -> bool:
	if energy < amount:
		notify("You're too tired. Eat something, or go to bed.")
		return false
	energy -= amount
	energy_changed.emit(energy, max_energy)
	return true


func set_energy(value: int) -> void:
	energy = clampi(value, 0, max_energy)
	energy_changed.emit(energy, max_energy)


## Energy cost of a tool at its current upgrade level.
func tool_cost(tool: String) -> int:
	var costs: Dictionary = Data.cfg("energy_cost", {})
	var c = costs.get(tool, 2)
	if c is Array:
		var lvl := clampi(int(tool_levels.get(tool, 1)), 1, c.size())
		return int(c[lvl - 1])
	return int(c)


func notify(text: String) -> void:
	message.emit(text)


## Shows a pickup popup with the item's icon (e.g. after harvesting or collecting).
func pickup(id: String, qty := 1) -> void:
	picked_up.emit(id, qty)


func set_flag(flag: String, value := true) -> void:
	if value:
		flags[flag] = true
	else:
		flags.erase(flag)


func has_flag(flag: String) -> bool:
	return flags.has(flag)


# ------------------------------------------------------------------ conditions

## Returns true when every condition in `cond` holds.
## Supported keys: season, seasons, min_day, day, min_total_days, min_story, max_story,
## flag, not_flag, min_hearts, max_hearts, partner, tool_level, map.
## `npc` is the NPC a dialogue line belongs to (used by min_hearts given as a number, and partner).
func check(cond: Dictionary, npc := "") -> bool:
	for key in cond.keys():
		var v = cond[key]
		match key:
			"season":
				if int(v) != Clock.season: return false
			"seasons":
				if not (v is Array): continue
				var ok := false
				for s in v:
					if int(s) == Clock.season: ok = true
				if not ok: return false
			"min_day":
				if Clock.day < int(v): return false
			"day":
				if Clock.day != int(v): return false
			"min_total_days":
				if Clock.total_days() < int(v): return false
			"min_story":
				if Story.stage < int(v): return false
			"max_story":
				if Story.stage > int(v): return false
			"flag":
				if not has_flag(str(v)): return false
			"not_flag":
				if has_flag(str(v)): return false
			"min_hearts":
				if v is Dictionary:
					for who in v.keys():
						if Relationships.hearts(who) < int(v[who]): return false
				elif Relationships.hearts(npc) < int(v):
					return false
			"max_hearts":
				if v is Dictionary:
					for who in v.keys():
						if Relationships.hearts(who) > int(v[who]): return false
				elif Relationships.hearts(npc) > int(v):
					return false
			"partner":
				if Relationships.is_partner(npc) != bool(v): return false
			"tool_level":
				for t in v.keys():
					if int(tool_levels.get(t, 1)) != int(v[t]): return false
			"map":
				if World.current_map_id != str(v): return false
	return true


# ------------------------------------------------------------------ saving

func to_dict() -> Dictionary:
	return {"player_name": player_name, "farm_name": farm_name, "appearance": appearance,
		"money": money, "energy": energy, "max_energy": max_energy,
		"tool_levels": tool_levels, "flags": flags, "stats": stats}


func from_dict(d: Dictionary) -> void:
	player_name = str(d.get("player_name", "Robin"))
	farm_name = display_farm_name(str(d.get("farm_name", "")))
	if d.has("appearance"):
		for k in appearance.keys():
			if d["appearance"].has(k):
				appearance[k] = d["appearance"][k]
	money = int(d.get("money", 500))
	max_energy = int(d.get("max_energy", 100))
	energy = int(d.get("energy", max_energy))
	tool_levels = d.get("tool_levels", {"hoe": 1, "watering_can": 1})
	for k in tool_levels.keys():
		tool_levels[k] = int(tool_levels[k])
	flags = d.get("flags", {})
	stats = d.get("stats", {"harvested": 0, "shipped_total": 0, "days_played": 1})
	for k in stats.keys():
		stats[k] = int(stats[k])
	_locks.clear()
	money_changed.emit(money)
	energy_changed.emit(energy, max_energy)
