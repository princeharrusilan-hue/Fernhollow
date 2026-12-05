extends Control
## "The End" card shown after the story's final scene. The game carries on afterwards.

signal closed

const UI = preload("res://scripts/ui/ui_kit.gd")

var _opened_at := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for landscape in ["dawn", "valley", "meadow"]:
		var layer := Sprite2D.new()
		layer.centered = false
		layer.texture = load("res://assets/generated/title/%s.png" % landscape)
		add_child(layer)
	add_child(UI.dim(0.40))
	var paper := UI.box(Rect2(54, 34, 372, 202))
	add_child(paper)
	var leaf := UI.icon(preload("res://assets/interface/fern.png"), Vector2(34, 24))
	leaf.position = Vector2(169, 8)
	paper.add_child(leaf)
	var t := UI.heading("The End", 25)
	t.position = Vector2(0, 30)
	t.size = Vector2(372, 33)
	paper.add_child(t)
	var partner := ""
	for npc in Data.romance.keys():
		if Relationships.is_partner(npc):
			partner = Data.npc_name(npc)
	var text := "Grandpa's letters are all found, and %s is home.\n\n" % Game.display_farm_name(Game.farm_name)
	if partner != "":
		text += "You and %s look after the farm together now.\n\n" % partner
	text += "Thank you for playing Fernhollow.\nThe farm, the town and the seasons carry on. Keep farming as long as you like."
	var b := UI.prose(text, UI.FONT_SIZE, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.position = Vector2(80, 101)
	b.size = Vector2(320, 100)
	add_child(b)
	var c := UI.button("Keep farming (E)", Vector2(130, 19))
	c.position = Vector2(175, 207)
	c.pressed.connect(close)
	add_child(c)
	c.call_deferred("grab_focus")
	_opened_at = Time.get_ticks_msec()


func close() -> void:
	closed.emit()


func _input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed() or Time.get_ticks_msec() - _opened_at < 800:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close()
