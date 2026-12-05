extends Node2D
## Map
## Builds a playable map from its JSON file (data/maps/<map_id>.json): the ground picture,
## depth-sorted props, collision, doors, exits, interactable objects and the NPCs whose
## schedule puts them here. On the farm it also draws tilled soil and crops.
##
## Each map scene (scenes/maps/*.tscn) is just this script with map_id set.
## The JSON files are produced by tools/build_maps.py from the Sunnyside tileset.

@export var map_id := "farm"

const T := 16
const PLAYER_SCENE := preload("res://scenes/player.tscn")
const LANTERN_FAIR := preload("res://scripts/world/lantern_fair.gd")
const NPC_SCENE := preload("res://scenes/npc.tscn")
const SOIL := {
	"dry": "res://assets/sunnyside/crops/soil_03.png", "wet": "res://assets/sunnyside/crops/soil_04.png",
	"planted_dry": "res://assets/sunnyside/crops/soil_00.png", "planted_wet": "res://assets/sunnyside/crops/soil_01.png",
}

var data: Dictionary = {}
var player: CharacterBody2D
var entities: Node2D        # y-sorted: props, crops, player, NPCs
var floor_layer: Node2D     # rugs, soil: always under characters
var size_px := Vector2.ZERO
var fair: Node2D
var _solid_rows: Array
var astar := AStarGrid2D.new()

var npcs := {}              # npc id -> NPC node
var _scene_actors := {}     # NPCs created only for a cutscene
var _interact := {}         # Vector2i -> entry
var _doors := {}            # Vector2i -> entry
var _warps := {}            # Vector2i -> entry
var _tinted: Array = []     # sprites that take the season tint
var _animated: Array = []   # [sprite, frames, fps]
var _soil := {}             # Vector2i -> Sprite2D
var _crops := {}            # Vector2i -> Sprite2D
var _debris := {}           # Vector2i -> Sprite2D
var _mail_marker: Sprite2D
var _glows: Array = []      # warm light round lamp posts, shown at night
var _animal_marks: Array = []   # eggs on the ground and product bubbles over farm animals
var _time := 0.0


func _ready() -> void:
	data = Data.map(map_id)
	if data.is_empty():
		push_error("Map data missing for " + map_id)
		return
	size_px = Vector2(int(data.width) * T, int(data.height) * T)

	var ground := Sprite2D.new()
	ground.texture = Data.tex(str(data.ground))
	ground.centered = false
	ground.z_index = -10
	add_child(ground)
	_tinted.append(ground)

	floor_layer = Node2D.new()
	floor_layer.z_index = -5
	add_child(floor_layer)

	entities = Node2D.new()
	entities.y_sort_enabled = true
	add_child(entities)

	if str(data.get("overlay", "")) != "":
		var over := Sprite2D.new()
		over.texture = Data.tex(str(data.overlay))
		over.centered = false
		over.z_index = 10
		add_child(over)
		_tinted.append(over)

	_solid_rows = data.get("solid", []).duplicate()
	if str(Clock.festival_today().get("id", "")) == "lantern_fair" and _festival_here():
		fair = LANTERN_FAIR.new()
		add_child(fair)
	_build_props()
	_build_collision()
	_build_pathfinding()
	for e in data.get("interact", []):
		_interact[Vector2i(int(e.x), int(e.y))] = e
	for e in data.get("doors", []):
		_doors[Vector2i(int(e.x), int(e.y))] = e
	for e in data.get("warps", []):
		_warps[Vector2i(int(e.x), int(e.y))] = e

	player = PLAYER_SCENE.instantiate()
	entities.add_child(player)
	_setup_camera()
	if fair:
		fair.open_site(self)

	if map_id == "farm":
		_build_farm_visuals()
		Farm.tile_changed.connect(_update_tile)
		Farm.all_changed.connect(_update_all_tiles)
		Farm.debris_changed.connect(_refresh_debris)
		_refresh_debris()
		Story.mail_changed.connect(_update_mail_marker)
		_update_mail_marker()

	if not data.get("animals", []).is_empty():
		Animals.changed.connect(_refresh_animals)
		_refresh_animals()
	apply_season_tint()
	Clock.season_changed.connect(_on_season_changed)
	refresh_npcs(true)


func _process(delta: float) -> void:
	_time += delta
	for a in _animated:
		var spr: Sprite2D = a[0]
		if is_instance_valid(spr):
			spr.frame = int(_time * float(a[2])) % int(a[1])
	if _mail_marker:
		_mail_marker.offset.y = -4.0 + sin(_time * 4.0) * 1.5
	for mk in _animal_marks:
		if is_instance_valid(mk) and mk.has_meta("bob"):
			mk.offset.y = -8.0 + sin(_time * 3.0 + float(mk.get_meta("bob"))) * 1.5


# ------------------------------------------------------------------ building

func _festival_here() -> bool:
	var f := Clock.festival_today()
	return not f.is_empty() and str(f.get("map", "")) == map_id


func _build_props() -> void:
	var fest := _festival_here()
	for p in data.get("props", []):
		if bool(p.get("festival", false)) and not fest:
			continue
		var s := Sprite2D.new()
		s.texture = Data.tex(str(p.tex))
		s.centered = false
		s.flip_h = bool(p.get("flip", false))
		var frames := int(p.get("frames", 1))
		if frames > 1:
			s.hframes = frames
			if p.has("variant"):
				s.frame = int(p.variant)
			else:
				_animated.append([s, frames, float(p.get("fps", 4.0))])
		if str(p.get("name", "")) == "lamp":
			var lantern := Vector2(float(p.x) + float(p.w) / 2.0, float(p.y) + 6.0)
			_add_glow(lantern, int(p.get("glow_diameter", 56)))
		if p.has("footprint"):
			var f: Array = p.footprint
			var rect := Rect2i(int(f[0]), int(f[1]), int(f[2]), int(f[3]))
			for y in range(rect.position.y, rect.end.y):
				var row: String = _solid_rows[y]
				_solid_rows[y] = row.left(rect.position.x) + "1".repeat(rect.size.x) + row.substr(rect.end.x)
				for x in range(rect.position.x, rect.end.x):
					_interact[Vector2i(x, y)] = {"type": "fair_booth", "activity": p.activity}
			if fair:
				fair.stations[str(p.activity)] = Vector2(rect.position * T) + Vector2(rect.size * T) / 2.0
		if p.has("glow"):
			_add_glow(Vector2(float(p.x) + p.glow[0], float(p.y) + p.glow[1]), int(p.glow[2]))
		for point in p.get("strand_lights", []):
			_add_glow(Vector2(float(p.x) + point[0], float(p.y) + point[1]), 22)
		var layer := str(p.get("layer", "sort"))
		if layer == "floor":
			s.position = Vector2(float(p.x), float(p.y))
			floor_layer.add_child(s)
		elif layer == "top":
			s.position = Vector2(float(p.x), float(p.y))
			s.z_index = 11
			add_child(s)
		else:
			# Y-sorting uses the node's position, so put the origin on the prop's base line.
			s.position = Vector2(float(p.x), float(p.sort_y))
			s.offset = Vector2(0, float(p.y) - float(p.sort_y))
			entities.add_child(s)
		if p.get("festival", false):
			# The fair's dyed fabrics take a little autumn warmth. Evening light still covers the square.
			s.modulate = Color.WHITE.lerp(Clock.season_tint(), 0.3)
		else:
			_tinted.append(s)


func _add_glow(at: Vector2, diameter: int) -> void:
	var g := Sprite2D.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.72, 0.32, 0.75))
	grad.set_color(1, Color(1.0, 0.75, 0.3, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = diameter
	tex.height = diameter
	g.texture = tex
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	g.material = mat
	g.position = at
	g.z_index = 12
	g.modulate.a = 0.0
	add_child(g)
	_glows.append(g)


## 0 = day, 1 = full night. Called by the game scene as the light changes.
func set_night(t: float) -> void:
	for g in _glows:
		g.modulate.a = clampf(t, 0.0, 1.0) * 0.9


func _build_collision() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var rows := _solid_rows
	for y in rows.size():
		var row: String = rows[y]
		var x := 0
		while x < row.length():
			if row[x] == "1":
				var start := x
				while x < row.length() and row[x] == "1":
					x += 1
				_add_box(body, Rect2(start * T, y * T, (x - start) * T, T))
			else:
				x += 1
	# Walls just outside the map edges
	var w := size_px.x
	var h := size_px.y
	_add_box(body, Rect2(-T, -T, w + 2 * T, T))
	_add_box(body, Rect2(-T, h, w + 2 * T, T))
	_add_box(body, Rect2(-T, 0, T, h))
	_add_box(body, Rect2(w, 0, T, h))


func _add_box(body: StaticBody2D, r: Rect2) -> void:
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	cs.position = r.position + r.size / 2.0
	body.add_child(cs)


func _build_pathfinding() -> void:
	astar.region = Rect2i(0, 0, int(data.width), int(data.height))
	astar.cell_size = Vector2(T, T)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()
	var rows := _solid_rows
	var paths: Array = data.get("preferred_paths", [])
	for y in rows.size():
		var row: String = rows[y]
		var path_row := str(paths[y]) if y < paths.size() else ""
		for x in row.length():
			if row[x] == "1":
				astar.set_point_solid(Vector2i(x, y), true)
			elif x < path_row.length() and path_row[x] == "0":
				# Villagers can leave the street to reach gardens and riverside stops.
				astar.set_point_weight_scale(Vector2i(x, y), 2.4)


func _setup_camera() -> void:
	var cam := Camera2D.new()
	var vp := Vector2(ProjectSettings.get_setting("display/window/size/viewport_width", 480),
		ProjectSettings.get_setting("display/window/size/viewport_height", 270))
	# Small rooms are centred on screen instead of pinned to a corner.
	var pad_x := maxf(0.0, (vp.x - size_px.x) / 2.0)
	var pad_y := maxf(0.0, (vp.y - size_px.y) / 2.0)
	cam.limit_left = int(-pad_x)
	cam.limit_top = int(-pad_y)
	cam.limit_right = int(size_px.x + pad_x)
	cam.limit_bottom = int(size_px.y + pad_y)
	player.add_child(cam)
	cam.make_current()


func _on_season_changed(_s: int) -> void:
	apply_season_tint()


func apply_season_tint() -> void:
	var tint := Clock.season_tint() if bool(data.get("outdoor", true)) else Color.WHITE
	for s in _tinted:
		if is_instance_valid(s):
			s.modulate = tint
	for c in _soil.values():
		c.modulate = tint
	for c in _crops.values():
		c.modulate = tint


# ------------------------------------------------------------------ lookups

static func cell_of(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / T), floori((pos.y - 4.0) / T))


static func cell_feet(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * T + T / 2.0, cell.y * T + 14.0)


func spot_cell(spot: String) -> Vector2i:
	var s = data.get("spots", {}).get(spot, null)
	if s == null:
		return Vector2i(-1, -1)
	return Vector2i(int(s[0]), int(s[1]))


func has_spot(spot: String) -> bool:
	return data.get("spots", {}).has(spot)


func is_solid(cell: Vector2i) -> bool:
	var rows := _solid_rows
	if cell.y < 0 or cell.y >= rows.size() or cell.x < 0 or cell.x >= str(rows[cell.y]).length():
		return true
	return str(rows[cell.y])[cell.x] == "1"


func interact_at(cell: Vector2i) -> Dictionary:
	return _interact.get(cell, {})


func door_at(cell: Vector2i) -> Dictionary:
	return _doors.get(cell, {})


func warp_at(cell: Vector2i) -> Dictionary:
	return _warps.get(cell, {})


# ------------------------------------------------------------------ player placement

func place_player(spawn: String) -> void:
	var spawns: Dictionary = data.get("spawns", {})
	var s = spawns.get(spawn, spawns.get("default", [1, 1, "s"]))
	player.position = cell_feet(Vector2i(int(s[0]), int(s[1])))
	player.face(str(s[2]) if s.size() > 2 else "s")


func place_player_at_spot(spot: String, face_dir: String) -> void:
	if not has_spot(spot):
		return
	player.position = cell_feet(spot_cell(spot))
	player.face(face_dir)


# ------------------------------------------------------------------ NPCs

func get_npc(id: String) -> Node:
	if _scene_actors.has(id):
		return _scene_actors[id]
	return npcs.get(id, null)


## The NPC standing in front of a position (within a short distance in the facing direction).
func npc_in_front(pos: Vector2, facing: Vector2) -> String:
	var probe := pos + facing * 12.0 + Vector2(0, -3)
	var best := ""
	var best_d := 13.0
	for dict in [npcs, _scene_actors]:
		for id in dict.keys():
			var n: Node2D = dict[id]
			if not is_instance_valid(n) or n.leaving:
				continue
			var d := n.position.distance_to(probe)
			if d < best_d:
				best_d = d
				best = id
	return best


func npc_at_spot(id: String, spot: String) -> bool:
	if not npcs.has(id) or spot == "" or not has_spot(spot):
		return false
	var n = npcs[id]
	return not n.leaving and cell_of(n.position) == spot_cell(spot)


## Brings NPC schedules up to date. instant = place them straight away (on map load).
func refresh_npcs(instant: bool) -> void:
	if Game.has_lock("cutscene"):
		return
	for id in Data.npc_ids():
		var e := World.schedule_entry(id)
		var here := e.size() >= 3 and str(e[1]) == map_id and has_spot(str(e[2]))
		if here:
			var cell := spot_cell(str(e[2]))
			var face := str(e[3]) if e.size() > 3 else "s"
			if not npcs.has(id) or npcs[id].leaving:
				if npcs.has(id):
					npcs[id].queue_free()
				_spawn_npc(id, cell, face, not instant)
			else:
				var n = npcs[id]
				if n.goal_cell != cell:
					if instant:
						n.place(cell, face)
					else:
						n.walk(find_path(cell_of(n.position), cell), cell, face)
		elif npcs.has(id):
			if instant:
				npcs[id].queue_free()
			else:
				npcs[id].leave()
			npcs.erase(id)


func _spawn_npc(id: String, cell: Vector2i, face: String, fade_in: bool) -> Node:
	var n = NPC_SCENE.instantiate()
	n.setup(id)
	entities.add_child(n)
	n.place(cell, face)
	if fade_in:
		n.modulate.a = 0.0
		create_tween().tween_property(n, "modulate:a", 1.0, 0.5)
	npcs[id] = n
	return n


func find_path(from: Vector2i, to: Vector2i) -> Array:
	if not astar.region.has_point(from) or not astar.region.has_point(to):
		return []
	var was_solid := astar.is_point_solid(from)
	if was_solid:
		astar.set_point_solid(from, false)
	var p: Array = astar.get_id_path(from, to)
	if was_solid:
		astar.set_point_solid(from, true)
	return p


## Puts an NPC on a spot for a cutscene (creating a temporary one if they aren't here).
func place_actor(id: String, spot: String, face: String) -> void:
	if not has_spot(spot) or not Data.npcs.has(id):
		return
	var n = get_npc(id)
	if n == null:
		n = NPC_SCENE.instantiate()
		n.setup(id)
		entities.add_child(n)
		_scene_actors[id] = n
	n.modulate.a = 1.0
	n.place(spot_cell(spot), face)


func end_cutscene() -> void:
	for n in _scene_actors.values():
		if is_instance_valid(n):
			n.queue_free()
	_scene_actors.clear()


# ------------------------------------------------------------------ animals

func _animal_def(id: String) -> Dictionary:
	for a in data.get("animals", []):
		if str(a.get("id", "")) == id:
			return a
	return {}


## Where to show things above an animal (in pixels).
func _animal_top(a: Dictionary) -> Vector2:
	return Vector2((float(a.x) + float(a.get("w", 1)) / 2.0) * T, float(a.y) * T - 6.0)


func _refresh_animals() -> void:
	for mk in _animal_marks:
		if is_instance_valid(mk):
			mk.queue_free()
	_animal_marks.clear()
	for a in data.get("animals", []):
		if not bool(a.get("farm", false)):
			continue
		var item := Animals.ready_item(str(a.id))
		if item == "":
			continue
		var s := Sprite2D.new()
		s.texture = Data.item_icon(item)
		if str(Animals.kind_of(a).get("collect", "")) == "ground" and a.has("egg"):
			# eggs sit on the ground by the coop
			s.position = Vector2(float(a.egg[0]) * T + T / 2.0, float(a.egg[1]) * T + T / 2.0 + 1.0)
			s.z_index = -4
		else:
			s.position = _animal_top(a)
			s.z_index = 12
			s.set_meta("bob", randf() * 6.0)
		add_child(s)
		_animal_marks.append(s)


## A little heart (or other icon) over an animal, used when it is petted.
func animal_emote(id: String, icon: String) -> void:
	var a := _animal_def(id)
	if a.is_empty():
		return
	var s := Sprite2D.new()
	s.texture = load("res://assets/sunnyside/ui/expression_love.png" if icon == "love" else "res://assets/sunnyside/ui/happiness_01.png")
	s.position = _animal_top(a) + Vector2(0, -10)
	s.z_index = 13
	add_child(s)
	var tw := s.create_tween()
	tw.tween_property(s, "position:y", s.position.y - 8.0, 1.2)
	tw.parallel().tween_property(s, "modulate:a", 0.0, 1.2).set_delay(0.4)
	tw.tween_callback(s.queue_free)


# ------------------------------------------------------------------ farm visuals

func _build_farm_visuals() -> void:
	_mail_marker = Sprite2D.new()
	_mail_marker.texture = Data.tex("res://assets/sunnyside/ui/expression_alerted.png")
	for e in data.get("interact", []):
		if str(e.type) == "mailbox":
			_mail_marker.position = Vector2(int(e.x) * T + 8, int(e.y) * T - 16)
	_mail_marker.z_index = 12
	add_child(_mail_marker)
	_update_all_tiles()


func _update_mail_marker() -> void:
	if _mail_marker:
		var unread := false
		for e in Story.inbox:
			if not e.read:
				unread = true
		_mail_marker.visible = unread


## Redraws all weeds/rocks on the field.
func _refresh_debris() -> void:
	for c in _debris.keys():
		_debris[c].queue_free()
	_debris.clear()
	for cell in Farm.debris.keys():
		var kind := str(Farm.debris[cell])
		var sp := Sprite2D.new()
		sp.centered = false
		sp.texture = load("res://assets/generated/props/debris_%s.png" % ("stone" if kind == "stone" else "weed"))
		sp.position = Vector2(cell.x * T, cell.y * T)
		sp.z_index = 1
		entities.add_child(sp)
		_debris[cell] = sp


func _update_all_tiles() -> void:
	for c in _soil.keys():
		_soil[c].queue_free()
	for c in _crops.keys():
		_crops[c].queue_free()
	_soil.clear()
	_crops.clear()
	for cell in Farm.tiles.keys():
		_update_tile(cell)


func _update_tile(cell: Vector2i) -> void:
	var t := Farm.get_tile(cell)
	if t.is_empty():
		if _soil.has(cell):
			_soil[cell].queue_free()
			_soil.erase(cell)
		if _crops.has(cell):
			_crops[cell].queue_free()
			_crops.erase(cell)
		return
	var tint := Clock.season_tint()
	# soil
	var soil: Sprite2D = _soil.get(cell, null)
	if soil == null:
		soil = Sprite2D.new()
		soil.centered = false
		soil.position = Vector2(cell.x * T, cell.y * T + 2)
		floor_layer.add_child(soil)
		_soil[cell] = soil
	var planted: bool = str(t.crop) != ""
	var key := ("planted_" if planted else "") + ("wet" if bool(t.watered) else "dry")
	soil.texture = Data.tex(SOIL[key])
	soil.modulate = tint
	# crop
	if not planted:
		if _crops.has(cell):
			_crops[cell].queue_free()
			_crops.erase(cell)
		return
	var crop: Sprite2D = _crops.get(cell, null)
	if crop == null:
		crop = Sprite2D.new()
		crop.centered = false
		crop.position = Vector2(cell.x * T + T / 2.0, cell.y * T + 10)
		entities.add_child(crop)
		_crops[cell] = crop
	var frame := Farm.stage_frame(cell)
	var tex := Data.tex("%s%02d.png" % [str(Data.crops[t.crop].sprite), frame])
	crop.texture = tex
	if tex:
		crop.offset = Vector2(-floorf(tex.get_width() / 2.0), -tex.get_height())
	crop.modulate = tint
