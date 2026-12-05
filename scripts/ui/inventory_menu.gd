extends Control
## Farm almanac (I) and journal (J). The Items tab holds the inventory.
##  - Items: all 30 slots. Click a slot (or move with the arrow keys and press E) to pick it
##    up, then click another slot to swap. The top row is your hotbar.
##  - Relationships: hearts with every villager you've met.
##  - Journal (J): story goals, villager requests, and Grandpa's letters to re-read.
## Esc, I or J closes it.

signal closed

const UI = preload("res://scripts/ui/ui_kit.gd")
const W := 460.0
const H := 236.0
const SLOT := 24
const TAB_NAMES := ["Items", "Skills", "People", "Journal", "Log", "Map", "Options"]

const TAB_ICONS := [
	preload("res://assets/sunnyside/ui/basket.png"), preload("res://assets/sunnyside/ui/plant.png"),
	preload("res://assets/generated/ui/heart_full.png"), preload("res://assets/sunnyside/deco/book_01.png"),
	preload("res://assets/sunnyside/deco/coins.png"), preload("res://assets/sunnyside/ui/search.png"),
	preload("res://assets/sunnyside/ui/hammer.png")
]

var _tab := 0
var _panel: NinePatchRect
var _tabs: Array = []
var _content: Control
var _cursor := 0
var _picked := -1
var _slot_nodes: Array = []
var _info_icon: TextureRect
var _info_name: Label
var _info_desc: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UI.dim())
	_panel = UI.box(Rect2((480 - W) / 2.0, 26, W, H))
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	for i in TAB_NAMES.size():
		var b := UI.button(TAB_NAMES[i], Vector2(62, 22))
		b.icon = TAB_ICONS[i]
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 15)
		b.add_theme_constant_override("h_separation", 2)
		b.add_theme_color_override("icon_pressed_color", Color.WHITE)
		b.position = Vector2(7 + i * 64, -17)
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.pressed.connect(show_tab.bind(i))
		_panel.add_child(b)
		_tabs.append(b)
	_build_footer()
	_content = Control.new()
	_content.position = Vector2(11, 12)
	_content.size = Vector2(W - 22, 196)
	_content.clip_contents = true
	_panel.add_child(_content)
	Inventory.changed.connect(_on_inventory_changed)


func _build_footer() -> void:
	var footer := HBoxContainer.new()
	footer.position = Vector2(13, H - 23)
	footer.size = Vector2(W - 26, 15)
	footer.add_theme_constant_override("separation", 12)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(footer)

	var farm := UI.label(Game.display_farm_name(Game.farm_name), UI.FONT_SIZE, UI.INK_SOFT)
	farm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	farm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	farm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(farm)

	for shortcut in [["Tab", "Next tab"], ["Esc", "Close menu"]]:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 4)
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		footer.add_child(pair)
		var keycap := UI.label(shortcut[0], UI.FONT_SIZE, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
		keycap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		keycap.custom_minimum_size.x = 23
		keycap.add_theme_stylebox_override("normal", UI.style(UI.BOX_WHITE, 2))
		pair.add_child(keycap)
		var action := UI.label(shortcut[1], UI.FONT_SIZE, UI.INK)
		action.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pair.add_child(action)



func show_tab(i: int) -> void:
	_tab = i
	for j in _tabs.size():
		_tabs[j].set_pressed_no_signal(j == i)
		_tabs[j].position.y = -21 if j == i else -17
	for c in _content.get_children():
		c.queue_free()
	_slot_nodes.clear()
	_picked = -1
	match i:
		0: _build_items()
		1: _build_skills()
		2: _build_relationships()
		3: _build_journal()
		4: _build_collection()
		5: _build_map()
		6: _build_options()


func _on_inventory_changed() -> void:
	if _tab == 0 and not _slot_nodes.is_empty():
		_refresh_slots()


# ------------------------------------------------------------------ items

func _build_items() -> void:
	UI.artwork(_content, preload("res://assets/interface/field_bag.png"), Vector2.ZERO)
	var gx := 6
	for section in [["Toolbelt", 14], ["Backpack", 66]]:
		var caption := UI.heading(section[0], 12, Color("624331"), HORIZONTAL_ALIGNMENT_LEFT)
		caption.position = Vector2(21, section[1])
		_content.add_child(caption)
	for i in Inventory.SIZE:
		var r := i / 10
		var c := i % 10
		var y := 29 + r * (SLOT + 1) + (27 if r > 0 else 0)
		var b := UI.box(Rect2(gx + c * (SLOT + 1), y, SLOT, SLOT), UI.POCKET)
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.gui_input.connect(_on_slot_input.bind(i))
		b.mouse_entered.connect(_set_cursor.bind(i))
		_content.add_child(b)
		var ic := UI.icon(null, Vector2(16, 16))
		ic.position = Vector2(4, 4)
		b.add_child(ic)
		var q := UI.prose("", 9, UI.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
		q.position = Vector2(0, 14)
		q.size = Vector2(SLOT - 2, 10)
		q.add_theme_color_override("font_outline_color", UI.INK)
		q.add_theme_constant_override("outline_size", 2)
		b.add_child(q)
		_slot_nodes.append({"box": b, "icon": ic, "qty": q})
	var info := UI.artwork(_content, preload("res://assets/interface/field_tag.png"), Vector2(266, 3))
	_info_icon = UI.icon(null, Vector2(32, 32))
	_info_icon.position = Vector2(12, 20)
	info.add_child(_info_icon)
	_info_name = UI.heading("", 12, Color("773e31"), HORIZONTAL_ALIGNMENT_LEFT)
	_info_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_name.position = Vector2(49, 16)
	_info_name.size = Vector2(info.size.x - 56, 36)
	_info_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info.add_child(_info_name)
	_info_desc = UI.prose("", 10)
	_info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_desc.position = Vector2(13, 63)
	_info_desc.size = Vector2(info.size.x - 28, 72)
	info.add_child(_info_desc)
	var stats := UI.box(Rect2(3, 158, _content.size.x - 6, 21), UI.BOX_WHITE)
	_content.add_child(stats)
	var status := UI.label("%sg     Energy %d / %d     Hoe Lv %d     Watering can Lv %d" % [
		Story._commas(Game.money), Game.energy, Game.max_energy, int(Game.tool_levels.get("hoe", 1)),
		int(Game.tool_levels.get("watering_can", 1))], 10, UI.INK)
	status.position = Vector2(25, 5)
	stats.add_child(status)
	var coin := UI.icon(preload("res://assets/sunnyside/deco/coin.png"), Vector2(10, 10))
	coin.position = Vector2(9, 5)
	stats.add_child(coin)
	var help := UI.prose("Click two slots to swap.   Arrow keys move   E picks up or places an item.", 9, UI.INK_SOFT)
	help.position = Vector2(6, 183)
	_content.add_child(help)
	_cursor = Inventory.selected
	_refresh_slots()


func _refresh_slots() -> void:
	for i in _slot_nodes.size():
		var s = Inventory.slots[i]
		var n: Dictionary = _slot_nodes[i]
		n.icon.texture = null if s == null else Data.item_icon(str(s.id))
		n.qty.text = "" if s == null or int(s.qty) <= 1 else str(s.qty)
		var tex := UI.POCKET
		if i == _picked:
			tex = "res://assets/interface/honey_button.png"
		elif i == _cursor:
			tex = UI.SELECTED
		n.box.texture = load(tex)
	var cur = Inventory.slots[_cursor] if _cursor < Inventory.SIZE else null
	if cur == null:
		_info_icon.texture = null
		_info_name.text = "Empty slot"
		_info_desc.text = ""
	else:
		var id := str(cur.id)
		_info_icon.texture = Data.item_icon(id)
		_info_name.text = Data.item_name(id)
		var sell := int(Data.item(id).get("sell", 0))
		_info_desc.text = str(Data.item(id).get("desc", "")) + ("\n\nSells for %dg each." % sell if sell > 0 else "")


func _set_cursor(i: int) -> void:
	_cursor = i
	_refresh_slots()


func _on_slot_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_cursor = i
		_pick_or_drop()
		accept_event()


func _pick_or_drop() -> void:
	if _picked < 0:
		if Inventory.slots[_cursor] != null:
			_picked = _cursor
	else:
		Inventory.swap(_picked, _cursor)
		_picked = -1
	Audio.play_sfx("select")
	_refresh_slots()


# ------------------------------------------------------------------ relationships

func _villager_card(id: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.style(UI.BOX_WHITE, 4))
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 7)
	card.add_child(columns)

	var portrait := UI.icon(UI.portrait(id), Vector2(32, 32))
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	columns.add_child(portrait)
	var identity := VBoxContainer.new()
	identity.alignment = BoxContainer.ALIGNMENT_CENTER
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.size_flags_stretch_ratio = 1.1
	identity.add_theme_constant_override("separation", 1)
	columns.add_child(identity)
	identity.add_child(UI.heading(Data.npc_name(id), 12, UI.LEAF_INK, HORIZONTAL_ALIGNMENT_LEFT))
	var role := UI.prose("%s  -  %s" % [str(Data.npc(id).get("role", "")), Relationships.label(id)], 9, UI.INK_SOFT)
	role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	identity.add_child(role)

	var details := VBoxContainer.new()
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 1)
	columns.add_child(details)
	details.add_child(UI.hearts_row(id))
	var birthday = Data.npc(id).get("birthday", [0, 1])
	var date := UI.prose("Birthday: %s %d" % [Clock.season_name(int(birthday[0])), int(birthday[1])], 9, UI.INK_SOFT)
	date.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(date)
	card.tooltip_text = role.text + "\n" + date.text

	var today := PackedStringArray()
	if Relationships.talked.has(id):
		today.append("talked")
	if Relationships.gifted.has(id):
		today.append("gift given")
	if not today.is_empty():
		var activity := UI.prose("Today: " + ", ".join(today), 9, UI.LEAF_INK)
		activity.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		details.add_child(activity)
		card.tooltip_text += "\n" + activity.text
	return card


func _build_relationships() -> void:
	var scroll := ScrollContainer.new()
	scroll.size = _content.size
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content.add_child(scroll)
	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(_content.size.x - 10, 0)
	scroll.add_child(list)
	var any := false
	for id in Data.npc_ids():
		if not Relationships.met.has(id):
			continue
		any = true
		list.add_child(_villager_card(id))
	if not any:
		list.add_child(UI.label("You haven't met anyone yet. Visit the town to the east!", 10, UI.INK_SOFT))
	# Farm animals
	list.add_child(UI.label(" ", 4))
	list.add_child(UI.label("Farm animals  (pet each one every day with E)", 10, UI.INK))
	var full: Texture2D = load("res://assets/generated/ui/heart_full.png")
	var empty: Texture2D = load("res://assets/generated/ui/heart_empty.png")
	for a in Animals.farm_animals():
		var row := HBoxContainer.new()
		var nm := UI.label("%s the %s" % [str(a.name), str(Animals.kind_of(a).get("name", ""))], 10, UI.INK)
		nm.custom_minimum_size = Vector2(130, 10)
		row.add_child(nm)
		var h := Animals.hearts(str(a.id))
		for i in int(Animals.cfg("max_hearts", 5)):
			row.add_child(UI.icon(full if i < h else empty, Vector2(9, 8)))
		var ready := Animals.ready_item(str(a.id))
		var info := ("   petted today" if Animals.petted_today(str(a.id)) else "   not petted yet") + (("   " + Data.item_name(ready) + " ready") if ready != "" else "")
		row.add_child(UI.prose(info, 9, UI.INK_SOFT))
		list.add_child(row)


# ------------------------------------------------------------------ journal

func _journal_page(at: Vector2, width: int) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.position = at
	scroll.size = Vector2(width, 161)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 5)
	scroll.add_child(column)
	return column


func _journal_note(page: VBoxContainer, words: String) -> void:
	var note := UI.prose(words, 10)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(note)


func _build_journal() -> void:
	UI.artwork(_content, preload("res://assets/interface/field_journal.png"), Vector2.ZERO)
	var left := _journal_page(Vector2(15, 14), 181)
	var right := _journal_page(Vector2(224, 14), 193)
	left.add_child(UI.label("Chapter %d" % (Story.stage + 1), 10, UI.AMBER_INK))
	var title := UI.heading(Dialogue.format(str(Story.beat().get("title", ""))), 16, UI.LEAF_INK, HORIZONTAL_ALIGNMENT_LEFT)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(title)
	for goal in Story.goals():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		left.add_child(row)
		var checked := str(goal).begins_with("[x] ")
		var mark := UI.icon(preload("res://assets/interface/task_done.png") if checked else preload("res://assets/interface/task_open.png"), Vector2(11, 13))
		mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(mark)
		var note := UI.prose(str(goal).trim_prefix("[x] ").trim_prefix("[ ] "), 10)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(note)
	left.add_child(UI.heading("Grandpa's letters", 12, UI.AMBER_INK, HORIZONTAL_ALIGNMENT_LEFT))
	left.add_child(UI.label("%d / %d found" % [Story.letters_read.size(), Data.story.get("letters", {}).size()], 10, UI.INK_SOFT))
	for id in Data.story.get("letters", {}):
		if Story.letters_read.has(id):
			var b := UI.button(str(Story.letter(id).get("title", id)).replace("Grandpa's ", "").capitalize(), Vector2(0, 16))
			b.pressed.connect(_reread.bind(id))
			left.add_child(b)
	right.add_child(UI.heading("Requests", 16, UI.LEAF_INK, HORIZONTAL_ALIGNMENT_LEFT))
	var requests := Story.active_requests()
	if requests.is_empty():
		_journal_note(right, "No requests right now. Check back later.")
	for request in requests:
		var need: Array = request.get("need", ["", 1])
		var name_label := UI.heading(str(request.get("title", "")), 12, UI.AMBER_INK, HORIZONTAL_ALIGNMENT_LEFT)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(name_label)
		_journal_note(right, str(request.get("text", "")))
		_journal_note(right, "%d / %d %s  ·  Reward %dg" % [mini(Inventory.count(str(need[0])), int(need[1])), int(need[1]), Data.item_name(str(need[0])), int(request.get("reward_money", 0))])
		_journal_note(right, "Deliver to %s." % Data.npc_name(str(request.get("from", ""))))


func _reread(id: String) -> void:
	var v = load("res://scenes/ui/letter_view.tscn").instantiate()
	add_child(v)
	v.show_letter(id)
	v.closed.connect(v.queue_free)


# ------------------------------------------------------------------ skills

func _build_skills() -> void:
	var w := _content.size.x
	_content.add_child(UI.heading("Farming", 13, UI.LEAF_INK, HORIZONTAL_ALIGNMENT_LEFT))
	var lvl := UI.label("Level %d" % Progress.level, 10, UI.LEAF_INK)
	lvl.position = Vector2(0, 16)
	_content.add_child(lvl)
	# xp bar
	var bar := Progress.level_bar()
	var bw := 180.0
	var back := UI.box(Rect2(60, 16, bw, 12), UI.BOX_DARK)
	_content.add_child(back)
	var frac := clampf(float(bar[0]) / float(maxi(1, int(bar[1]))), 0.0, 1.0)
	if Progress.level >= Progress.max_level():
		frac = 1.0
	var fill := ColorRect.new()
	fill.color = UI.GREEN
	fill.position = Vector2(63, 19)
	fill.size = Vector2((bw - 6) * frac, 6)
	_content.add_child(fill)
	var xptxt := ("MAX" if Progress.level >= Progress.max_level() else "%d / %d XP" % [int(bar[0]), int(bar[1])])
	var xl := UI.label(xptxt, 10, UI.INK)
	xl.position = Vector2(247, 16)
	xl.size = Vector2(bw, 10)
	xl.add_theme_color_override("font_outline_color", UI.INK)
	xl.add_theme_constant_override("outline_size", 0)
	_content.add_child(xl)
	var tools := UI.label("Hoe Lv %d    Watering can Lv %d" % [int(Game.tool_levels.get("hoe", 1)), int(Game.tool_levels.get("watering_can", 1))], 10, UI.INK_SOFT)
	tools.position = Vector2(0, 32)
	_content.add_child(tools)

	_content.add_child(_titled("Crop mastery", 0, 46))
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(0, 65)
	scroll.size = Vector2(w, _content.size.y - 65)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	scroll.add_child(grid)
	var ribbon := preload("res://assets/interface/fair_ribbon.png")
	for cid in Data.crops.keys():
		if cid == "_about":
			continue
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(w / 2.0 - 12, 18)
		row.add_child(UI.icon(Data.item_icon(cid), Vector2(14, 14)))
		var nm := UI.label(Data.item_name(cid), 10, UI.INK)
		nm.custom_minimum_size = Vector2(75, 12)
		row.add_child(nm)
		var tier := Progress.mastery_tier(cid)
		var harv := int(Progress.crop_harvests.get(cid, 0))
		if tier > 0:
			for s in tier:
				row.add_child(UI.icon(ribbon, Vector2(10, 13)))
			row.add_child(UI.prose(" " + Progress.mastery_name(cid), 9, UI.AMBER_INK))
		else:
			row.add_child(UI.prose("x%d" % harv, 9, UI.INK_SOFT))
		grid.add_child(row)


func _titled(text: String, x: int, y: int) -> Label:
	var l := UI.heading(text, 12, UI.LEAF_INK, HORIZONTAL_ALIGNMENT_LEFT)
	l.position = Vector2(x, y)
	return l


# ------------------------------------------------------------------ collection / log

func _build_collection() -> void:
	UI.artwork(_content, preload("res://assets/interface/field_journal.png"), Vector2.ZERO)
	var left := _journal_page(Vector2(15, 14), 181)
	var right := _journal_page(Vector2(224, 14), 193)
	left.add_child(UI.heading("Shipping log", 16, UI.LEAF_INK, HORIZONTAL_ALIGNMENT_LEFT))
	_journal_note(left, "%d goods shipped · %sg earned" % [Progress.items_shipped, Story._commas(Progress.total_earned)])
	if Progress.shipped.is_empty():
		_journal_note(left, "Nothing shipped yet. Fill the bin!")
	for id in Progress.shipped:
		var entry: Dictionary = Progress.shipped[id]
		var item := HBoxContainer.new()
		left.add_child(item)
		item.add_child(UI.icon(Data.item_icon(str(id)), Vector2(15, 15)))
		var name_text := UI.prose("%s ×%d" % [Data.item_name(str(id)), int(entry.qty)], 10)
		name_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item.add_child(name_text)
		item.add_child(UI.label("%sg" % Story._commas(int(entry.gold)), 10, UI.AMBER_INK))
	right.add_child(UI.heading("Fair ribbons", 16, UI.LEAF_INK, HORIZONTAL_ALIGNMENT_LEFT))
	right.add_child(UI.label("%d / %d earned" % [Progress.ribbon_count(), Progress.total_ribbons()], 10, UI.AMBER_INK))
	for ribbon in Data.progress.get("ribbons", []):
		var earned: bool = Progress.ribbons.has(str(ribbon.id))
		var row := HBoxContainer.new()
		right.add_child(row)
		var badge := UI.icon(preload("res://assets/interface/fair_ribbon.png"), Vector2(12, 15))
		if not earned:
			badge.modulate = Color(0.62, 0.57, 0.50, 0.65)
		row.add_child(badge)
		row.add_child(UI.label(str(ribbon.name), 10, UI.INK if earned else UI.INK_SOFT))
		_journal_note(right, str(ribbon.desc))


# ------------------------------------------------------------------ map

func _build_map() -> void:
	var w := _content.size.x
	var map_id := World.current_map_id
	_content.add_child(UI.heading("Map - %s" % _place_name(map_id), 13, UI.LEAF_INK, HORIZONTAL_ALIGNMENT_LEFT))
	var info := Data.map(map_id)
	var tex_path := str(info.get("overview", info.get("ground", "")))
	if ResourceLoader.exists(tex_path):
		var tex: Texture2D = load(tex_path)
		var area := Vector2(w, _content.size.y - 44)
		var scale: float = minf(area.x / float(tex.get_width()), area.y / float(tex.get_height()))
		var disp := Vector2(tex.get_width(), tex.get_height()) * scale
		var ox := (w - disp.x) / 2.0
		var oy := 20.0
		_content.add_child(UI.box(Rect2(Vector2(ox - 3, oy - 3), disp + Vector2(6, 6)), UI.BOX_WHITE))
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.position = Vector2(ox, oy)
		tr.size = disp
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_content.add_child(tr)
		# player marker
		if World.player:
			var cell: Vector2i = World.player.cell()
			var mark := ColorRect.new()
			mark.color = UI.RED
			mark.size = Vector2(5, 5)
			mark.position = Vector2(ox + cell.x * 16 * scale - 2, oy + cell.y * 16 * scale - 2)
			_content.add_child(mark)
			var youl := UI.prose("You", 9, UI.RED)
			youl.position = mark.position + Vector2(4, -6)
			youl.add_theme_color_override("font_outline_color", UI.PAPER)
			youl.add_theme_constant_override("outline_size", 2)
			_content.add_child(youl)
	else:
		_content.add_child(UI.label("No map for this area.", 10, UI.INK_SOFT))
	var directions := Dialogue.format("West: {farm}    |    Shops up the steps    |    Mill across the river") if map_id == "town" else "Farm <-> Town to the east."
	if map_id == "farm":
		directions = "Mill by the orchard    |    Town through the east gate"
	var legend := UI.prose(directions, 9, UI.INK_SOFT)
	legend.position = Vector2(0, _content.size.y - 12)
	_content.add_child(legend)


func _place_name(id: String) -> String:
	if id == "farm":
		return Dialogue.format(str(Data.map(id).get("name", "{farm}")))
	return {"town": "Fernhollow Town", "house": "Farmhouse",
		"general_store": "General Store", "bakery": "Bakery", "blacksmith": "Blacksmith",
		"flower_shop": "Flower Shop"}.get(id, id.capitalize())


# ------------------------------------------------------------------ options

func _build_options() -> void:
	_content.add_child(UI.heading("Options", 13, UI.LEAF_INK, HORIZONTAL_ALIGNMENT_LEFT))
	var op: Control = load("res://scripts/ui/options_panel.gd").new()
	op.position = Vector2(8, 22)
	_content.add_child(op)
	op.build(_content.size.x - 16)
	var note := UI.prose("Settings are saved and kept across games.", 9, UI.INK_SOFT)
	note.position = Vector2(8, _content.size.y - 12)
	_content.add_child(note)


# ------------------------------------------------------------------ input

func close() -> void:
	closed.emit()


func _input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed():
		return
	# A letter opened from the journal handles its own input.
	for c in get_children():
		if c.has_signal("closed") and c != self and c.has_method("show_letter"):
			return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("inventory") or event.is_action_pressed("journal"):
		close()
	elif event is InputEventKey and event.keycode == KEY_TAB:
		show_tab((_tab + 1) % TAB_NAMES.size())
	elif _tab == 0 and not _slot_nodes.is_empty():
		var d := Vector2i.ZERO
		if event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"): d.x = -1
		elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"): d.x = 1
		elif event.is_action_pressed("ui_up") or event.is_action_pressed("move_up"): d.y = -1
		elif event.is_action_pressed("ui_down") or event.is_action_pressed("move_down"): d.y = 1
		elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			_pick_or_drop()
			get_viewport().set_input_as_handled()
			return
		else:
			return
		var c := _cursor % 10 + d.x
		var r := _cursor / 10 + d.y
		_cursor = clampi(r, 0, 2) * 10 + clampi(c, 0, 9)
		_refresh_slots()
	else:
		return
	get_viewport().set_input_as_handled()
