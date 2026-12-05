extends Node
## Progress (autoload)
## Farming skill (XP + levels), per-crop mastery (Bronze/Silver/Gold), ribbons
## (achievements) and the shipping collection log. Hooked from Farm.harvest and
## Farm.sell_bin. Tunables live in data/progress.json.

signal changed
signal leveled(level: int)
signal ribbon_earned(id: String)
signal mastery_up(crop: String, tier: int)

var xp := 0
var level := 1
var crop_harvests := {}          # crop_id -> total harvested
var shipped := {}                # item_id -> {"qty": int, "gold": int}
var items_shipped := 0           # total count of items shipped
var total_earned := 0            # total gold from shipping
var ribbons := {}                # ribbon id -> true


func reset() -> void:
	xp = 0
	level = 1
	crop_harvests = {}
	shipped = {}
	items_shipped = 0
	total_earned = 0
	ribbons = {}
	changed.emit()


# ------------------------------------------------------------------ hooks

func on_harvest(crop_id: String, count := 1) -> void:
	crop_harvests[crop_id] = int(crop_harvests.get(crop_id, 0)) + count
	add_xp(int(Data.progress.get("xp_per_harvest", 8)) * count)
	var tier := mastery_tier(crop_id)
	# announce crossing a mastery tier
	var prev_count := int(crop_harvests[crop_id]) - count
	var prev_tier := _tier_for(prev_count)
	if tier > prev_tier and tier > 0:
		var names: Array = Data.progress.get("mastery_names", ["Bronze", "Silver", "Gold"])
		Game.notify("%s mastery: %s!" % [Data.item_name(crop_id), str(names[tier - 1])])
		mastery_up.emit(crop_id, tier)
	_check_ribbons()
	changed.emit()


func on_ship(item_id: String, qty: int, gold: int) -> void:
	var e: Dictionary = shipped.get(item_id, {"qty": 0, "gold": 0})
	e.qty = int(e.qty) + qty
	e.gold = int(e.gold) + gold
	shipped[item_id] = e
	items_shipped += qty
	total_earned += gold
	add_xp(int(float(gold) * float(Data.progress.get("xp_per_gold", 0.12))))
	_check_ribbons()
	changed.emit()


# ------------------------------------------------------------------ xp & level

func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	xp += amount
	var thresholds: Array = Data.progress.get("levels", [0])
	while level < thresholds.size() and xp >= int(thresholds[level]):
		level += 1
		_grant_level_reward(level)
		leveled.emit(level)


func max_level() -> int:
	return Data.progress.get("levels", [0]).size()


## XP into the current level and XP needed for the next (for the bar). Returns [into, span].
func level_bar() -> Array:
	var th: Array = Data.progress.get("levels", [0])
	if level >= th.size():
		return [1, 1]
	var base := int(th[level - 1])
	var next := int(th[level])
	return [xp - base, next - base]


func _grant_level_reward(lv: int) -> void:
	var rewards: Dictionary = Data.progress.get("level_rewards", {})
	var r: Dictionary = rewards.get(str(lv), {})
	if r.is_empty():
		Game.notify("Farming level %d!" % lv)
		return
	if r.has("money"):
		Game.add_money(int(r.money))
	if r.has("energy"):
		Game.max_energy += int(r.energy)
		Game.set_energy(Game.energy + int(r.energy))
	Game.notify(str(r.get("note", "Farming level %d!" % lv)))


# ------------------------------------------------------------------ mastery

func _tier_for(count: int) -> int:
	var tiers: Array = Data.progress.get("mastery_tiers", [15, 40, 80])
	var t := 0
	for i in tiers.size():
		if count >= int(tiers[i]):
			t = i + 1
	return t


func mastery_tier(crop_id: String) -> int:
	return _tier_for(int(crop_harvests.get(crop_id, 0)))


func mastery_name(crop_id: String) -> String:
	var t := mastery_tier(crop_id)
	if t <= 0:
		return ""
	var names: Array = Data.progress.get("mastery_names", ["Bronze", "Silver", "Gold"])
	return str(names[t - 1])


## Sell-price multiplier for an item, from its crop mastery (1.0 if none).
func sell_multiplier(item_id: String) -> float:
	var t := mastery_tier(item_id)
	if t <= 0:
		return 1.0
	var bonus: Array = Data.progress.get("mastery_bonus", [0.1, 0.2, 0.35])
	return 1.0 + float(bonus[t - 1])


func any_gold() -> bool:
	for c in crop_harvests.keys():
		if mastery_tier(c) >= 3:
			return true
	return false


# ------------------------------------------------------------------ ribbons

func _check_ribbons() -> void:
	for r in Data.progress.get("ribbons", []):
		var id := str(r.id)
		if ribbons.has(id):
			continue
		if _ribbon_met(r):
			ribbons[id] = true
			Game.notify("Ribbon earned: %s!" % str(r.name))
			ribbon_earned.emit(id)


func _ribbon_met(r: Dictionary) -> bool:
	var n := int(r.get("n", 1))
	match str(r.cond):
		"harvested":
			var h := 0
			for c in crop_harvests.values():
				h += int(c)
			return h >= n
		"items_shipped": return items_shipped >= n
		"distinct_shipped": return shipped.size() >= n
		"total_earned": return total_earned >= n
		"level": return level >= n
		"any_gold": return any_gold()
		"max_hearts":
			for id in Data.npc_ids():
				if Relationships.hearts(id) >= n:
					return true
			return false
		"has_partner":
			for id in Data.npc_ids():
				if Relationships.is_partner(id):
					return true
			return false
	return false


## Re-check ribbons that depend on other systems (hearts, partner). Called on new day.
func refresh() -> void:
	_check_ribbons()


func ribbon_count() -> int:
	return ribbons.size()


func total_ribbons() -> int:
	return Data.progress.get("ribbons", []).size()


# ------------------------------------------------------------------ save

func to_dict() -> Dictionary:
	return {"xp": xp, "level": level, "crop_harvests": crop_harvests,
		"shipped": shipped, "items_shipped": items_shipped,
		"total_earned": total_earned, "ribbons": ribbons}


func from_dict(d: Dictionary) -> void:
	xp = int(d.get("xp", 0))
	level = int(d.get("level", 1))
	crop_harvests = d.get("crop_harvests", {})
	for k in crop_harvests.keys():
		crop_harvests[k] = int(crop_harvests[k])
	shipped = d.get("shipped", {})
	for k in shipped.keys():
		shipped[k] = {"qty": int(shipped[k].get("qty", 0)), "gold": int(shipped[k].get("gold", 0))}
	items_shipped = int(d.get("items_shipped", 0))
	total_earned = int(d.get("total_earned", 0))
	ribbons = d.get("ribbons", {})
	changed.emit()
