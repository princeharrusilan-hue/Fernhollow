extends Control
## A sunrise over the Fernhollow valley. The title controls are native, focusable buttons.

const UI = preload("res://scripts/ui/ui_kit.gd")
const OptionsPanel = preload("res://scripts/ui/options_panel.gd")
const CharacterCreator = preload("res://scripts/ui/character_creator.gd")
const CARD_ART = preload("res://assets/generated/title/actions.png")
const UTILITY_ART = preload("res://assets/generated/title/utilities.png")
const DESIGN_SIZE := Vector2(480, 270)
const ACTION_NAMES := ["New game", "Load farm", "Options", "Exit game", "Credits"]
const CLOUD_SPEEDS := [1.2, 0.75, 1.0, 0.70, 0.86]

@onready var _stage: Control = $Stage
@onready var _clouds: Node2D = $Stage/Clouds
@onready var _sails: Sprite2D = $Stage/Farm/Sails
@onready var _smoke: Sprite2D = $Stage/Farm/Smoke
@onready var _shine: Sprite2D = $Stage/Farm/WaterShine
@onready var _cow: Sprite2D = $Stage/Farm/Cow
@onready var _hen: Sprite2D = $Stage/Farm/Hen
@onready var _hen_origin := _hen.position
@onready var _buttons: Array[TextureButton] = [%NewGame, %LoadGame, %Options, %ExitGame, %Credits]
@onready var _save_text: Label = $Stage/SavedFarm
@onready var _save_date: Label = $Stage/SaveDate
var _cloud_starts := PackedFloat32Array()
var _time := 0.0
var _modal: Control
var _slot_prompt: Control
var _slot_opener: Button
var _return_focus: TextureButton
var _last_focus_cue_ms := -1000
var _navigation_ready := false


func _ready() -> void:
	theme = UI.theme()
	Clock.running = false
	for cloud: Sprite2D in _clouds.get_children():
		_cloud_starts.append(cloud.position.x)
	for i in _buttons.size():
		var button := _buttons[i]
		button.mouse_entered.connect(_navigation_sound)
		button.focus_entered.connect(_navigation_sound)
		if button == %Credits:
			_set_card_art(button, UTILITY_ART, 0)
		else:
			_set_card_art(button, CARD_ART, i)
			button.focus_entered.connect(_remember_row_focus.bind(button))
		if "accessibility_name" in button:
			button.set("accessibility_name", ACTION_NAMES[i])
	%NewGame.pressed.connect(_new_game)
	%LoadGame.pressed.connect(_load_game)
	%Options.pressed.connect(_show_options)
	%ExitGame.pressed.connect(func(): get_tree().quit())
	%Credits.pressed.connect(_show_credits)

	%LoadGame.tooltip_text = "Choose one of three farms or story checkpoints"
	_wire_focus()
	%LoadGame.call_deferred("grab_focus")
	resized.connect(_fit_stage)
	_fit_stage()
	Audio.set_scene_audio("title", "title")
	set_deferred("_navigation_ready", true)


func _navigation_sound() -> void:
	if not _navigation_ready or is_instance_valid(_modal):
		return
	var now := Time.get_ticks_msec()
	if now - _last_focus_cue_ms >= 90:
		Audio.play_sfx("focus")
		_last_focus_cue_ms = now


func _set_card_art(button: TextureButton, sheet: Texture2D, column: int) -> void:
	var tile := button.texture_normal.get_size()
	var rows := [&"texture_hover", &"texture_pressed", &"texture_disabled", &"texture_focused"]
	for i in rows.size():
		var frame := AtlasTexture.new()
		frame.atlas = sheet
		frame.region = Rect2(Vector2(column * tile.x, (i + 1) * tile.y), tile)
		frame.filter_clip = true
		button.set(rows[i], frame)

	# Use the illuminated sign for both pointer and keyboard selection.
	var idle_face := button.texture_normal
	button.focus_entered.connect(func(): button.texture_normal = button.texture_hover)
	button.focus_exited.connect(func(): button.texture_normal = idle_face)


func _fit_stage() -> void:
	var factor := minf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)
	_stage.scale = Vector2.ONE * factor
	_stage.position = ((size - DESIGN_SIZE * factor) * 0.5).round()


func _wire_focus() -> void:
	var row: Array[TextureButton] = []
	for b in _buttons:
		b.focus_mode = Control.FOCUS_NONE if b.disabled else Control.FOCUS_ALL
		if b != %Credits and not b.disabled:
			row.append(b)
	for i in row.size():
		var b := row[i]
		var previous := b.get_path_to(row[posmod(i - 1, row.size())])
		var following := b.get_path_to(row[(i + 1) % row.size()])
		b.focus_neighbor_left = previous
		b.focus_neighbor_right = following
		b.focus_neighbor_top = b.get_path_to(%Credits)
		b.focus_neighbor_bottom = b.get_path_to(%Credits)
		b.focus_previous = b.get_path_to(%Credits) if i == 0 else previous
		b.focus_next = b.get_path_to(%Credits) if i == row.size() - 1 else following
	%Credits.focus_previous = %Credits.get_path_to(row.back())
	%Credits.focus_next = %Credits.get_path_to(row.front())
	%Credits.focus_neighbor_left = %Credits.focus_previous
	%Credits.focus_neighbor_right = %Credits.focus_next
	if %Credits.focus_neighbor_top.is_empty():
		_remember_row_focus(%ExitGame)


func _remember_row_focus(button: TextureButton) -> void:
	var back: NodePath = %Credits.get_path_to(button)
	%Credits.focus_neighbor_top = back
	%Credits.focus_neighbor_bottom = back


func _show_save_text(farm_line: String, date_line := "") -> void:
	_save_text.text = farm_line
	_save_text.show()
	_save_date.text = date_line
	_save_date.visible = not date_line.is_empty()


func _panel(bounds: Rect2) -> NinePatchRect:
	var box := UI.box(bounds)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	return box


func _open_modal(panel: Control, opener: TextureButton) -> void:
	Audio.play_sfx("menu_open")
	_modal = panel
	_return_focus = opener
	for b in _buttons:
		b.focus_mode = Control.FOCUS_NONE
	_stage.add_child(panel)
	panel.tree_exited.connect(_modal_closed, CONNECT_ONE_SHOT)


func _modal_closed() -> void:
	_modal = null
	if is_inside_tree() and not is_queued_for_deletion():
		_wire_focus()
		if is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree() and not _return_focus.disabled:
			_return_focus.grab_focus()


func _new_game() -> void:
	_show_slots(true)


func _load_game() -> void:
	_show_slots(false)


func _show_slots(creating: bool) -> void:
	if is_instance_valid(_modal):
		return
	var panel := _dialog("Choose a new farm slot" if creating else "Load a farm", Rect2(46, 27, 388, 216), %NewGame if creating else %LoadGame)
	var first: Button
	for slot in range(1, SaveManager.SLOT_COUNT + 1):
		var personal := SaveManager.has_save(slot)
		var info := SaveManager.save_info(slot)
		var builtin: String = SaveManager.CHECKPOINT_NAMES[slot - 1]
		var caption := ""
		if creating and not personal:
			caption = "Available for a new farm"
		elif info.is_empty():
			caption = "Unreadable save"
		else:
			caption = ("%s · %s" % [info.farm_name, info.player_name]) if personal else builtin
		var y := 32 + (slot - 1) * 51
		var card := UI.button("Slot %d   %s" % [slot, caption], Vector2(280 if personal and not creating else 360, 25))
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.clip_text = true
		card.position = Vector2(14, y)
		card.disabled = not creating and info.is_empty()
		card.pressed.connect(_choose_slot.bind(slot, creating, false, card))
		panel.add_child(card)
		if personal and not creating:
			var replay := UI.button("Checkpoint", Vector2(77, 25))
			replay.position = Vector2(298, y)
			replay.tooltip_text = "Replay " + builtin
			replay.pressed.connect(_choose_slot.bind(slot, false, true, replay))
			panel.add_child(replay)
		var detail := ""
		if creating and not personal:
			detail = "Your new farm will save here."
		elif not info.is_empty():
			detail = "%s %d, Year %d  ·  %sg" % [info.season, info.day, info.year, Story._commas(info.money)]
			if not personal:
				detail = "%s  ·  %s" % [info.farm_name, detail]
		var line := UI.label(detail, 10, UI.INK_SOFT)
		line.position = Vector2(20, y + 28)
		panel.add_child(line)
		if first == null and not card.disabled:
			first = card
	if first:
		first.call_deferred("grab_focus")


func _choose_slot(slot: int, creating: bool, replay: bool, opener: Button) -> void:
	if is_instance_valid(_slot_prompt) or _modal.is_queued_for_deletion():
		return
	Audio.play_sfx("select")
	if not SaveManager.has_save(slot) or not (creating or replay):
		_start_slot(slot, creating, replay)
		return

	_slot_opener = opener
	_slot_prompt = UI.dim(0.48)
	_modal.add_child(_slot_prompt)
	var box := _panel(Rect2(95, 77, 290, 116))
	_slot_prompt.add_child(box)
	var title := "New farm · Slot %d" if creating else "Checkpoint · Slot %d"
	UI.nameplate(box, Rect2(5, 5, 280, 23), title % slot)

	var warning := "Starting a new farm will replace\nthe save in Slot %d." if creating else "Sleeping at the checkpoint will replace\nyour saved progress in Slot %d."
	var message := UI.prose(warning % slot, 10, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	message.position = Vector2(10, 31)
	message.size = Vector2(270, 44)
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(message)

	var proceed := UI.button("Continue", Vector2(90, 22))
	proceed.position = Vector2(49, 80)
	box.add_child(proceed)
	proceed.pressed.connect(_start_slot.bind(slot, creating, replay), CONNECT_ONE_SHOT)
	var cancel := UI.button("Cancel", Vector2(90, 22))
	cancel.position = Vector2(151, 80)
	box.add_child(cancel)
	cancel.pressed.connect(_cancel_slot_prompt)
	for button: Button in [proceed, cancel]:
		var other := button.get_path_to(cancel if button == proceed else proceed)
		button.focus_next = other
		button.focus_previous = other
		button.focus_neighbor_left = other
		button.focus_neighbor_right = other
		button.focus_neighbor_top = NodePath(".")
		button.focus_neighbor_bottom = NodePath(".")
	cancel.grab_focus()


func _cancel_slot_prompt() -> void:
	Audio.play_sfx("menu_close")
	_slot_prompt.hide()
	_slot_prompt.queue_free()
	_slot_prompt = null
	_slot_opener.grab_focus()
	_slot_opener = null


func _start_slot(slot: int, creating: bool, replay: bool) -> void:
	if creating:
		var previous := _modal
		previous.queue_free()
		await previous.tree_exited
		var creator := CharacterCreator.new()
		creator.slot = slot
		_open_modal(creator, %NewGame)
	elif not World.continue_game(slot, replay):
		_modal.queue_free()
		_show_save_text("Could not open Slot %d." % slot)


func _dialog(title: String, bounds: Rect2, opener: TextureButton) -> NinePatchRect:
	var overlay := UI.dim(0.53)
	_open_modal(overlay, opener)
	var box := _panel(bounds)
	overlay.add_child(box)
	UI.nameplate(box, Rect2(5, 5, bounds.size.x - 10, 23), title)
	var back := UI.button("Back", Vector2(88, 18))
	back.position = Vector2((bounds.size.x - 88.0) / 2.0, bounds.size.y - 27.0)
	back.pressed.connect(_dismiss_modal)
	box.add_child(back)
	back.call_deferred("grab_focus")
	return box


func _show_options() -> void:
	if is_instance_valid(_modal):
		return
	var box := _dialog("Options", Rect2(89, 45, 302, 180), %Options)
	var options := OptionsPanel.new()
	options.position = Vector2(15, 33)
	box.add_child(options)
	options.build(272)


func _show_credits() -> void:
	if is_instance_valid(_modal):
		return
	var box := _dialog("Credits", Rect2(64, 17, 352, 236), %Credits)
	var intro := VBoxContainer.new()
	intro.position = Vector2(12, 32)
	intro.size.x = box.size.x - 24
	intro.add_theme_constant_override("separation", 2)
	box.add_child(intro)
	intro.add_child(UI.heading("Fernhollow", 24))
	intro.add_child(UI.label("A student project for learning game development", 10, UI.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER))

	var rule := ColorRect.new()
	rule.position = Vector2(22, 80)
	rule.size = Vector2(box.size.x - 44, 1)
	rule.color = Color("c7a470")
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rule)

	var columns := HBoxContainer.new()
	columns.position = Vector2(27, 87)
	columns.add_theme_constant_override("separation", 22)
	box.add_child(columns)

	var team := VBoxContainer.new()
	team.custom_minimum_size.x = 119
	team.add_theme_constant_override("separation", 1)
	columns.add_child(team)
	team.add_child(UI.heading("Group members", 12, UI.LEAF_INK, HORIZONTAL_ALIGNMENT_LEFT))
	for member in ["Prince Silan", "Alyza Alfonso", "Mandy Guinday", "Danielle Pascua", "Cj Orbasayan", "Randell Galos", "Celso Almandrez"]:
		team.add_child(UI.label(member))

	var sources := VBoxContainer.new()
	sources.add_theme_constant_override("separation", 4)
	columns.add_child(sources)
	sources.add_child(UI.heading("Art and tools", 12, UI.LEAF_INK, HORIZONTAL_ALIGNMENT_LEFT))
	for credit in [
		["Pixel art and portraits", "Daniel Diggle"],
		["Sunnyside World", "danieldiggle.itch.io/sunnyside"],
		["Engine and fallback font", "Godot 4 and DejaVu Sans"],
	]:
		var pair := VBoxContainer.new()
		pair.add_theme_constant_override("separation", 0)
		sources.add_child(pair)
		pair.add_child(UI.label(credit[0], 10, UI.AMBER_INK))
		pair.add_child(UI.label(credit[1]))


func _dismiss_modal() -> void:
	Audio.play_sfx("menu_close")
	_modal.queue_free()


func _input(event: InputEvent) -> void:
	if is_instance_valid(_modal) and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _modal.is_queued_for_deletion():
			return
		if is_instance_valid(_slot_prompt):
			_cancel_slot_prompt()
		else:
			_dismiss_modal()


func _unhandled_key_input(event: InputEvent) -> void:
	if is_instance_valid(_modal) or event.is_echo() or not event.is_action_pressed("interact"):
		return
	var button := get_viewport().gui_get_focus_owner() as TextureButton
	if button in _buttons and not button.disabled:
		get_viewport().set_input_as_handled()
		button.pressed.emit()


func _process(delta: float) -> void:
	_time += delta
	for i in _clouds.get_child_count():
		var cloud := _clouds.get_child(i) as Sprite2D
		var width := float(cloud.texture.get_width()) / cloud.hframes
		var x: float = _cloud_starts[i] + _time * CLOUD_SPEEDS[i]
		cloud.position.x = roundf(fposmod(x + width, DESIGN_SIZE.x + width) - width)

	_sails.frame = (floori(_time * 5.0) + 3) % _sails.hframes
	_smoke.frame = (floori(_time * 9.0) + 10) % _smoke.hframes
	_cow.frame = floori(_time * 2.5) % _cow.hframes
	_shine.frame = floori(_time * 4.0) % _shine.hframes

	# The hen pauses at either end of a short walk along the near field.
	var stride := _time * 0.48
	_hen.position.x = _hen_origin.x + roundf(5.0 * clampf(1.4 * cos(stride), -1.0, 1.0))
	_hen.flip_h = sin(stride) < 0.0
	_hen.frame = floori(_time * 4.0) % _hen.hframes
