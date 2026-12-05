extends Control
## Calendar (the notice board in the plaza)
## Shows the days of a season with villagers' birthdays (gifts count three times as much
## that day) and festivals. Left/Right switch season, Esc closes.

signal closed

const UI = preload("res://scripts/ui/ui_kit.gd")
const W := 400.0
const H := 220.0
const CW := 52
const CH := 50

var _season := 0
var _panel: NinePatchRect
var _grid: Control
var _title: Label
var _info: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UI.dim())
	_panel = UI.box(Rect2((480 - W) / 2.0, (270 - H) / 2.0 - 6, W, H))
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	UI.artwork(_panel, preload("res://assets/interface/binding.png"), Vector2(0, -6))
	_title = UI.heading("", 14, UI.LEAF_INK, HORIZONTAL_ALIGNMENT_CENTER)
	_title.position = Vector2(0, 9)
	_title.size = Vector2(W, 14)
	_panel.add_child(_title)
	var prev := UI.button("<", Vector2(18, 14))
	prev.position = Vector2(8, 9)
	prev.pressed.connect(_shift.bind(-1))
	_panel.add_child(prev)
	var next := UI.button(">", Vector2(18, 14))
	next.position = Vector2(W - 26, 9)
	next.pressed.connect(_shift.bind(1))
	_panel.add_child(next)
	_grid = Control.new()
	_grid.position = Vector2((W - 7 * CW) / 2.0, 28)
	_panel.add_child(_grid)
	var note := UI.box(Rect2(9, H - 48, W - 18, 39), UI.BOX_WHITE)
	_panel.add_child(note)
	_info = UI.prose("", 10, UI.INK)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.position = Vector2(17, H - 41)
	_info.size = Vector2(W - 34, 27)
	_panel.add_child(_info)
	_season = Clock.season
	_build()


func _shift(d: int) -> void:
	_season = posmod(_season + d, Clock.season_count())
	_build()


func _events_on(day: int) -> Array:
	var out: Array = []
	for f in Data.calendar.get("festivals", []):
		if int(f.get("season", -1)) == _season and int(f.get("day", -1)) == day:
			out.append({"kind": "festival", "text": "%s: %s" % [str(f.get("name", "")), str(f.get("desc", ""))], "short": str(f.get("name", ""))})
	for id in Data.npc_ids():
		var b = Data.npc(id).get("birthday", null)
		if b is Array and int(b[0]) == _season and int(b[1]) == day:
			out.append({"kind": "birthday", "npc": id, "text": "%s's birthday (gifts count extra today)" % Data.npc_name(id), "short": Data.npc_name(id)})
	return out


func _build() -> void:
	for c in _grid.get_children():
		c.queue_free()
	_title.text = "%s - Year %d" % [Clock.season_name(_season), Clock.year]
	for wd in 7:
		var h := UI.label(Clock.weekday_name(false, wd), 10, UI.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
		h.position = Vector2(wd * CW, 0)
		h.size = Vector2(CW, 10)
		_grid.add_child(h)
	var days := Clock.days_per_season()
	var start := Clock.weekday_for(_season, 1)
	for d in range(1, days + 1):
		var slot := start + d - 1
		var col := slot % 7
		var row := slot / 7
		var today := _season == Clock.season and d == Clock.day
		var cell := UI.box(Rect2(col * CW + 1, 15 + row * CH, CW - 2, CH - 2), UI.SELECTED if today else UI.BOX_WHITE)
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		_grid.add_child(cell)
		var num := UI.label(str(d), 10, UI.WHITE if today else UI.INK)
		num.position = Vector2(4, 2)
		cell.add_child(num)
		var ev := _events_on(d)
		if today:
			var marker := UI.label("Today", 10, UI.PAPER)
			marker.position = Vector2(6, 31)
			marker.size.x = CW - 11
			if not _events_on(d).is_empty():
				marker.position = Vector2(17, 2)
			cell.add_child(marker)
		var x := 4
		for e in ev:
			if e.kind == "birthday":
				var ic := UI.icon(UI.head(str(e.npc)), Vector2(20, 18))
				ic.position = Vector2(x, 14)
				cell.add_child(ic)
				x += 22
			else:
				var fl := UI.prose(str(e.short), 9, UI.GOLD)
				fl.position = Vector2(3, 34)
				fl.size = Vector2(CW - 6, 10)
				fl.add_theme_color_override("font_outline_color", UI.INK)
				fl.add_theme_constant_override("outline_size", 2)
				cell.add_child(fl)
				var lantern := AtlasTexture.new()
				lantern.atlas = preload("res://assets/generated/lantern_fair/paper_lanterns.png")
				lantern.region = Rect2(0, 0, 13, 18)
				UI.artwork(cell, lantern, Vector2(CW - 21, 13))
		var texts: Array = []
		for e in ev:
			texts.append(str(e.text))
		var info := "%s %d: %s" % [Clock.season_name(_season), d, "  |  ".join(texts) if not texts.is_empty() else "Nothing special."]
		cell.mouse_entered.connect(func(): _info.text = info)
	_info.text = "Hover over a day to see what's happening. Today is %s, %s %d." % [Clock.weekday_name(true), Clock.season_name(), Clock.day]


func close() -> void:
	closed.emit()


func _input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed():
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		close()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
		_shift(-1)
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
		_shift(1)
	else:
		return
	get_viewport().set_input_as_handled()
