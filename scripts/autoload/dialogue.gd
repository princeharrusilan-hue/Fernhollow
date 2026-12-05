extends Node
## Dialogue (autoload)
## Shows conversations in the dialogue box (portrait + typewriter text), picks what villagers
## say from data/dialogue.json, handles gifts and the bouquet, and runs scripted "steps"
## used by heart events and story scenes.
##
## Usage from any script:
##     await Dialogue.say("wren", "#happy Hello!")
##     var pick: int = await Dialogue.choose("wren", "Coffee?", ["Yes", "No"])

const EMOTIONS := {"neutral": 0, "happy": 1, "sad": 2, "unique": 3, "love": 4, "angry": 5}

var _token := RegEx.create_from_string("\\{([a-zA-Z0-9_]+)\\}")

var box: Node = null         # the DialogueBox UI, registered by the game scene
var closed_at_msec := 0      # when the box last closed (stops the closing key-press re-opening it)
var _depth := 0              # nesting of say/choose/run_steps calls; the box hides when it returns to 0


func is_open() -> bool:
	return _depth > 0


## Replaces {player}, {farm} and any extra {keys}.
func format(text: String, extra := {}) -> String:
	if not text.contains("{"):
		return text
	var values := {"player": Game.player_name, "farm": Game.farm_name}
	values.merge(extra)
	# Expand the template once so punctuation or braces in a chosen name stay literal.
	var out := ""
	var start := 0
	for token in _token.search_all(text):
		out += text.substr(start, token.get_start() - start)
		out += str(values.get(token.get_string(1), token.get_string()))
		start = token.get_end()
	return out + text.substr(start)


func _begin() -> void:
	_depth += 1
	Game.lock("dialogue")


func _end() -> void:
	_depth = max(0, _depth - 1)
	if _depth == 0:
		if box:
			box.hide_box()
		Game.unlock("dialogue")
		closed_at_msec = Time.get_ticks_msec()


## Splits "#happy Hello" into ["happy", "Hello"].
static func split_emotion(line: String) -> Array:
	line = line.strip_edges()
	if line.begins_with("#"):
		var sp := line.find(" ")
		if sp > 0:
			return [line.substr(1, sp - 1), line.substr(sp + 1)]
	return ["neutral", line]


## Shows one or more boxes of text from a speaker ("" = narration). "|" starts a new box.
func say(speaker: String, text: String, extra := {}) -> void:
	if box == null:
		push_warning("Dialogue box missing: " + text)
		return
	_begin()
	for part in text.split("|"):
		var em := split_emotion(part)
		if str(em[1]) == "":
			continue
		Audio.play_sfx("talk")
		await box.show_line(speaker, format(str(em[1]), extra), str(em[0]))
	_end()


func narrate(text: String, extra := {}) -> void:
	await say("", text, extra)


## Shows a question with answer buttons. Returns the index of the chosen answer.
func choose(speaker: String, prompt: String, options: Array) -> int:
	if box == null:
		return 0
	_begin()
	var em := split_emotion(prompt)
	var labels: Array = []
	for o in options:
		labels.append(format(str(o)))
	var idx: int = await box.show_choice(speaker, format(str(em[1])), str(em[0]), labels)
	_end()
	return idx


# ------------------------------------------------------------------ villagers

## What a villager says today: the matching entry with the most conditions wins,
## and one of its lines is picked (the same one all day).
func pick_line(npc: String) -> String:
	var fair_line := str(Data.dialogue.get(npc, {}).get("lantern_fair", ""))
	if not fair_line.is_empty() and World.current_map and World.current_map.fair and Clock.festival_running():
		return fair_line
	var lines: Array = Data.dialogue.get(npc, {}).get("lines", [])
	var best: Array = []
	var best_score := -1
	# Partners only use their "partner": true lines (if they have any).
	var partner_mode := Relationships.is_partner(npc) and _has_partner_lines(npc)
	for entry in lines:
		var cond: Dictionary = entry.duplicate()
		cond.erase("text")
		if partner_mode and not bool(cond.get("partner", false)):
			continue
		if not Game.check(cond, npc):
			continue
		var score := cond.size()
		if score > best_score:
			best_score = score
			best = []
		if score == best_score:
			best.append_array(entry.get("text", []))
	if best.is_empty():
		return "..."
	var pickn := absi(hash(npc + str(Clock.total_days()))) % best.size()
	return str(best[pickn])


func _has_partner_lines(npc: String) -> bool:
	for entry in Data.dialogue.get(npc, {}).get("lines", []):
		if bool(entry.get("partner", false)):
			return true
	return false


## Talking to a villager with E.
func talk_to(npc: String) -> void:
	var d: Dictionary = Data.dialogue.get(npc, {})
	# 1. A request they asked for, and the player has the items
	var done := Story.try_complete_request(npc)
	if not done.is_empty():
		Relationships.record_talk(npc)
		await say(npc, str(done.get("thanks", "#happy Thank you!")))
		Audio.play_sfx("coin")
		Game.notify("Request complete! +%dg" % int(done.get("reward_money", 0)))
		return
	# 2. First meeting
	if not Relationships.met.has(npc) and d.has("intro"):
		Relationships.record_talk(npc)
		await say(npc, str(d.intro[0]))
		return
	# 3. Normal chat (friendship points once a day)
	Relationships.record_talk(npc)
	await say(npc, pick_line(npc))
	# 4. Remind the player about an open request
	var r := Story.request_from(npc)
	if not r.is_empty():
		var need: Array = r.get("need", ["", 1])
		await say(npc, "#unique By the way, I'd love %d %s, if you have them. No rush." % [int(need[1]), Data.item_name(str(need[0]))])


## Giving the held item with G.
func give_gift(npc: String) -> void:
	var slot = Inventory.held()
	if slot == null:
		Game.notify("Hold the item you want to give first.")
		return
	var item_id := str(slot.id)
	var type := Data.item_type(item_id)
	if type == "tool":
		Game.notify("You can't give away your tools.")
		return
	if type == "bouquet":
		await _give_bouquet(npc, item_id)
		return
	var generic: Dictionary = Data.dialogue.get("_generic", {})
	if not Relationships.can_gift(npc):
		await say(npc, str(generic.get("already_gifted", ["You've already given me something today."])[0]))
		return
	var res := Relationships.give_gift(npc, item_id)
	Inventory.remove_from_slot(Inventory.selected, 1)
	Audio.play_sfx("gift")
	var name := Data.item_name(item_id)
	if res.birthday:
		var b := str(Data.dialogue.get(npc, {}).get("birthday", ""))
		if b != "":
			await say(npc, b)
	var reaction := _gift_reaction(npc, str(res.taste))
	await say(npc, reaction, {"item": name})
	World.emote(npc, "love" if res.taste == "loved" else ("happy" if res.taste == "liked" else ("stress" if res.taste == "disliked" else "chat")))
	if int(res.points) < 0:
		Game.notify("%s didn't like that." % Data.npc_name(npc))
	elif res.taste == "loved":
		Game.notify("%s loved it!" % Data.npc_name(npc))


func _gift_reaction(npc: String, taste: String) -> String:
	var lists: Dictionary = Data.romance.get(npc, {}).get("reactions", Data.dialogue.get(npc, {}).get("gift", {}))
	var options: Array = lists.get(taste, ["Thank you."])
	if options.is_empty():
		return "Thank you."
	return str(options[randi() % options.size()])


func _give_bouquet(npc: String, item_id: String) -> void:
	if not Relationships.is_romance(npc):
		await say(npc, "What a lovely bouquet! But I think it's meant for someone else.")
		return
	var b: Dictionary = Data.romance[npc].get("bouquet", {})
	if Relationships.is_partner(npc):
		await run_steps(b.get("already", []), {"npc": npc})
		return
	if Relationships.hearts(npc) >= int(b.get("min_hearts", 8)):
		Inventory.remove(item_id, 1)
		await run_steps(b.get("accept", []), {"npc": npc})
		Game.set_flag(str(b.get("flag", "partner_" + npc)))
		Relationships.add_points(npc, 0)   # refresh the heart display (cap rises to 10)
		Story.deliver_daily_mail()
	else:
		await run_steps(b.get("reject", []), {"npc": npc})


# ------------------------------------------------------------------ scripted steps

## Runs a list of steps from the data files (see data/romance.json for the step types).
## Returns the context Dictionary ("the_end" is set to true by an ending step).
func run_steps(steps: Array, ctx := {}) -> Dictionary:
	_begin()
	for step in steps:
		if not (step is Dictionary):
			continue
		if bool(step.get("if_not_partner", false)) and Relationships.is_partner(str(step.get("say", ""))):
			continue
		if step.has("say"):
			await say(str(step.say), str(step.get("text", "")))
		elif step.has("narrate"):
			await narrate(str(step.narrate))
		elif step.has("choice"):
			var opts: Array = step.get("options", [])
			var labels: Array = []
			for o in opts:
				labels.append(str(o.get("text", "...")))
			var speaker := str(step.get("speaker", ctx.get("npc", "")))
			var idx: int = await choose(speaker, str(step.choice), labels)
			if idx >= 0 and idx < opts.size():
				var o: Dictionary = opts[idx]
				_apply_points(str(ctx.get("npc", speaker)), int(o.get("points", 0)))
				if o.has("then"):
					await run_steps(o.then, ctx)
		elif step.has("points"):
			_apply_points(str(ctx.get("npc", "")), int(step.points))
		elif step.has("emote"):
			World.emote(str(step.emote), str(step.get("icon", "chat")))
		elif step.has("face"):
			World.face_actor(str(step.face), str(step.get("dir", "s")))
		elif step.has("wait"):
			await get_tree().create_timer(float(step.wait)).timeout
		elif step.has("flag"):
			Game.set_flag(str(step.flag))
		elif step.has("fair_release"):
			if World.current_map and World.current_map.fair:
				box.hide_box()
				await World.current_map.fair.ceremony(World.player.position + Vector2(0, -13))
		elif step.has("letter"):
			await World.read_letter(str(step.letter))
		elif step.has("partner_scene"):
			var who := str(step.partner_scene)
			if Relationships.is_partner(who):
				await run_steps(Data.romance.get(who, {}).get("ending_scene", []), {"npc": who})
		elif step.has("the_end"):
			ctx["the_end"] = true
	_end()
	return ctx


func _apply_points(npc: String, pts: int) -> void:
	if npc == "" or pts == 0:
		return
	Relationships.add_points(npc, pts)
	if pts > 0:
		Game.notify("%s's heart warms to you." % Data.npc_name(npc))
	else:
		Game.notify("%s seems hurt." % Data.npc_name(npc))
