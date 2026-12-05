extends Node
## Story (autoload)
## Tracks the main story (data/story.json), Grandpa's hidden letters, the mailbox
## (data/mail.json) and villager requests (data/requests.json) shown in the journal.

signal stage_changed(stage: int)
signal mail_changed
signal requests_changed

var stage := 0
var letters_read := {}     # letter id -> true
var mail_sent := {}        # mail id -> true (never sent twice)
var inbox: Array = []      # [{"id": mail id, "read": bool}] newest first
var requests_done := {}    # request id -> true
var ending_seen := false


func reset() -> void:
	stage = 0
	letters_read.clear()
	mail_sent.clear()
	inbox.clear()
	requests_done.clear()
	ending_seen = false


func beats() -> Array:
	return Data.story.get("beats", [])


func beat() -> Dictionary:
	var b := beats()
	if b.is_empty():
		return {}
	return b[clampi(stage, 0, b.size() - 1)]


func is_final_stage() -> bool:
	return stage >= beats().size() - 1


# ------------------------------------------------------------------ journal

## The current chapter's goals, with [x] in front of finished ones.
func goals() -> Array:
	var out: Array = []
	var b := beat()
	var letter := str(b.get("letter", ""))
	var list: Array = b.get("goals", [])
	for i in list.size():
		var g := str(list[i]).replace("{shipped}", _commas(int(Game.stats.get("shipped_total", 0))))
		var done := false
		if i == 0 and letter != "" and letters_read.has(letter):
			done = true
		out.append(("[x] " if done else "[ ] ") + g)
	return out


static func _commas(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


# ------------------------------------------------------------------ progress

func set_stage(n: int) -> void:
	n = clampi(n, 0, beats().size() - 1)
	if n == stage:
		return
	stage = n
	var m := str(beat().get("on_enter_mail", ""))
	if m != "":
		send_mail(m, true)
	stage_changed.emit(stage)
	requests_changed.emit()
	# The next goal might already be met (for example, money shipped earlier).
	check_advance()


## Moves the story on if the current beat's goal has been reached.
func check_advance() -> void:
	var adv: Dictionary = beat().get("advance", {})
	var met := false
	match str(adv.get("type", "none")):
		"harvest_count":
			met = int(Game.stats.get("harvested", 0)) >= int(adv.get("value", 1))
		"shipped_total":
			met = int(Game.stats.get("shipped_total", 0)) >= int(adv.get("value", 0))
		"letter":
			met = letters_read.has(str(adv.get("value", "")))
		"festival":
			met = Game.has_flag("festival_scene_done")
	if met and not is_final_stage():
		set_stage(stage + 1)


func on_harvest() -> void:
	check_advance()


# ------------------------------------------------------------------ Grandpa's letters

func letter(id: String) -> Dictionary:
	return Data.story.get("letters", {}).get(id, {})


## A hidden letter can be found once the story has reached the beat that unlocks it.
func letter_available(id: String) -> bool:
	var b := beats()
	for i in b.size():
		if str(b[i].get("letter", "")) == id:
			return stage >= i
	return false


func mark_letter_read(id: String) -> void:
	if letters_read.has(id):
		return
	letters_read[id] = true
	check_advance()


# ------------------------------------------------------------------ mail

## Puts a letter in the mailbox. `force` sends 'send_only' letters too (used by the story).
func send_mail(id: String, force := false) -> void:
	if mail_sent.has(id) or not Data.mail.has(id):
		return
	if bool(Data.mail[id].get("send_only", false)) and not force:
		return
	mail_sent[id] = true
	inbox.push_front({"id": id, "read": false})
	mail_changed.emit()


## Checks every letter's conditions each morning and delivers the ones now due.
func deliver_daily_mail() -> void:
	for id in Data.mail.keys():
		var m: Dictionary = Data.mail[id]
		if mail_sent.has(id) or bool(m.get("send_only", false)):
			continue
		if Game.check(m):
			send_mail(id)


func unread_count() -> int:
	var n := 0
	for e in inbox:
		if not e.read:
			n += 1
	return n


## Marks a letter read and hands over anything attached (only the first time).
func open_mail(index: int) -> Dictionary:
	if index < 0 or index >= inbox.size():
		return {}
	var e: Dictionary = inbox[index]
	var m: Dictionary = Data.mail.get(e.id, {})
	if not e.read:
		e.read = true
		for pair in m.get("items", []):
			var left := Inventory.add(str(pair[0]), int(pair[1]))
			if left > 0:
				Game.notify("Your inventory is full. Some items were lost.")
		if int(m.get("money", 0)) > 0:
			Game.add_money(int(m.money))
		mail_changed.emit()
	return m


# ------------------------------------------------------------------ requests

## Requests visible in the journal right now.
func active_requests() -> Array:
	var out: Array = []
	for id in Data.requests.keys():
		if requests_done.has(id):
			continue
		var r: Dictionary = Data.requests[id]
		if Game.check(r):
			var copy := r.duplicate()
			copy["id"] = id
			out.append(copy)
	return out


## The open request from this villager, or {}.
func request_from(npc: String) -> Dictionary:
	for r in active_requests():
		if str(r.get("from", "")) == npc:
			return r
	return {}


## Tries to finish a request with the items in the inventory. Returns true if done.
func try_complete_request(npc: String) -> Dictionary:
	var r := request_from(npc)
	if r.is_empty():
		return {}
	var need: Array = r.get("need", ["", 0])
	if not Inventory.has(str(need[0]), int(need[1])):
		return {}
	Inventory.remove(str(need[0]), int(need[1]))
	Game.add_money(int(r.get("reward_money", 0)))
	Relationships.add_points(npc, int(r.get("reward_points", 0)))
	requests_done[str(r.id)] = true
	requests_changed.emit()
	return r


# ------------------------------------------------------------------ saving

func to_dict() -> Dictionary:
	return {"stage": stage, "letters_read": letters_read, "mail_sent": mail_sent, "inbox": inbox,
		"requests_done": requests_done, "ending_seen": ending_seen}


func from_dict(d: Dictionary) -> void:
	reset()
	stage = int(d.get("stage", 0))
	letters_read = d.get("letters_read", {})
	mail_sent = d.get("mail_sent", {})
	for e in d.get("inbox", []):
		if Data.mail.has(str(e.get("id", ""))):
			inbox.append({"id": str(e.id), "read": bool(e.get("read", false))})
	requests_done = d.get("requests_done", {})
	ending_seen = bool(d.get("ending_seen", false))
	stage_changed.emit(stage)
	mail_changed.emit()
