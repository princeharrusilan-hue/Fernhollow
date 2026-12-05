extends Node
## World (autoload)
## The "director" of the game: starts new games, loads maps and moves between them,
## handles doors and objects the player interacts with, NPC schedules, sleeping and
## passing out, heart events and story cutscenes.

const T := 16
const GRANDPA_PROLOGUE := "res://scenes/ui/grandpa_prologue.tscn"

var game: Node = null           # the running game scene (scripts/game.gd), null on the title screen
var current_map: Node = null    # the loaded map (scripts/world/map.gd)
var current_map_id := ""
var player: Node = null
var busy := false               # true during a map transition
var _ending_music := false
var _pending := {}              # what to load once the game scene is ready
var _shop_greeted := {}         # shop id -> true once greeted today


func _ready() -> void:
	Clock.pass_out_time.connect(_on_pass_out)
	Clock.ten_minutes.connect(_on_ten_minutes)
	Weather.changed.connect(func(_today: String): _update_map_audio())


# ================================================================== starting

func start_new_game(player_name: String, look: Dictionary = {}, farm_name: String = "", slot := 1) -> bool:
	Data.reload()
	Game.new_game(player_name, look, farm_name)
	Clock.reset()
	Inventory.reset()
	Farm.reset()
	Animals.reset()
	Weather.reset()
	Progress.reset()
	Relationships.reset()
	Story.reset()
	_shop_greeted.clear()
	var first_mail := str(Story.beat().get("on_enter_mail", ""))
	if first_mail != "":
		Story.send_mail(first_mail, true)
	Story.deliver_daily_mail()
	if not SaveManager.save_game(slot):
		return false
	_pending = {"map": "house", "spawn": "bed", "intro": true}
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	return true


func continue_game(slot := 1, checkpoint := false) -> bool:
	Data.reload()
	if not SaveManager.load_game(slot, checkpoint):
		return false
	_shop_greeted.clear()
	_pending = SaveManager.arrival.duplicate()
	_pending["intro"] = false
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	return true


## Called by the game scene once it is in the tree.
func on_game_ready(g: Node) -> void:
	game = g
	Game.clear_locks()
	var p := _pending if not _pending.is_empty() else {"map": "house", "spawn": "bed", "intro": false}
	_pending = {}
	var is_intro := bool(p.get("intro", false))
	if is_intro:
		Game.lock("prologue")
		Clock.running = false
		Audio.set_scene_audio("", "house")
		var prologue: Control = load(GRANDPA_PROLOGUE).instantiate()
		game.top_root.add_child(prologue)
		await prologue.finished
		prologue.queue_free()
	await _swap_map(str(p.map), str(p.spawn))
	Clock.running = true
	await game.fade_in(0.8)
	if is_intro:
		Game.unlock("prologue")
		await Dialogue.run_steps(Data.story.get("scenes", {}).get("intro", []))
		Game.notify("Check the mailbox outside. Press I for your inventory, J for your journal.")
	elif current_map and current_map.fair and Clock.festival_running():
		await check_map_events()
	elif Story.unread_count() > 0:
		Game.notify("You've got mail!")


func quit_to_title() -> void:
	Clock.running = false
	Game.clear_locks()
	game = null
	current_map = null
	player = null
	current_map_id = ""
	_ending_music = false
	get_tree().change_scene_to_file("res://scenes/title.tscn")


# ================================================================== maps

## Fades out, swaps to another map, places the player at a spawn point and fades back in.
func change_map(map_id: String, spawn: String) -> void:
	if busy or game == null:
		return
	busy = true
	Game.lock("transition")
	if is_outdoor() and bool(Data.map(map_id).get("outdoor", false)):
		Audio.play_sfx("path")
	elif map_id in ["general_store", "flower_shop"]:
		Audio.play_sfx("shop_bell")
	else:
		Audio.play_sfx("door")
	await game.fade_out(0.25)
	await _swap_map(map_id, spawn)
	await game.fade_in(0.25)
	Game.unlock("transition")
	busy = false
	await check_map_events()


## Replaces the current map without any fading.
func _swap_map(map_id: String, spawn: String) -> void:
	if current_map != null:
		current_map.queue_free()
		current_map = null
		player = null
	var path := "res://scenes/maps/%s.tscn" % map_id
	if not ResourceLoader.exists(path):
		push_error("No scene for map " + map_id)
		return
	var m: Node = load(path).instantiate()
	current_map_id = map_id
	current_map = m
	game.map_holder.add_child(m)
	player = m.player
	m.place_player(spawn)
	game.on_map_loaded(m)
	_update_map_audio()
	await get_tree().process_frame


func _update_map_audio() -> void:
	if current_map == null:
		return
	var music := str(current_map.data.get("music", ""))
	var ambience := current_map_id
	if current_map_id in ["farm", "town"]:
		if Weather.is_rain():
			ambience += "_rain"
		elif Clock.minutes >= 19 * 60 or Clock.minutes < 6 * 60:
			ambience += "_night"
		if Clock.festival_running() and str(Clock.festival_today().get("map", "")) == current_map_id:
			music = "fair"
	Audio.set_scene_audio("ending" if _ending_music else music, ambience)


func is_outdoor() -> bool:
	return current_map != null and bool(current_map.data.get("outdoor", true))


# ================================================================== schedules

## The schedule entry an NPC is following right now: [time, map, spot, facing].
func schedule_entry(npc: String) -> Array:
	var sched: Dictionary = Data.npc(npc).get("schedule", {})
	var key := "default"
	var wd := Clock.weekday()
	if not Clock.festival_today().is_empty() and sched.has("festival"):
		key = "festival"
	elif int(Data.npc(npc).get("closed_weekday", -1)) == wd and sched.has("closed_day"):
		key = "closed_day"
	elif sched.has("weekday_%d" % wd):
		key = "weekday_%d" % wd
	var list: Array = sched.get(key, sched.get("default", []))
	var now := Clock.hhmm()
	var current: Array = []
	for e in list:
		if int(e[0]) <= now:
			current = e
	return current


func _on_ten_minutes(_m: int) -> void:
	_update_map_audio()
	if current_map != null and not Game.has_lock("cutscene"):
		current_map.refresh_npcs(false)
		if not busy and _fair_letter_due():
			check_map_events()


# ================================================================== player actions

## True once a short moment has passed since the last dialogue closed.
func can_interact() -> bool:
	return Time.get_ticks_msec() - Dialogue.closed_at_msec > 180 and not busy


func talk(npc: String) -> void:
	var n = current_map.get_npc(npc) if current_map else null
	if n and player:
		n.face_toward(player.global_position)
	if npc == "hattie" and _fair_letter_due():
		await check_map_events()
		return
	# Shopkeepers behind their counter open the shop
	var shop_id := str(Data.npc(npc).get("shop", ""))
	if shop_id != "" and current_map.npc_at_spot(npc, str(Shops.shop(shop_id).get("keeper_spot", ""))):
		await try_open_shop(shop_id)
		return
	await Dialogue.talk_to(npc)


func gift(npc: String) -> void:
	var n = current_map.get_npc(npc) if current_map else null
	if n and player:
		n.face_toward(player.global_position)
	await Dialogue.give_gift(npc)


func use_door(door: Dictionary) -> void:
	if busy:
		return
	if door.has("locked"):
		await Dialogue.narrate(str(door.locked))
		return
	if door.has("shop") and not Shops.is_open(str(door.shop)):
		await Dialogue.narrate("%s\n%s" % [str(door.get("label", "")), Shops.status(str(door.shop)).reason])
		return
	if str(door.get("to", "")) == "":
		return
	await change_map(str(door.to), str(door.get("spawn", "default")))


## Something on the map the player pressed E on (see "interact" in the map JSON).
func interact(e: Dictionary) -> void:
	match str(e.get("type", "")):
		"fair_booth":
			if current_map and current_map.fair:
				await current_map.fair.visit(str(e.activity))
		"mailbox":
			if Story.inbox.is_empty():
				await Dialogue.narrate("The mailbox is empty.")
			else:
				game.open_menu("mail")
		"bin":
			await _use_bin()
		"bed":
			var pick: int = await Dialogue.choose("", "Go to bed for the night? (The game saves when you sleep.)", ["Sleep", "Not yet"])
			if pick == 0:
				await end_day(false)
		"letter_spot":
			await _letter_spot(e)
		"sign":
			await Dialogue.narrate(str(e.get("text", "")))
		"calendar":
			game.open_menu("calendar")
		"shop":
			await try_open_shop(str(e.get("shop", "")))
		"animal":
			_use_animal(str(e.get("animal", "")))
		"egg":
			_pick_egg(str(e.get("animal", "")))


## Pressing E on an animal: take its product (milk, wool, truffle) and pet it once a day.
func _use_animal(id: String) -> void:
	var a := Animals.find(id)
	if a.is_empty():
		return
	var name := str(a.get("name", ""))
	var took := ""
	if bool(a.get("farm", false)) and str(Animals.kind_of(a).get("collect", "")) == "animal":
		took = Animals.collect(id)
		if took != "":
			Audio.play_sfx("harvest")
			Game.pickup(took, 1)
	var line := Animals.pet(id)
	if line != "":
		Audio.play_sfx("gift")
		current_map.animal_emote(id, "love")
		Game.notify(line)
	elif took == "":
		current_map.animal_emote(id, "happy")
		if bool(a.get("farm", false)):
			Game.notify("%s is content. (%d/%d hearts, already petted today)" % [name, Animals.hearts(id), int(Animals.cfg("max_hearts", 5))])


## Pressing E on an egg by the coop.
func _pick_egg(id: String) -> void:
	var a := Animals.find(id)
	if a.is_empty() or str(Animals.kind_of(a).get("collect", "")) != "ground":
		return
	var took := Animals.collect(id)
	if took != "":
		Audio.play_sfx("harvest")
		Game.pickup(took, 1)


func _use_bin() -> void:
	var slot = Inventory.held()
	var id := "" if slot == null else str(slot.id)
	var sellable := id != "" and int(Data.item(id).get("sell", 0)) > 0 and not (Data.item_type(id) in ["tool", "bouquet"])
	if not sellable:
		await Dialogue.narrate("The shipping bin. Hold an item and press E to put it in. Everything inside is sold overnight.\n(Items inside: %d)" % Farm.bin_count())
		return
	var qty := int(slot.qty)
	Farm.ship(id, qty)
	Inventory.slots[Inventory.selected] = null
	Inventory.changed.emit()
	Audio.play_sfx("coin")
	Game.notify("Shipped %d %s. It will sell overnight." % [qty, Data.item_name(id)])


func _letter_spot(e: Dictionary) -> void:
	var id := str(e.get("letter", ""))
	if id != "" and Story.letter_available(id) and not Story.letters_read.has(id):
		await Dialogue.narrate(str(Story.letter(id).get("found_text", "You found a letter.")))
		await read_letter(id)
		await _after_letter(id)
	elif id != "" and Story.letters_read.has(id):
		await Dialogue.narrate("This is where you found one of Grandpa's letters. You can re-read them from the Journal.")
	else:
		await Dialogue.narrate(str(e.get("idle_text", "Nothing here.")))


## Shows one of Grandpa's letters and marks it read.
func read_letter(id: String) -> void:
	Audio.play_sfx("letter")
	var m = game.open_menu("letter")
	if m == null:
		return
	m.show_letter(id)
	await m.closed
	Story.mark_letter_read(id)


func _after_letter(_id: String) -> void:
	# Reading the last letter moves the story to its final beat: play the ending.
	if Story.is_final_stage() and not Story.ending_seen:
		await play_ending()


func try_open_shop(shop_id: String) -> void:
	var s := Shops.shop(shop_id)
	if s.is_empty():
		return
	var keeper := str(s.get("keeper", ""))
	if not Shops.is_open(shop_id):
		await Dialogue.narrate("The shop is closed. " + str(Shops.status(shop_id).reason))
		return
	if not current_map.npc_at_spot(keeper, str(s.get("keeper_spot", ""))):
		await Dialogue.narrate("Nobody is at the counter right now.")
		return
	var k = current_map.get_npc(keeper)
	if k and player:
		k.face_toward(player.global_position)
	if not _shop_greeted.has(shop_id):
		_shop_greeted[shop_id] = true
		Relationships.met[keeper] = true
		await Dialogue.say(keeper, str(s.get("greeting", "Welcome!")))
	var m = game.open_menu("shop")
	if m:
		m.open_shop(shop_id)


# ================================================================== emotes & actors (used by scripted steps)

func emote(actor: String, icon: String) -> void:
	if current_map == null:
		return
	if actor == "player":
		if player: player.emote(icon)
		return
	var n = current_map.get_npc(actor)
	if n:
		n.emote(icon)


func face_actor(actor: String, dir: String) -> void:
	if current_map == null:
		return
	if actor == "player":
		if player: player.face(dir)
		return
	var n = current_map.get_npc(actor)
	if n:
		n.face(dir)


# ================================================================== day cycle

func _on_pass_out() -> void:
	if game == null or busy:
		return
	Game.lock("passout")
	await Dialogue.narrate("It's 2:00 AM. You're so exhausted you collapse where you stand...")
	Game.unlock("passout")
	await end_day(true)


## Ends the day: sells the bin, grows crops, delivers mail, saves, and wakes the player.
func end_day(passed_out: bool) -> void:
	if game == null:
		return
	busy = true
	Game.lock("sleep")
	Audio.play_sfx("sleep")
	await game.fade_out(1.0)
	var went_to_bed_late := Clock.minutes >= 24 * 60
	var sold := Farm.sell_bin()
	var season_changed := Clock.next_day()
	Weather.advance_day()
	var notes: Array = Farm.new_day(season_changed)
	if Weather.is_rain():
		Farm.water_all()
		notes.append("Rain is watering your crops today." if Weather.today == "rainy" else "A storm rolls in, soaking the fields.")
	Animals.new_day()
	Relationships.new_day()
	Progress.refresh()
	_shop_greeted.clear()
	Game.stats["days_played"] = int(Game.stats.get("days_played", 1)) + 1
	if passed_out:
		var loss := mini(int(Game.money * float(Data.cfg("pass_out_money_loss", 0.1))), int(Data.cfg("pass_out_money_loss_max", 500)))
		Game.add_money(-loss)
		Game.set_energy(int(Data.cfg("pass_out_energy", 50)))
		notes.push_front("You passed out. A neighbour carried you home and the doctor's visit cost %dg. You wake up tired." % loss)
	elif went_to_bed_late:
		Game.set_energy(int(Data.cfg("sleep_energy_late", 80)))
		notes.append("You went to bed late, so you're not fully rested.")
	else:
		Game.set_energy(Game.max_energy)
	if season_changed:
		notes.push_front("%s has arrived!" % Clock.season_name())
	Story.check_advance()
	Story.deliver_daily_mail()
	if not SaveManager.save_game():
		notes.push_front("Could not save this night. Check that your save folder is writable.")
	await _swap_map("house", "bed")
	var summary = game.open_menu("summary")
	if summary:
		summary.setup(sold, notes)
		await summary.closed
	await game.fade_in(0.6)
	Game.unlock("sleep")
	busy = false
	if Story.unread_count() > 0:
		Game.notify("You've got mail!")


# ================================================================== events & cutscenes

func _fair_letter_due() -> bool:
	return (current_map != null and current_map.fair != null and Clock.festival_running()
			and not Game.has_flag("festival_scene_done")
			and Story.beat().get("advance", {}).get("type") == "festival")


## Checks for heart events and story scenes when the player arrives somewhere.
func check_map_events() -> void:
	if game == null or current_map == null or Game.is_locked():
		return
	# The Lantern Fair story scene
	if _fair_letter_due():
		Game.lock("fair_ceremony")
		var scene: Dictionary = Data.story.get("scenes", {}).get("festival", {})
		await run_scene(scene, "")
		Game.set_flag("festival_scene_done")
		Story.check_advance()
		Game.unlock("fair_ceremony")
		return
	# Romance heart events
	if not Clock.festival_today().is_empty():
		return
	for npc in Data.romance.keys():
		for ev in Data.romance[npc].get("events", []):
			var id := str(ev.get("id", ""))
			if Relationships.events_seen.has(id):
				continue
			if str(ev.get("map", "")) != current_map_id:
				continue
			if Relationships.hearts(npc) < int(ev.get("hearts", 0)):
				continue
			var t: Array = ev.get("time", [600, 2600])
			if Clock.hhmm() < int(t[0]) or Clock.hhmm() >= int(t[1]):
				continue
			if Clock.weekday() in ev.get("skip_weekdays", []):
				continue
			Relationships.events_seen[id] = true
			var scene := {"player_spot": ev.get("player_spot", ""), "player_face": ev.get("player_face", "s"),
				"actors": {npc: [ev.get("npc_spot", ""), ev.get("npc_face", "s")]}, "steps": ev.get("steps", [])}
			await run_scene(scene, npc)
			return


## Plays a cutscene: positions the player and actors, runs the steps, then restores the map.
func run_scene(scene: Dictionary, npc: String) -> Dictionary:
	Game.lock("cutscene")
	await game.fade_out(0.4)
	if scene.has("map") and str(scene.map) != current_map_id:
		await _swap_map(str(scene.map), "default")
	if scene.has("time"):
		Clock.minutes = maxi(Clock.minutes, Data.hhmm_to_min(scene.time))
		_update_map_audio()
	var actors: Dictionary = scene.get("actors", {})
	for id in actors.keys():
		var a: Array = actors[id]
		current_map.place_actor(id, str(a[0]), str(a[1]))
	if str(scene.get("player_spot", "")) != "":
		current_map.place_player_at_spot(str(scene.player_spot), str(scene.get("player_face", "s")))
	game.update_lighting()
	await game.fade_in(0.4)
	var ctx: Dictionary = await Dialogue.run_steps(scene.get("steps", []), {"npc": npc})
	await game.fade_out(0.4)
	current_map.end_cutscene()
	Game.unlock("cutscene")
	current_map.refresh_npcs(true)
	if bool(ctx.get("the_end", false)):
		var card = game.open_menu("ending")
		if card:
			await card.closed
	await game.fade_in(0.4)
	return ctx


func play_ending() -> void:
	Story.ending_seen = true
	_ending_music = true
	_update_map_audio()
	await run_scene(Data.story.get("scenes", {}).get("ending", {}), "")
	_ending_music = false
	_update_map_audio()
	Game.notify(Dialogue.format("The story is complete. {farm} is yours. Keep farming!"))
