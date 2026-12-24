class_name VoiceDirector
extends Node
## Speaks the game's lines (polish item 9, 23 Dec 2026). Child of the Audio
## autoload, beside AudioDirector, and like it watches the screens rather
## than being called from them:
##
## - Jeff's speech bubble (JeffBark.spoke)
## - story panels (StoryScene.panel_shown): the opening, the summit
##   register, June's pages (Jeff starts reading, June takes over), Juniper
##   House, being sent down
## - Prue at her stall (TraderScreen.prue_spoke)
## - the character you meet at an event (EventScreen.greeting)
## - Mags or Jeff on the end screen (RunEndScreen.lore_line)
## - Mags's first-time tips (MagsTipToast.spoke)
##
## A line plays its recorded file, res://assets/audio/voice/<speaker>/<id>
## (.ogg, .wav or .mp3; ids in VoiceLines and VOICE_SCRIPT.md). With the
## Voices setting on "With placeholders", a line with no file yet is read by
## the computer's own text-to-speech voice instead. Music dips while anyone
## speaks. The words are always on screen too.

## How far the music dips under a voice, in dB.
const DUCK_DB := 8.0
## Placeholder voices: [pitch, rate, which installed voice] per speaker, so
## each character sounds a little different.
const TTS_STYLE := {
	"jeff": [1.0, 1.05, 0], "june": [0.95, 0.92, 1], "mags": [0.85, 0.95, 1],
	"prue": [1.12, 1.08, 1], "dez": [1.15, 1.05, 0], "hennie": [0.75, 0.88, 0],
	"kasia": [1.2, 1.1, 1], "narrator": [0.95, 0.95, 0],
}

var audio: Node
var _player: AudioStreamPlayer
var _queue: Array = []
var _speaking := false
var _tts_on := false
var _duck := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	audio = get_parent()
	_player = AudioStreamPlayer.new()
	_player.bus = &"Voice"
	_player.finished.connect(_next)
	add_child(_player)
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(n: Node) -> void:
	match AudioDirector._class_of(n):
		"JeffBark":
			n.connect("spoke", func(line: String) -> void: say_ids(VoiceLines.ids_for_text(line)))
		"StoryScene":
			n.connect("panel_shown", func(_i: int, p: Dictionary) -> void:
				stop()
				say_ids(VoiceLines.ids_for_panel(p, (n.get("panels") as Array).size())))
			n.connect("finished", stop)
		"TraderScreen":
			n.connect("prue_spoke", func(moment: StringName, index: int, _line: String) -> void:
				stop()
				say_ids(["prue_%s_%02d" % [moment, index + 1]]))
			n.connect("visibility_changed", func() -> void:
				if not n.visible: stop())
		"EventScreen":
			n.connect("visibility_changed", func() -> void:
				if n.visible:
					var g := String(n.get("greeting"))
					if g != "":
						var ids := []
						for id in VoiceLines.ids_for_text(g):
							# Jeff's own lines follow the Jeff's voice setting.
							if String(VoiceLines.line(id).get("speaker", "")) != "jeff" or GameSettings.jeff_voice:
								ids.append(id)
						say_ids(ids)
				else:
					stop())
		"MagsTipToast":
			n.connect("spoke", func(id: String) -> void: say_ids([id]))
		"RunEndScreen":
			n.connect("visibility_changed", func() -> void:
				if n.visible:
					var line := String(n.get("lore_line"))
					var ids := VoiceLines.ids_for_text(line)
					if ids.is_empty() and line == LoreText.SUMMIT_LINE:
						ids = ["jeff_summit_01"]
					say_ids(ids)
				else:
					stop())


## The Voices setting: 0 off, 1 recorded lines only, 2 recorded lines and
## placeholders for the rest.
static func mode() -> int:
	return GameSettings.voices


## True when [param id] would make a sound now (a file, or a placeholder).
func can_say(id: String) -> bool:
	if mode() == 0 or VoiceLines.line(id).is_empty():
		return false
	return has_recording(id) or (mode() == 2 and _tts_available() and not speaker_recorded(id))


## True when the bubble showing [param line] will be spoken (AudioDirector
## skips its little mumble then).
func will_voice(line: String) -> bool:
	for id in VoiceLines.ids_for_text(line):
		if can_say(id):
			return true
	return false


static func has_recording(id: String) -> bool:
	return _file(id) != ""


static func _file(id: String) -> String:
	var base := VoiceLines.base_path(id)
	for ext in AudioManager.EXTENSIONS:
		var p := "%s.%s" % [base, ext]
		if ResourceLoader.exists(p) or FileAccess.file_exists(p):
			return p
	return ""


## Says [param ids] one after another (anything already playing stops).
func say_ids(ids: Array) -> void:
	if mode() == 0 or ids.is_empty():
		return
	_queue = ids.duplicate()
	if not _speaking:
		_next()


func is_speaking() -> bool:
	return _speaking


func stop() -> void:
	_queue.clear()
	_player.stop()
	if _tts_on:
		DisplayServer.tts_stop()
		_tts_on = false
	_set_speaking(false)


func _next() -> void:
	_tts_on = false
	while not _queue.is_empty():
		var id: String = _queue.pop_front()
		var path := _file(id)
		if path != "":
			var s := _load_any(path)
			if s != null:
				_player.stream = s
				_player.play()
				_set_speaking(true)
				return
		if mode() == 2 and _tts_available() and not speaker_recorded(id):
			_speak_placeholder(id)
			return
	_set_speaking(false)


## True when [param id]'s speaker already has recorded lines: a line of
## theirs not recorded yet stays silent (its words still show) rather than
## switching to the computer's voice, which sounds like someone else
## (Orange, 24 Dec 2026: Mags's new morning lines).
static func speaker_recorded(id: String) -> bool:
	var who := String(VoiceLines.line(id).get("speaker", ""))
	if who == "":
		return false
	if not _recorded_speakers.has(who):
		var any := false
		for l in VoiceLines.all():
			if String(l.speaker) == who and has_recording(String(l.id)):
				any = true
				break
		_recorded_speakers[who] = any
	return bool(_recorded_speakers[who])


static var _recorded_speakers := {}


static func _load_any(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path) as AudioStream
	match path.get_extension():
		"ogg":
			return AudioStreamOggVorbis.load_from_file(path)
		"wav":
			return AudioStreamWAV.load_from_file(path)
		"mp3":
			return AudioStreamMP3.load_from_file(path)
	return null


# ---- Placeholder voices (the computer's own text-to-speech) -----------------------

static func _tts_available() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if not ProjectSettings.get_setting("audio/general/text_to_speech", false):
		return false
	return not DisplayServer.tts_get_voices_for_language("en").is_empty()


func _speak_placeholder(id: String) -> void:
	var l := VoiceLines.line(id)
	var style: Array = TTS_STYLE.get(String(l.speaker), [1.0, 1.0, 0])
	var voices := DisplayServer.tts_get_voices_for_language("en")
	var voice: String = voices[int(style[2]) % voices.size()]
	var vol := roundi(100.0 * GameSettings.voice_volume * GameSettings.master_volume)
	DisplayServer.tts_speak(String(l.text), voice, vol, float(style[0]), float(style[1]))
	_tts_on = true
	_set_speaking(true)


func _process(delta: float) -> void:
	if _tts_on and not DisplayServer.tts_is_speaking():
		_next()
	# Music dips while anyone speaks.
	var want := 1.0 if _speaking else 0.0
	if not is_equal_approx(_duck, want):
		_duck = move_toward(_duck, want, delta * 3.0)
		var i := AudioServer.get_bus_index(GameSettings.MUSIC_BUS)
		if i >= 0 and GameSettings.music_volume > 0.001:
			AudioServer.set_bus_volume_db(i, GameSettings.volume_to_db(GameSettings.music_volume) - DUCK_DB * _duck)


func _set_speaking(on: bool) -> void:
	_speaking = on
