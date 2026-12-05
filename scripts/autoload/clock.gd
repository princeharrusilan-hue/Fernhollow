extends Node
## Clock (autoload)
## Time of day, day, season and year. The clock only runs while the player is free to move
## (no menu, dialogue or cutscene open). Times are kept as minutes after midnight;
## 2:00 AM the next morning is 26:00 (1560 minutes).

signal time_changed(minutes: int)   # every in-game minute
signal ten_minutes(minutes: int)    # every 10 in-game minutes (NPC schedules, HUD clock)
signal day_started                  # a new day has begun (after sleeping)
signal season_changed(season: int)
signal pass_out_time                # it's 2:00 AM and the player is still awake

var day := 1          # 1 .. days_per_season
var season := 0       # index into config "seasons"
var year := 1
var minutes := 360    # 6:00 AM
var running := false  # turned on by World once a game is loaded

var _acc := 0.0
var _passed_out_sent := false


func _process(delta: float) -> void:
	if not running or Game.is_locked():
		return
	_acc += delta
	var spm := float(Data.cfg("seconds_per_game_minute", 0.7))
	while _acc >= spm:
		_acc -= spm
		advance_minutes(1)


## Moves the clock forward. Used by the normal tick and by debug keys.
func advance_minutes(n: int) -> void:
	for i in n:
		minutes += 1
		time_changed.emit(minutes)
		if minutes % 10 == 0:
			ten_minutes.emit(minutes)
		if minutes >= pass_out_minutes() and not _passed_out_sent:
			_passed_out_sent = true
			pass_out_time.emit()
			return


func pass_out_minutes() -> int:
	return Data.hhmm_to_min(Data.cfg("pass_out", 2600))


func days_per_season() -> int:
	return int(Data.cfg("days_per_season", 14))


func season_count() -> int:
	return Data.cfg("seasons", [{}]).size()


func season_name(s := -1) -> String:
	if s < 0:
		s = season
	var list: Array = Data.cfg("seasons", [{"name": "Spring"}])
	return str(list[s % list.size()].get("name", "Season"))


func season_tint() -> Color:
	var list: Array = Data.cfg("seasons", [])
	if list.is_empty():
		return Color.WHITE
	return Color(str(list[season % list.size()].get("tint", "#ffffff")))


## Day number counted from the very first day (1, 2, 3...). Weekdays come from this.
func total_days() -> int:
	return (year - 1) * season_count() * days_per_season() + season * days_per_season() + day


## 0 = Monday ... 6 = Sunday
func weekday() -> int:
	return (total_days() - 1) % 7


func weekday_for(s: int, d: int) -> int:
	return ((year - 1) * season_count() * days_per_season() + s * days_per_season() + d - 1) % 7


func weekday_name(long := false, wd := -1) -> String:
	if wd < 0:
		wd = weekday()
	var key := "weekdays_long" if long else "weekdays"
	var names: Array = Data.cfg(key, ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"])
	return str(names[wd % names.size()])


## Current time as HHMM (can go past 2400 after midnight).
func hhmm() -> int:
	return int(minutes / 60) * 100 + minutes % 60


## "6:30 AM" style text. Shows the time rounded down to 10 minutes, like the HUD clock.
func time_text(round_to_10 := true) -> String:
	var m := minutes
	if round_to_10:
		m -= m % 10
	return format_minutes(m)


static func format_minutes(m: int) -> String:
	var h := int(m / 60) % 24
	var mm := m % 60
	var suffix := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, mm, suffix]


static func format_hhmm(t) -> String:
	return format_minutes(Data.hhmm_to_min(t))


func date_text() -> String:
	return "%s. %d" % [weekday_name(), day]


## The festival happening today, or an empty Dictionary.
func festival_today() -> Dictionary:
	for f in Data.calendar.get("festivals", []):
		if int(f.get("season", -1)) == season and int(f.get("day", -1)) == day:
			return f
	return {}


## True while today's festival is running (between its start and end time).
func festival_running() -> bool:
	var f := festival_today()
	if f.is_empty():
		return false
	return hhmm() >= int(f.get("start", 0)) and hhmm() < int(f.get("end", 2400))


## Moves to the next morning. Returns true if the season changed.
func next_day() -> bool:
	var changed := false
	day += 1
	if day > days_per_season():
		day = 1
		season += 1
		changed = true
		if season >= season_count():
			season = 0
			year += 1
	minutes = Data.hhmm_to_min(Data.cfg("day_start", 600))
	_acc = 0.0
	_passed_out_sent = false
	if changed:
		season_changed.emit(season)
	return changed


func reset() -> void:
	day = 1
	season = 0
	year = 1
	minutes = Data.hhmm_to_min(Data.cfg("day_start", 600))
	_acc = 0.0
	_passed_out_sent = false


func to_dict() -> Dictionary:
	return {"day": day, "season": season, "year": year}


func from_dict(d: Dictionary) -> void:
	day = int(d.get("day", 1))
	season = int(d.get("season", 0))
	year = int(d.get("year", 1))
	minutes = Data.hhmm_to_min(Data.cfg("day_start", 600))
	_acc = 0.0
	_passed_out_sent = false
