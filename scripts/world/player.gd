extends CharacterBody2D
## Player
## Walks with WASD/arrows, uses the held tool or item with Space/left click, talks and
## interacts with E, gives gifts with G and switches hotbar slots with 1-0 or the mouse wheel.
## The sprite sheet is built from your Aseprite file by tools/build_chars.py:
## 64x48 frames, one animation per row (see ROWS below), feet at (32, 39).

const T := 16
const SHEET := "res://assets/generated/characters/player.png"
const RECOLOR := "res://assets/generated/characters/player_recolor.gdshader"
const HFRAMES := 13
const VFRAMES := 11
## row index, frame count, frames per second
const ROWS := {
	"idle_s": [0, 4, 5.0], "idle_e": [1, 4, 5.0], "idle_ne": [2, 4, 5.0], "idle_n": [3, 4, 5.0],
	"walk_s": [4, 8, 10.0], "walk_e": [5, 8, 10.0], "walk_ne": [6, 8, 10.0], "walk_n": [7, 8, 10.0],
	"dig": [8, 13, 28.0], "water": [9, 5, 13.0], "doing": [10, 8, 20.0],
}
const EMOTES := {
	"love": "res://assets/sunnyside/ui/expression_love.png", "happy": "res://assets/sunnyside/ui/happiness_01.png",
	"chat": "res://assets/sunnyside/ui/expression_chat.png", "stress": "res://assets/sunnyside/ui/expression_stress.png",
	"alert": "res://assets/sunnyside/ui/expression_alerted.png", "confused": "res://assets/sunnyside/ui/expression_confused.png",
	"sad": "res://assets/sunnyside/ui/happiness_03.png", "working": "res://assets/sunnyside/ui/expression_working.png",
}

var facing := Vector2i(0, 1)
var dir_name := "s"
var sprite: Sprite2D
var cursor: Sprite2D
var emote_sprite: Sprite2D
var _anim := "idle_s"
var _anim_time := 0.0
var _action_time := 0.0       # > 0 while a tool animation plays (movement is paused)
var _emote_time := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	var shape := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(10, 6)
	shape.shape = r
	shape.position = Vector2(0, -3)
	add_child(shape)

	sprite = Sprite2D.new()
	sprite.hframes = HFRAMES
	sprite.vframes = VFRAMES
	sprite.centered = false
	sprite.offset = Vector2(-32, -39)
	add_child(sprite)
	apply_appearance()

	emote_sprite = Sprite2D.new()
	emote_sprite.position = Vector2(0, -30)
	emote_sprite.visible = false
	emote_sprite.z_index = 20
	add_child(emote_sprite)

	cursor = Sprite2D.new()
	cursor.texture = load("res://assets/generated/ui/tile_cursor.png")
	cursor.centered = false
	cursor.top_level = true
	cursor.z_index = 4
	cursor.visible = false
	add_child(cursor)


func _physics_process(delta: float) -> void:
	if _emote_time > 0.0:
		_emote_time -= delta
		emote_sprite.visible = _emote_time > 0.0
	if _action_time > 0.0:
		_action_time -= delta
		_animate(delta)
		velocity = Vector2.ZERO
		return

	var input := Vector2.ZERO
	if not Game.is_locked() and not World.busy:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input != Vector2.ZERO:
		if absf(input.x) > absf(input.y):
			face("e" if input.x > 0 else "w")
		else:
			face("s" if input.y > 0 else "n")
	velocity = input.normalized() * float(Data.cfg("player_speed", 72))
	move_and_slide()

	if input != Vector2.ZERO and not Game.is_locked():
		_check_warp_and_doors()
	_anim = ("walk_" if input != Vector2.ZERO else "idle_") + _row_dir()
	_animate(delta)
	_update_cursor()


## Loads the sheet for the chosen hairstyle and recolours hair/shirt/pants to match
## the character-creator choices. Called on spawn and whenever the look changes.
func apply_appearance() -> void:
	if sprite == null:
		return
	var look: Dictionary = Game.appearance
	var style := str(look.get("hair", "bowl"))
	var path := "res://assets/generated/characters/player_%s.png" % style
	if ResourceLoader.exists(path):
		sprite.texture = load(path)
		var mat := ShaderMaterial.new()
		mat.shader = load(RECOLOR)
		mat.set_shader_parameter("hair_col", Color(str(look.get("hair_col", "#6b4330"))))
		mat.set_shader_parameter("shirt_col", Color(str(look.get("shirt_col", "#c63344"))))
		mat.set_shader_parameter("pants_col", Color(str(look.get("pants_col", "#334069"))))
		sprite.material = mat
	else:
		sprite.texture = load(SHEET)
		sprite.material = null


func _row_dir() -> String:
	match dir_name:
		"n": return "n"
		"e", "w": return "e"
	return "s"


func _animate(delta: float) -> void:
	var row: Array = ROWS.get(_anim, ROWS["idle_s"])
	_anim_time += delta
	var f := int(_anim_time * float(row[2]))
	if _anim in ["dig", "water", "doing"]:
		f = mini(f, int(row[1]) - 1)
	else:
		f = f % int(row[1])
	sprite.frame = int(row[0]) * HFRAMES + f
	sprite.flip_h = dir_name == "w"


func face(d: String) -> void:
	dir_name = d
	match d:
		"n": facing = Vector2i(0, -1)
		"e": facing = Vector2i(1, 0)
		"w": facing = Vector2i(-1, 0)
		_: facing = Vector2i(0, 1)
	if sprite and _action_time <= 0.0:
		_anim = "idle_" + _row_dir()
		_animate(0.0)


func face_toward(pos: Vector2) -> void:
	var d := pos - position
	if absf(d.x) > absf(d.y):
		face("e" if d.x > 0 else "w")
	else:
		face("s" if d.y > 0 else "n")


func emote(icon: String) -> void:
	emote_sprite.texture = load(EMOTES.get(icon, EMOTES["chat"]))
	emote_sprite.visible = true
	_emote_time = 1.6


## The tile the player is standing on, and the one in front of them.
func cell() -> Vector2i:
	return Vector2i(floori(position.x / T), floori((position.y - 4.0) / T))


func target_cell() -> Vector2i:
	return cell() + facing


func _play_action(anim: String, seconds: float) -> void:
	_anim = anim
	_anim_time = 0.0
	_action_time = seconds


func _check_warp_and_doors() -> void:
	var map = World.current_map
	if map == null:
		return
	var w: Dictionary = map.warp_at(cell())
	if not w.is_empty():
		World.change_map(str(w.to), str(w.get("spawn", "default")))
		return
	# Walking into a door opens it
	if get_slide_collision_count() > 0:
		var d: Dictionary = map.door_at(target_cell())
		if not d.is_empty() and not d.has("locked"):
			World.use_door(d)


func _update_cursor() -> void:
	var show := false
	if World.current_map_id == "farm" and not Game.is_locked():
		var id := Inventory.held_id()
		var t := Data.item_type(id)
		if t == "tool" or t == "seed":
			var c := target_cell()
			if Farm.is_farmable(c) or Farm.tiles.has(c):
				show = true
				cursor.global_position = Vector2(c.x * T - 2, c.y * T - 2)
	cursor.visible = show


# ------------------------------------------------------------------ input

func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed():
		return
	if Game.is_locked() or World.busy or _action_time > 0.0 or not World.can_interact():
		return
	for i in Inventory.HOTBAR:
		if event.is_action_pressed("slot_%d" % ((i + 1) % 10)):
			Inventory.select(i)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("slot_next"):
		Inventory.cycle(1)
	elif event.is_action_pressed("slot_prev"):
		Inventory.cycle(-1)
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_interact()
	elif event.is_action_pressed("gift"):
		get_viewport().set_input_as_handled()
		var npc: String = World.current_map.npc_in_front(position, Vector2(facing))
		if npc != "":
			World.gift(npc)
		else:
			Game.notify("Face someone and press G to give them the item you're holding.")
	elif event.is_action_pressed("use_tool"):
		get_viewport().set_input_as_handled()
		_use_held()


func _interact() -> void:
	var map = World.current_map
	var npc: String = map.npc_in_front(position, Vector2(facing))
	if npc != "":
		World.talk(npc)
		return
	var c := target_cell()
	var e: Dictionary = map.interact_at(c)
	if e.is_empty():
		e = map.interact_at(cell())
	if not e.is_empty():
		World.interact(e)
		return
	var d: Dictionary = map.door_at(c)
	if not d.is_empty():
		World.use_door(d)
		return
	if World.current_map_id == "farm" and Farm.is_ready(c):
		_harvest(c)
		return
	if Data.item_type(Inventory.held_id()) == "food":
		_eat()


func _use_held() -> void:
	var id := Inventory.held_id()
	if id == "":
		return
	var item := Data.item(id)
	var c := target_cell()
	var on_farm := World.current_map_id == "farm"
	match str(item.get("type", "")):
		"tool":
			match str(item.get("tool", "")):
				"hoe":
					if not on_farm or not Farm.is_farmable(c):
						Game.notify("You can only till the farm field.")
						return
					if Farm.is_debris(c):
						if not Game.use_energy(Game.tool_cost("hoe")):
							return
						var kind := Farm.clear_debris(c)
						Audio.play_sfx("hoe")
						_play_action("dig", 0.47)
						Game.notify("Cleared the %s." % ("rock" if kind == "stone" else "weeds"))
						return
					if Farm.tiles.has(c):
						return
					if not Game.use_energy(Game.tool_cost("hoe")):
						return
					Farm.till(c)
					Audio.play_sfx("hoe")
					_play_action("dig", 0.47)
				"watering_can":
					if not on_farm or not Farm.tiles.has(c):
						return
					if Farm.get_tile(c).watered:
						return
					if not Game.use_energy(Game.tool_cost("watering_can")):
						return
					Farm.water(c)
					Audio.play_sfx("water")
					_play_action("water", 0.4)
				"hand":
					if on_farm and Farm.is_ready(c):
						_harvest(c)
		"seed":
			if not on_farm:
				return
			var r := Farm.plant(c, str(item.get("crop", "")))
			if r != "":
				if Farm.tiles.has(c) or Farm.is_farmable(c):
					Game.notify(r)
				return
			if not Game.use_energy(int(Data.cfg("energy_cost", {}).get("plant", 1))):
				Farm.tiles[c].crop = ""
				Farm.tile_changed.emit(c)
				return
			Inventory.remove_from_slot(Inventory.selected, 1)
			Audio.play_sfx("plant")
			_play_action("doing", 0.35)
		"food":
			_eat()
		"crop", "gift", "bouquet":
			Game.notify("Press G to give this to someone, or put it in the shipping bin.")


func _harvest(c: Vector2i) -> void:
	var crop_id := str(Farm.get_tile(c).crop)
	var produce: String = str(Data.crops.get(crop_id, {}).get("produce", ""))
	var qty := Farm.harvest_yield(crop_id)
	if not Inventory.can_add(produce, qty):
		Game.notify("Your inventory is full.")
		return
	if not Game.use_energy(int(Data.cfg("energy_cost", {}).get("harvest", 1))):
		return
	Farm.harvest(c)
	Inventory.add(produce, qty)
	Audio.play_sfx("harvest")
	_play_action("doing", 0.35)
	Game.pickup(produce, qty)
	Story.on_harvest()


func _eat() -> void:
	var id := Inventory.held_id()
	var gain := int(Data.item(id).get("energy", 0))
	if gain <= 0:
		return
	if Game.energy >= Game.max_energy:
		Game.notify("You're not hungry right now.")
		return
	Inventory.remove_from_slot(Inventory.selected, 1)
	Game.set_energy(Game.energy + gain)
	Audio.play_sfx("eat")
	Game.notify("You ate the %s. +%d energy" % [Data.item_name(id), gain])
