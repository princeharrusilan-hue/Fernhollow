extends CharacterBody2D
## NPC
## A villager on the current map. The map tells it where to stand or walk to (from its
## schedule in data/npcs.json). It uses the same sheet layout as the player.

const T := 16
const HFRAMES := 13
const VFRAMES := 11
const ROWS := {
	"idle_s": [0, 4, 5.0], "idle_e": [1, 4, 5.0], "idle_n": [3, 4, 5.0],
	"walk_s": [4, 8, 9.0], "walk_e": [5, 8, 9.0], "walk_n": [7, 8, 9.0],
}
const EMOTES := {
	"love": "res://assets/sunnyside/ui/expression_love.png", "happy": "res://assets/sunnyside/ui/happiness_01.png",
	"chat": "res://assets/sunnyside/ui/expression_chat.png", "stress": "res://assets/sunnyside/ui/expression_stress.png",
	"alert": "res://assets/sunnyside/ui/expression_alerted.png", "confused": "res://assets/sunnyside/ui/expression_confused.png",
	"sad": "res://assets/sunnyside/ui/happiness_03.png", "working": "res://assets/sunnyside/ui/expression_working.png",
}

var npc_id := ""
var dir_name := "s"
var goal_cell := Vector2i(-1, -1)  # where the schedule wants this NPC
var leaving := false
var sprite: Sprite2D
var emote_sprite: Sprite2D
var _path: Array = []              # remaining cells to walk through
var _goal_face := "s"
var _anim_time := 0.0
var _emote_time := 0.0
var _anim_offset := 0.0


func setup(id: String) -> void:
	npc_id = id
	name = "NPC_" + id


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	var shape := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(10, 6)
	shape.shape = r
	shape.position = Vector2(0, -3)
	add_child(shape)

	sprite = Sprite2D.new()
	sprite.texture = Data.tex(str(Data.npc(npc_id).get("sprite", "")))
	sprite.hframes = HFRAMES
	sprite.vframes = VFRAMES
	sprite.centered = false
	sprite.offset = Vector2(-32, -39)
	add_child(sprite)

	emote_sprite = Sprite2D.new()
	emote_sprite.position = Vector2(0, -30)
	emote_sprite.visible = false
	emote_sprite.z_index = 20
	add_child(emote_sprite)
	_anim_offset = randf() * 2.0


func place(cell: Vector2i, face_dir: String) -> void:
	_path.clear()
	goal_cell = cell
	position = Vector2(cell.x * T + T / 2.0, cell.y * T + 14.0)
	face(face_dir)


## Walks along a list of cells (from the map's pathfinding), then faces `face_dir`.
func walk(path: Array, goal: Vector2i, face_dir: String) -> void:
	goal_cell = goal
	_goal_face = face_dir
	_path = path.duplicate()
	if not _path.is_empty():
		_path.pop_front()   # the first cell is where we already are
	if _path.is_empty():
		place(goal, face_dir)


func leave() -> void:
	leaving = true
	_path.clear()
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.5)
	tw.tween_callback(queue_free)


func face(d: String) -> void:
	dir_name = d


func face_toward(pos: Vector2) -> void:
	var d := pos - position
	if absf(d.x) > absf(d.y):
		face("e" if d.x > 0 else "w")
	else:
		face("s" if d.y > 0 else "n")


func emote(icon: String) -> void:
	emote_sprite.texture = load(EMOTES.get(icon, EMOTES["chat"]))
	emote_sprite.visible = true
	_emote_time = 1.8


func _physics_process(delta: float) -> void:
	if _emote_time > 0.0:
		_emote_time -= delta
		emote_sprite.visible = _emote_time > 0.0
	var moving := false
	if not _path.is_empty() and not Game.is_locked():
		var c: Vector2i = _path[0]
		var target := Vector2(c.x * T + T / 2.0, c.y * T + 14.0)
		var step := float(Data.cfg("npc_speed", 40)) * delta
		var d := target - position
		if absf(d.x) > absf(d.y):
			face("e" if d.x > 0 else "w")
		elif d.length() > 0.01:
			face("s" if d.y > 0 else "n")
		if d.length() <= step:
			position = target
			_path.pop_front()
			if _path.is_empty():
				face(_goal_face)
		else:
			position += d.normalized() * step
		moving = true
	_animate(delta, moving)


func _animate(delta: float, moving: bool) -> void:
	_anim_time += delta
	var rd := "s"
	if dir_name == "n":
		rd = "n"
	elif dir_name == "e" or dir_name == "w":
		rd = "e"
	var row: Array = ROWS[("walk_" if moving else "idle_") + rd]
	var f := int((_anim_time + _anim_offset) * float(row[2])) % int(row[1])
	sprite.frame = int(row[0]) * HFRAMES + f
	sprite.flip_h = dir_name == "w"
