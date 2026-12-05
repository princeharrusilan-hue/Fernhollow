extends Control
## Character creator shown from the title screen before a new game.
## Pick a name, farm name, hairstyle and three colours (hair, shirt, pants) with a
## live animated preview, then Start. Emits nothing; it calls World.start_new_game itself.

const UI = preload("res://scripts/ui/ui_kit.gd")

const STYLES := ["bowl", "short", "mop", "spikey", "curly", "long", "bald"]
const STYLE_NAMES := {"bowl": "Bowl", "short": "Short", "mop": "Mop", "spikey": "Spiky",
	"curly": "Curly", "long": "Long", "bald": "Bald"}
const HAIR_COLS := ["#2a1a12", "#6b4330", "#8a5a2b", "#b5793a", "#caa472", "#d84b3a", "#e0b000", "#ededed", "#5a3a6b", "#2f4f8f"]
const SHIRT_COLS := ["#c63344", "#e07010", "#f0c000", "#3e8948", "#2a7de1", "#7a4fb5", "#ededed", "#2b2b3a"]
const PANTS_COLS := ["#334069", "#3e2731", "#5a3a2a", "#2f5030", "#6b2b3a", "#444a55", "#1c1c28", "#7a5a3a"]

var slot := 1
var _style_i := 0
var _hair_i := 1
var _shirt_i := 0
var _pants_i := 0
var _name_edit: LineEdit
var _farm_edit: LineEdit
var _style_label: Label
var _preview: Sprite2D
var _mat: ShaderMaterial
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	add_child(UI.dim(0.5))

	var box := UI.box(Rect2(58, 12, 364, 252))
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(box)
	UI.nameplate(box, Rect2(5, 4, 354, 22), "Create your farmer")

	# The portrait uses the same valley as the title scene.
	var pv_bg := UI.box(Rect2(14, 34, 101, 176), UI.BOX_DARK)
	box.add_child(pv_bg)
	var valley := TextureRect.new()
	valley.texture = preload("res://assets/interface/farmer_view.png")
	valley.position = Vector2(4, 4)
	valley.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv_bg.add_child(valley)
	_preview = Sprite2D.new()
	_preview.hframes = 13
	_preview.vframes = 11
	_preview.centered = true
	_preview.scale = Vector2(3, 3)
	_preview.position = Vector2(64, 153)
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/generated/characters/player_recolor.gdshader")
	_preview.material = _mat
	box.add_child(_preview)

	# Farmer details and colour choices.
	var x := 132
	_label_at(box, "Name", x, 30)
	_name_edit = LineEdit.new()
	box.add_child(_name_edit)
	_name_edit.position = Vector2(x, 44)
	_name_edit.custom_minimum_size = Vector2(196, 22)
	_name_edit.size = Vector2(196, 22)
	_name_edit.max_length = 14
	_name_edit.text = str(Data.cfg("default_player_name", "Robin"))

	_label_at(box, "Farm name", x, 74)
	_farm_edit = LineEdit.new()
	box.add_child(_farm_edit)
	_farm_edit.position = Vector2(x, 88)
	_farm_edit.custom_minimum_size = Vector2(196, 22)
	_farm_edit.size = Vector2(196, 22)
	_farm_edit.max_length = 16
	_farm_edit.text = Game.display_farm_name("")

	_style_label = _selector(box, "Hairstyle", x, 115, _prev_style, _next_style)
	_swatch_row(box, "Hair", x, 151, HAIR_COLS, _hair_i, func(i): _hair_i = i; _refresh())
	_swatch_row(box, "Shirt", x, 172, SHIRT_COLS, _shirt_i, func(i): _shirt_i = i; _refresh())
	_swatch_row(box, "Pants", x, 193, PANTS_COLS, _pants_i, func(i): _pants_i = i; _refresh())

	var start := UI.button("Start farming", Vector2(160, 22))
	start.position = Vector2(20, 218)
	start.pressed.connect(_start)
	box.add_child(start)
	var back := UI.button("Back", Vector2(160, 22))
	back.position = Vector2(184, 218)
	back.pressed.connect(func(): queue_free())
	box.add_child(back)

	_refresh()
	_name_edit.grab_focus()
	_name_edit.select_all()


func _label_at(parent: Control, text: String, x: int, y: int) -> void:
	var l := UI.label(text, UI.FONT_SIZE, UI.INK_SOFT)
	l.position = Vector2(x, y)
	parent.add_child(l)


func _selector(parent: Control, text: String, x: int, y: int, prev: Callable, nxt: Callable) -> Label:
	_label_at(parent, text, x, y)
	var lb := UI.button("<", Vector2(18, 18))
	lb.position = Vector2(x, y + 13)
	lb.pressed.connect(prev)
	parent.add_child(lb)
	var val := UI.label("", UI.FONT_SIZE, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	val.position = Vector2(x + 20, y + 16)
	val.size = Vector2(138, 14)
	parent.add_child(val)
	var rb := UI.button(">", Vector2(18, 18))
	rb.position = Vector2(x + 160, y + 13)
	rb.pressed.connect(nxt)
	parent.add_child(rb)
	return val


## A row of colour swatches; clicking one selects it and calls pick with its index.
func _swatch_row(parent: Control, text: String, x: int, y: int, cols: Array, selected: int, pick: Callable) -> void:
	_label_at(parent, text, x, y)
	var hb := HBoxContainer.new()
	hb.position = Vector2(x + 42, y)
	hb.add_theme_constant_override("separation", 2)
	parent.add_child(hb)
	var group := ButtonGroup.new()
	for i in cols.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(15, 14)
		b.focus_mode = Control.FOCUS_ALL
		b.toggle_mode = true
		b.button_group = group
		b.set_pressed_no_signal(i == selected)
		b.tooltip_text = "%s colour %d" % [text, i + 1]
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(cols[i])
		sb.set_border_width_all(1)
		sb.border_color = UI.INK
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		var chosen := sb.duplicate() as StyleBoxFlat
		chosen.set_border_width_all(2)
		chosen.border_color = Color("f6c65b")
		b.add_theme_stylebox_override("pressed", chosen)
		b.add_theme_stylebox_override("hover_pressed", chosen)
		var idx := i
		b.pressed.connect(func(): pick.call(idx))
		hb.add_child(b)


func _prev_style() -> void:
	_style_i = (_style_i - 1 + STYLES.size()) % STYLES.size()
	_refresh()


func _next_style() -> void:
	_style_i = (_style_i + 1) % STYLES.size()
	_refresh()


func _refresh() -> void:
	var style: String = STYLES[_style_i]
	_style_label.text = STYLE_NAMES[style]
	_preview.texture = load("res://assets/generated/characters/player_%s.png" % style)
	_mat.set_shader_parameter("hair_col", Color(HAIR_COLS[_hair_i]))
	_mat.set_shader_parameter("shirt_col", Color(SHIRT_COLS[_shirt_i]))
	_mat.set_shader_parameter("pants_col", Color(PANTS_COLS[_pants_i]))


func _process(delta: float) -> void:
	_t += delta
	# idle_s is row 0, 4 frames at 5 fps
	_preview.frame = int(_t * 5.0) % 4


func _start() -> void:
	var look := {
		"hair": STYLES[_style_i],
		"hair_col": HAIR_COLS[_hair_i],
		"shirt_col": SHIRT_COLS[_shirt_i],
		"pants_col": PANTS_COLS[_pants_i],
	}
	if not World.start_new_game(_name_edit.text, look, _farm_edit.text, slot):
		var error := AcceptDialog.new()
		error.dialog_text = "Could not write Slot %d. Check that the save folder is writable." % slot
		add_child(error)
		error.popup_centered()
		error.confirmed.connect(error.queue_free)
