extends Node
## Inventory (autoload)
## 30 slots. The first 10 are the hotbar shown at the bottom of the screen.
## Each slot is either null (empty) or {"id": item id, "qty": amount}.

signal changed
signal selected_changed(index: int)

const SIZE := 30
const HOTBAR := 10

var slots: Array = []
var selected := 0


func _init() -> void:
	clear()


func clear() -> void:
	slots.clear()
	slots.resize(SIZE)
	selected = 0


func reset() -> void:
	clear()
	for pair in Data.cfg("start_items", []):
		add(str(pair[0]), int(pair[1]))
	changed.emit()


## Adds items, stacking onto matching slots first. Returns how many did NOT fit.
func add(id: String, qty: int) -> int:
	if not Data.items.has(id):
		push_warning("Unknown item: " + id)
		return qty
	var limit := Data.stack_size(id)
	for i in SIZE:
		if qty <= 0: break
		var s = slots[i]
		if s != null and s.id == id and s.qty < limit:
			var take := mini(limit - int(s.qty), qty)
			s.qty += take
			qty -= take
	for i in SIZE:
		if qty <= 0: break
		if slots[i] == null:
			var take := mini(limit, qty)
			slots[i] = {"id": id, "qty": take}
			qty -= take
	changed.emit()
	return qty


## True if `qty` of `id` would fit.
func can_add(id: String, qty: int) -> bool:
	var limit := Data.stack_size(id)
	var room := 0
	for s in slots:
		if s == null:
			room += limit
		elif s.id == id:
			room += limit - int(s.qty)
		if room >= qty:
			return true
	return room >= qty


func count(id: String) -> int:
	var n := 0
	for s in slots:
		if s != null and s.id == id:
			n += int(s.qty)
	return n


func has(id: String, qty := 1) -> bool:
	return count(id) >= qty


## Removes `qty` of an item (from any slots). Returns false and removes nothing if there aren't enough.
func remove(id: String, qty: int) -> bool:
	if count(id) < qty:
		return false
	for i in range(SIZE - 1, -1, -1):
		if qty <= 0: break
		var s = slots[i]
		if s != null and s.id == id:
			var take := mini(int(s.qty), qty)
			s.qty -= take
			qty -= take
			if s.qty <= 0:
				slots[i] = null
	changed.emit()
	return true


func remove_from_slot(index: int, qty: int) -> void:
	var s = slots[index]
	if s == null:
		return
	s.qty -= qty
	if s.qty <= 0:
		slots[index] = null
	changed.emit()


func swap(a: int, b: int) -> void:
	var t = slots[a]
	slots[a] = slots[b]
	slots[b] = t
	changed.emit()


func select(index: int) -> void:
	selected = clampi(index, 0, HOTBAR - 1)
	selected_changed.emit(selected)


func cycle(step: int) -> void:
	select(posmod(selected + step, HOTBAR))


## The slot Dictionary in the selected hotbar position, or null.
func held():
	return slots[selected]


func held_id() -> String:
	var s = slots[selected]
	return "" if s == null else str(s.id)


func to_dict() -> Dictionary:
	return {"slots": slots, "selected": selected}


func from_dict(d: Dictionary) -> void:
	clear()
	var saved: Array = d.get("slots", [])
	for i in mini(saved.size(), SIZE):
		var s = saved[i]
		if s is Dictionary and Data.items.has(str(s.get("id", ""))):
			slots[i] = {"id": str(s.id), "qty": int(s.qty)}
	selected = clampi(int(d.get("selected", 0)), 0, HOTBAR - 1)
	changed.emit()
	selected_changed.emit(selected)
