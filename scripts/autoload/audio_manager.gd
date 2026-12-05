extends Node
## Persistent music, location ambience and short interaction sounds.

# Each bed has two voices so a map change can fade between loops. A second
# change during the fade reuses the quieter voice and cancels the old tween.
class LoopLayer extends Node:
	var voices: Array[AudioStreamPlayer] = []
	var active: AudioStreamPlayer
	var cue := ""
	var fade: Tween

	func _ready() -> void:
		for i in 2:
			var voice := AudioStreamPlayer.new()
			add_child(voice)
			voices.append(voice)

	func silence() -> void:
		if fade:
			fade.kill()
		for voice in voices:
			voice.stop()
			voice.stream = null
		active = null
		cue = ""

	func switch_to(next: String, stream: AudioStream, level_db: float) -> void:
		if stream == null:
			silence()
			return
		if fade:
			fade.kill()
		var previous := active
		if voices[0].playing and voices[1].playing:
			previous = voices[0] if voices[0].volume_db > voices[1].volume_db else voices[1]
		active = voices[1] if previous == voices[0] else voices[0]
		active.stop()
		active.stream = stream
		active.volume_db = -80.0
		active.play()
		cue = next
		fade = create_tween().set_parallel(true)
		fade.tween_method(_set_gain.bind(active), 0.0, db_to_linear(level_db), 0.55)
		if previous:
			fade.tween_method(_set_gain.bind(previous), db_to_linear(previous.volume_db), 0.0, 0.55)
			fade.chain().tween_callback(_release.bind(previous))

	func _set_gain(gain: float, voice: AudioStreamPlayer) -> void:
		voice.volume_db = linear_to_db(maxf(gain, 0.0001))

	func _release(voice: AudioStreamPlayer) -> void:
		voice.stop()
		voice.stream = null


var _music := LoopLayer.new()
var _ambience := LoopLayer.new()
var _sfx_players: Array[AudioStreamPlayer] = []
var _effects: Dictionary = {}
var _wanted_music := ""
var _wanted_ambience := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music)
	add_child(_ambience)
	for i in 6:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_sfx_players.append(voice)
	Settings.changed.connect(_apply_settings)


func _stream(kind: String, cue: String) -> AudioStream:
	var path := str(Data.audio.get(kind, {}).get(cue, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStream


func current_track() -> String:
	return _wanted_music


func set_scene_audio(music: String, ambience: String) -> void:
	_wanted_music = music
	_wanted_ambience = ambience
	_apply_settings()


func play_music(cue: String) -> void:
	_wanted_music = cue
	_update_layer(_music, "music", cue if Settings.music_on else "")


func stop_music() -> void:
	_music.silence()


func _update_layer(layer: LoopLayer, kind: String, cue: String) -> void:
	if layer.cue == cue:
		return
	layer.switch_to(cue, _stream(kind, cue), float(Data.audio.get(kind + "_volume_db", -8)))


func _apply_settings() -> void:
	_update_layer(_music, "music", _wanted_music if Settings.music_on else "")
	_update_layer(_ambience, "ambience", _wanted_ambience if Settings.sfx_on else "")
	if not Settings.sfx_on:
		for voice in _sfx_players:
			voice.stop()


func play_sfx(cue: String) -> void:
	if not Settings.sfx_on:
		return
	if not _effects.has(cue):
		_effects[cue] = _stream("sfx", cue)
	var stream: AudioStream = _effects[cue]
	if stream == null:
		return
	for voice in _sfx_players:
		if not voice.playing:
			voice.stream = stream
			voice.volume_db = float(Data.audio.get("sfx_volume_db", -5))
			voice.play()
			return
