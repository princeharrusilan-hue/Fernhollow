extends Node
## Farm (autoload)
## Remembers every tilled tile on the farm field, what is planted there and how far it has
## grown. Also holds the shipping bin. The farm map reads this to draw soil and crops.

signal tile_changed(cell: Vector2i)
signal all_changed
signal debris_changed

## Vector2i cell -> {"tilled": bool, "watered": bool, "crop": crop id or "", "growth": int}
## growth = index into the crop's "stages" list in crops.json; the last index means ready to pick.
var tiles: Dictionary = {}
## Items waiting in the shipping bin: [{"id", "qty"}]
var bin: Array = []
## Weeds and rocks that creep onto the field overnight: Vector2i cell -> "weed" or "stone".
## They must be cleared with the hoe before that tile can be tilled.
var debris: Dictionary = {}


func reset() -> void:
	tiles.clear()
	bin.clear()
	debris.clear()
	all_changed.emit()
	debris_changed.emit()


func get_tile(cell: Vector2i) -> Dictionary:
	return tiles.get(cell, {})


## True if this cell is part of the field (marked farmable in data/maps/farm.json).
func is_farmable(cell: Vector2i) -> bool:
	var rows: Array = Data.map("farm").get("farmable", [])
	if cell.y < 0 or cell.y >= rows.size():
		return false
	var row: String = rows[cell.y]
	return cell.x >= 0 and cell.x < row.length() and row[cell.x] == "1"


# ------------------------------------------------------------------ tool actions
# Each returns "" on success, or a short reason why nothing happened.

func is_debris(cell: Vector2i) -> bool:
	return debris.has(cell)


func debris_type(cell: Vector2i) -> String:
	return str(debris.get(cell, ""))


## Removes a weed or rock. Returns its type ("weed"/"stone") or "" if there was none.
func clear_debris(cell: Vector2i) -> String:
	if not debris.has(cell):
		return ""
	var kind := str(debris[cell])
	debris.erase(cell)
	debris_changed.emit()
	return kind


## Scatters a few new weeds/rocks on empty field tiles overnight (capped so it stays tidy).
func spawn_debris() -> void:
	var cap := int(Data.cfg("debris_cap", 14))
	if debris.size() >= cap:
		return
	var free: Array = []
	var rows: Array = Data.map("farm").get("farmable", [])
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] != "1":
				continue
			var c := Vector2i(x, y)
			if not tiles.has(c) and not debris.has(c):
				free.append(c)
	free.shuffle()
	var add := mini(randi_range(2, 4), mini(cap - debris.size(), free.size()))
	for i in add:
		debris[free[i]] = "weed" if randf() < 0.6 else "stone"
	if add > 0:
		debris_changed.emit()


func till(cell: Vector2i) -> String:
	if not is_farmable(cell):
		return "You can only till the field."
	if debris.has(cell):
		return "Clear the weeds or rocks here first."
	if tiles.has(cell):
		return "already"
	tiles[cell] = {"tilled": true, "watered": false, "crop": "", "growth": 0}
	tile_changed.emit(cell)
	return ""


func water(cell: Vector2i) -> String:
	if not tiles.has(cell):
		return "Till the soil first."
	if tiles[cell].watered:
		return "already"
	tiles[cell].watered = true
	tile_changed.emit(cell)
	return ""


## Waters every tilled tile at once (used by rain).
func water_all() -> void:
	for cell in tiles.keys():
		if not tiles[cell].watered:
			tiles[cell].watered = true
	all_changed.emit()


func plant(cell: Vector2i, crop_id: String) -> String:
	if not tiles.has(cell):
		return "Till the soil before planting."
	if tiles[cell].crop != "":
		return "Something is already growing here."
	var crop: Dictionary = Data.crops.get(crop_id, {})
	if crop.is_empty():
		return "Unknown crop."
	if not in_season(crop_id):
		return "%s won't grow in %s." % [crop.get("name", crop_id), Clock.season_name()]
	tiles[cell].crop = crop_id
	tiles[cell].growth = 0
	tile_changed.emit(cell)
	return ""


## Picks a finished crop. Returns the produce item id, or "" if nothing is ready.
func harvest(cell: Vector2i) -> String:
	if not is_ready(cell):
		return ""
	var crop_id := str(tiles[cell].crop)
	var crop: Dictionary = Data.crops[crop_id]
	tiles[cell].crop = ""
	tiles[cell].growth = 0
	tile_changed.emit(cell)
	Game.stats["harvested"] = int(Game.stats.get("harvested", 0)) + 1
	Progress.on_harvest(crop_id, 1)
	return str(crop.get("produce", ""))


func harvest_yield(crop_id: String) -> int:
	return int(Data.crops.get(crop_id, {}).get("yield", 1))


func is_ready(cell: Vector2i) -> bool:
	var t: Dictionary = tiles.get(cell, {})
	if t.is_empty() or t.crop == "":
		return false
	var stages: Array = Data.crops[t.crop].stages
	return int(t.growth) >= stages.size() - 1


## Which picture (00-04) to show for the crop on this tile.
func stage_frame(cell: Vector2i) -> int:
	var t: Dictionary = tiles.get(cell, {})
	if t.is_empty() or t.crop == "":
		return -1
	var stages: Array = Data.crops[t.crop].stages
	return int(stages[clampi(int(t.growth), 0, stages.size() - 1)])


func in_season(crop_id: String) -> bool:
	for s in Data.crops.get(crop_id, {}).get("seasons", []):
		if int(s) == Clock.season:
			return true
	return false


func days_to_grow(crop_id: String) -> int:
	return Data.crops.get(crop_id, {}).get("stages", [0]).size() - 1


# ------------------------------------------------------------------ overnight

## Called while the player sleeps. Watered crops grow one stage; soil dries out.
## If the season changed, crops that can't grow in the new season wither.
## Returns a list of messages for the morning summary.
func new_day(season_changed: bool) -> Array:
	var notes: Array = []
	var withered := 0
	for cell in tiles.keys():
		var t: Dictionary = tiles[cell]
		if t.crop != "":
			if season_changed and not in_season(t.crop):
				t.crop = ""
				t.growth = 0
				withered += 1
			elif t.watered:
				var last: int = Data.crops[t.crop].stages.size() - 1
				t.growth = mini(int(t.growth) + 1, last)
		t.watered = false
	if withered > 0:
		notes.append("%d crop%s withered with the change of season." % [withered, "" if withered == 1 else "s"])
	spawn_debris()
	all_changed.emit()
	return notes


# ------------------------------------------------------------------ shipping bin

func ship(id: String, qty: int) -> void:
	for e in bin:
		if e.id == id:
			e.qty += qty
			return
	bin.append({"id": id, "qty": qty})


## Sells everything in the bin. Returns {"lines": [{"id","qty","each","total"}], "total": int}.
func sell_bin() -> Dictionary:
	var lines: Array = []
	var total := 0
	for e in bin:
		var base := int(Data.item(e.id).get("sell", 0))
		var mult := Progress.sell_multiplier(str(e.id))
		var each := int(round(float(base) * mult))
		var sub := each * int(e.qty)
		var line := {"id": e.id, "qty": int(e.qty), "each": each, "total": sub}
		if mult > 1.0:
			line["mastery"] = Progress.mastery_name(str(e.id))
		lines.append(line)
		total += sub
		Progress.on_ship(str(e.id), int(e.qty), sub)
	bin.clear()
	if total > 0:
		Game.add_money(total)
		Game.stats["shipped_total"] = int(Game.stats.get("shipped_total", 0)) + total
	return {"lines": lines, "total": total}


func bin_count() -> int:
	var n := 0
	for e in bin:
		n += int(e.qty)
	return n


# ------------------------------------------------------------------ saving

func to_dict() -> Dictionary:
	var out := {}
	for cell in tiles.keys():
		out["%d,%d" % [cell.x, cell.y]] = tiles[cell]
	var deb := {}
	for cell in debris.keys():
		deb["%d,%d" % [cell.x, cell.y]] = debris[cell]
	return {"tiles": out, "bin": bin, "debris": deb}


func from_dict(d: Dictionary) -> void:
	tiles.clear()
	var saved: Dictionary = d.get("tiles", {})
	for key in saved.keys():
		var parts: PackedStringArray = str(key).split(",")
		if parts.size() != 2:
			continue
		var t: Dictionary = saved[key]
		var crop := str(t.get("crop", ""))
		if crop != "" and not Data.crops.has(crop):
			crop = ""
		tiles[Vector2i(int(parts[0]), int(parts[1]))] = {"tilled": true, "watered": bool(t.get("watered", false)), "crop": crop, "growth": int(t.get("growth", 0))}
	bin = []
	for e in d.get("bin", []):
		bin.append({"id": str(e.id), "qty": int(e.qty)})
	debris.clear()
	for key in d.get("debris", {}).keys():
		var p: PackedStringArray = str(key).split(",")
		if p.size() == 2:
			debris[Vector2i(int(p[0]), int(p[1]))] = str(d["debris"][key])
	all_changed.emit()
	debris_changed.emit()
