extends RefCounted
## UI kit: shared colours, the game's Theme (built from Fernhollow’s wood and paper frames) and
## small helpers that create labels, panels and buttons in code.
## Use it with:  const UI = preload("res://scripts/ui/ui_kit.gd")

const BOX_LIGHT := "res://assets/interface/maple_frame.png"
const BOX_DARK := "res://assets/interface/moss.png"
const BOX_WHITE := "res://assets/interface/paper.png"
const POCKET := "res://assets/interface/pocket.png"
const SELECTED := "res://assets/interface/selected.png"
const FIELD_FONT = preload("res://assets/interface/FernhollowField.ttf")
## Covers characters outside the pixel alphabet in player-entered names.
const FALLBACK_FONT = preload("res://assets/fonts/game_font.ttf")
const DISPLAY_FONT = preload("res://assets/interface/FernhollowSignwriter.ttf")

const INK := Color("342d25")
const INK_SOFT := Color("65533d")
const PAPER := Color("fff1d1")
const WHITE := Color("fff9e9")
const GOLD := Color("f5cc80")
const GREEN := Color("86ae75")
const LEAF_INK := Color("34573f")
const AMBER_INK := Color("7c5025")
const RED := Color("ae423d")
const FONT_SIZE := 10
const HEADING_SIZE := 16
const TITLE_SIZE := 28

static var _theme: Theme = null
static var _sign_face: FontVariation


static func style(tex_path: String, margin := 4) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(tex_path)
	var edge := 6 if tex_path == BOX_LIGHT else 4
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	sb.texture_margin_left = edge
	sb.texture_margin_top = edge
	sb.texture_margin_right = edge
	sb.texture_margin_bottom = edge
	sb.content_margin_left = margin
	sb.content_margin_top = margin
	sb.content_margin_right = margin
	sb.content_margin_bottom = margin
	return sb


## The Theme applied to all UI. Built once.
static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font_size = FONT_SIZE
	var face := FontVariation.new()
	face.base_font = FIELD_FONT
	face.fallbacks = [FALLBACK_FONT]
	t.default_font = face
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "Panel", style(BOX_LIGHT))
	t.set_stylebox("panel", "PanelContainer", style(BOX_LIGHT, 6))
	var idle := style("res://assets/interface/oak_button.png", 2)
	var hover := style("res://assets/interface/honey_button.png", 2)
	var pressed := style(SELECTED, 2)
	var disabled := style("res://assets/interface/quiet_button.png", 2)
	for surface in [idle, hover, pressed, disabled]:
		surface.content_margin_left = 5
		surface.content_margin_right = 5
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color("456940")
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(1)
	t.set_stylebox("normal", "Button", idle)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("hover_pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_stylebox("focus", "Button", focus)
	for key in ["font_color", "font_hover_color", "font_focus_color"]:
		t.set_color(key, "Button", INK)
	for key in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(key, "Button", WHITE)
	t.set_color("font_disabled_color", "Button", INK_SOFT)
	t.set_stylebox("normal", "LineEdit", style(BOX_WHITE, 5))
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("selection_color", "LineEdit", LEAF_INK)
	t.set_color("font_selected_color", "LineEdit", WHITE)
	t.set_stylebox("panel", "TooltipPanel", style(BOX_DARK, 5))
	t.set_color("font_color", "TooltipLabel", WHITE)
	t.set_font_size("font_size", "TooltipLabel", 10)
	var rail := StyleBoxFlat.new()
	rail.bg_color = Color("dac7a1")
	rail.content_margin_left = 3
	var thumb := StyleBoxFlat.new()
	thumb.bg_color = Color("6b8167")
	thumb.content_margin_left = 3
	t.set_stylebox("scroll", "VScrollBar", rail)
	for key in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(key, "VScrollBar", thumb)
	t.set_color("caret_color", "LineEdit", INK)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_constant("separation", "VBoxContainer", 2)
	t.set_constant("separation", "HBoxContainer", 3)
	t.set_constant("h_separation", "GridContainer", 2)
	t.set_constant("v_separation", "GridContainer", 2)
	_theme = t
	return t


static func label(text: String, size := FONT_SIZE, color := INK, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.theme = theme()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = text
	return l


## Display letters are cut from the title-screen sign alphabet.
static func heading(text: String, size := HEADING_SIZE, color := LEAF_INK, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := label(text, size, color, align)
	if _sign_face == null:
		_sign_face = FontVariation.new()
		_sign_face.base_font = DISPLAY_FONT
		_sign_face.fallbacks = [FIELD_FONT, FALLBACK_FONT]
	l.add_theme_font_override("font", _sign_face)
	return l


static func prose(text: String, size := FONT_SIZE, color := INK, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := label(text, size, color, align)
	l.add_theme_constant_override("line_spacing", 1)
	return l


## A painted nameplate with room for an optional right-aligned value.
static func nameplate(parent: Control, rect: Rect2, title: String, value := "") -> Label:
	var band := box(rect, "res://assets/interface/oak_button.png")
	parent.add_child(band)
	var name_label := heading(title, 16, Color("703d32"), HORIZONTAL_ALIGNMENT_CENTER if value.is_empty() else HORIZONTAL_ALIGNMENT_LEFT)
	name_label.position = Vector2(9, 0)
	name_label.size = Vector2(rect.size.x - 18, rect.size.y - 2)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	band.add_child(name_label)
	if not value.is_empty():
		var detail := label(value, 10, INK, HORIZONTAL_ALIGNMENT_RIGHT)
		detail.position = Vector2(rect.size.x * 0.5, 0)
		detail.size = Vector2(rect.size.x * 0.5 - 10, rect.size.y - 2)
		detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		band.add_child(detail)
	return name_label


## A 9-slice box (NinePatchRect) at a fixed rectangle.
static func box(rect: Rect2, tex_path := BOX_LIGHT) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.texture = load(tex_path)
	var edge := 6 if tex_path == BOX_LIGHT else 4
	n.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE
	n.patch_margin_left = edge
	n.patch_margin_top = edge
	n.patch_margin_right = edge
	n.patch_margin_bottom = edge
	n.position = rect.position
	n.size = rect.size
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n


static func button(text: String, min_size := Vector2(0, 14)) -> Button:
	var b := Button.new()
	b.theme = theme()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	return b


static func icon(tex: Texture2D, size := Vector2(16, 16)) -> TextureRect:
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.texture = tex
	r.custom_minimum_size = size
	r.size = size
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Native-size illustrations retain the pixel grid of the world sprites.
static func artwork(parent: Control, tex: Texture2D, at: Vector2) -> TextureRect:
	var art := icon(tex, tex.get_size())
	art.position = at
	parent.add_child(art)
	return art


## Full-screen dark backdrop for menus.
static func dim(alpha := 0.45) -> ColorRect:
	var c := ColorRect.new()
	c.color = Color(0.07, 0.13, 0.11, alpha)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	return c


## A portrait texture for an NPC and emotion. Uses the 64x64 portrait sheet if there is one.
static func portrait(npc: String, emotion := "neutral") -> Texture2D:
	if npc == "player" or npc == "":
		return load("res://assets/generated/portraits/player.png") if npc == "player" else null
	var d := Data.npc(npc)
	var path := str(d.get("portrait", ""))
	if path != "" and ResourceLoader.exists(path):
		var sheet: Texture2D = load(path)
		var frames := int(d.get("portrait_frames", 1))
		var idx := int({"neutral": 0, "happy": 1, "sad": 2, "unique": 3, "love": 4, "angry": 5}.get(emotion, 0))
		if idx >= frames:
			idx = 0
		var cols := maxi(1, int(sheet.get_width() / 64))
		var a := AtlasTexture.new()
		a.atlas = sheet
		a.region = Rect2((idx % cols) * 64, int(idx / cols) * 64, 64, 64)
		return a
	var small := str(d.get("portrait_small", ""))
	return load(small) if small != "" and ResourceLoader.exists(small) else null


## Small head icon (from the character sprite) for lists and the calendar.
static func head(npc: String) -> Texture2D:
	var p := "res://assets/generated/portraits/%s.png" % npc
	return load(p) if ResourceLoader.exists(p) else null


static func hearts_row(npc: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	var full: Texture2D = load("res://assets/generated/ui/heart_full.png")
	var empty: Texture2D = load("res://assets/generated/ui/heart_empty.png")
	var h := Relationships.hearts(npc)
	var cap := int(Data.cfg("friendship", {}).get("max_hearts", 10))
	for i in cap:
		row.add_child(icon(full if i < h else empty, Vector2(9, 8)))
	return row
