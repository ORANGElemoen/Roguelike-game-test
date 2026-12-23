class_name AudioManager
extends Node
## Plays the game's music, ambience and sounds (autoload "Audio").
##
## Every sound has a key such as "music/menu_theme" or "sfx/grab_rock". The
## real file lives at res://assets/audio/<key>.mp3 (.ogg and .wav also work);
## a sound with variants uses <key>_01, <key>_02 ... and one is picked at
## random. Until a real file is there, PlaceholderSynth makes a stand-in, so
## a missing file never crashes or silences the game. The prompts and every
## file name are in documentation/AUDIO_PROMPTS.md.
##
## Buses: "Music" and "SFX" (the volume settings use these), plus
## "Ambience", which sends into SFX. They are created here only if the
## project's bus layout doesn't already have them.
##
## AudioDirector (a child) listens to the game and decides what plays when;
## anything else can call Audio.sfx("sfx/ui_click") or
## Audio.play_music("music/menu_theme") directly.

const ROOT := "res://assets/audio/"
## Where real files are looked for (tests point it elsewhere).
static var root := ROOT
const EXTENSIONS: Array[String] = ["mp3", "ogg", "wav"]
const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"
const AMBIENCE_BUS := &"Ambience"
const VOICE_BUS := &"Voice"
const SFX_VOICES := 14
## Music sits a little under the sounds; ambience under both.
const MUSIC_DB := -6.0
const AMBIENCE_DB := -10.0
const WEATHER_DB := -12.0
const SILENT_DB := -60.0

## Sounds that loop when played with sfx_loop(), plus all music except the
## stings and all ambience.
const STINGS: Array[String] = ["music/summit_reached", "music/run_failed"]

var director: Node
## Prints every sound, music and ambience change (run with -- --audio-log).
var log_events := false
var _cache := {}  # key -> Array[AudioStream]
var _real := {}  # key -> true when its streams are real files
var _last_variant := {}  # key -> index played last
var _last_played := {}  # key -> msec, for rate limits
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _loops := {}  # key -> AudioStreamPlayer

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _layer: AudioStreamPlayer
var _sting: AudioStreamPlayer
var _music_key := ""
var _intensity := 0.0
var _amb_a: AudioStreamPlayer
var _amb_b: AudioStreamPlayer
var _weather: AudioStreamPlayer
var _amb_key := ""
var _weather_key := ""
## Music and ambience placeholders take a moment to build, so they are made
## on a worker thread at start; a track asked for before it is ready starts
## as soon as it is.
var _warm_mutex := Mutex.new()
var _warm := {}  # key -> AudioStream, filled by the worker
var _warm_pending := {}  # key -> true until the worker has made it
var _warm_task := -1
var _waiting := {}  # "music" / "ambience" / "weather" -> key to start when ready


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	log_events = "--audio-log" in OS.get_cmdline_user_args()
	ensure_buses()
	_music_a = _player(MUSIC_BUS)
	_music_b = _player(MUSIC_BUS)
	_layer = _player(MUSIC_BUS)
	_sting = _player(MUSIC_BUS)
	_amb_a = _player(AMBIENCE_BUS)
	_amb_b = _player(AMBIENCE_BUS)
	_weather = _player(AMBIENCE_BUS)
	for i in SFX_VOICES:
		_voices.append(_player(SFX_BUS))
	_start_warm_up()
	var script: Script = load("res://scripts/audio/audio_director.gd")
	director = script.new()
	director.name = "AudioDirector"
	add_child(director)
	# Spoken lines (polish item 9).
	var voice: Node = (load("res://scripts/audio/voice_director.gd") as Script).new()
	voice.name = "VoiceDirector"
	add_child(voice)


## Adds the Music, SFX and Ambience buses when the layout lacks them.
static func ensure_buses() -> void:
	_ensure_bus(MUSIC_BUS, &"Master")
	_ensure_bus(SFX_BUS, &"Master")
	# Ambience has its own Settings slider (polish item 4), so it no longer
	# rides on the sound-effect volume; Voice is for spoken lines.
	_ensure_bus(AMBIENCE_BUS, &"Master")
	if AudioServer.get_bus_send(AudioServer.get_bus_index(AMBIENCE_BUS)) != &"Master":
		AudioServer.set_bus_send(AudioServer.get_bus_index(AMBIENCE_BUS), &"Master")
	_ensure_bus(VOICE_BUS, &"Master")


static func _ensure_bus(bus: StringName, send: StringName) -> void:
	if AudioServer.get_bus_index(bus) != -1:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bus)
	AudioServer.set_bus_send(i, send)


## Sets a bus volume from 0..1 (for settings sliders).
static func set_bus_volume(bus: StringName, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i != -1:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.0001)))
		AudioServer.set_bus_mute(i, linear <= 0.0)


func _player(bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


# ---- Finding sounds ---------------------------------------------------------------------

## True when [param key] has a real file (any variant) in res://assets/audio.
func has_real(key: String) -> bool:
	streams(key)
	return _real.get(key, false)


## All variants of [param key]: the real files if any exist, otherwise the
## placeholders. Empty when neither exists.
func streams(key: String) -> Array:
	if _cache.has(key):
		return _cache[key]
	var found: Array = []
	var single := load_file(key)
	if single != null:
		found.append(single)
	for i in range(1, 10):
		var s := load_file("%s_%02d" % [key, i])
		if s == null:
			break
		found.append(s)
	_real[key] = not found.is_empty()
	if found.is_empty() and _warm_pending.has(key):
		_warm_mutex.lock()
		var made: AudioStream = _warm.get(key)
		_warm_mutex.unlock()
		if made == null:
			return []  # still being made; not cached, so asked again later
		_warm_pending.erase(key)
		found.append(made)
	elif found.is_empty():
		for v in PlaceholderSynth.VARIANTS.get(key, 1):
			var p := PlaceholderSynth.make(key, v)
			if p != null:
				found.append(p)
	var looping := is_looping(key)
	for s in found:
		_set_loop(s, looping)
	_cache[key] = found
	return found


## Loads res://assets/audio/<name>.mp3, .ogg or .wav, or null. Files dropped
## in but not yet imported by the editor are read straight from disk.
static func load_file(name: String) -> AudioStream:
	for ext in EXTENSIONS:
		var path := "%s%s.%s" % [root, name, ext]
		if ResourceLoader.exists(path):
			var res := load(path)
			if res is AudioStream:
				return res
		elif FileAccess.file_exists(path):
			var s: AudioStream = null
			match ext:
				"mp3":
					s = AudioStreamMP3.load_from_file(path)
				"ogg":
					s = AudioStreamOggVorbis.load_from_file(path)
				"wav":
					s = AudioStreamWAV.load_from_file(path)
			if s != null:
				return s
	return null


static func is_looping(key: String) -> bool:
	if key in STINGS:
		return false
	return key.begins_with("music/") or key.begins_with("ambience/") or key == "sfx/stamina_low_breath"


static func _set_loop(s: AudioStream, on: bool) -> void:
	if s is AudioStreamMP3 or s is AudioStreamOggVorbis:
		s.loop = on
	elif s is AudioStreamWAV and on and s.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)


## Forgets loaded sounds, so files added while the game runs are picked up.
func reload() -> void:
	_cache.clear()
	_real.clear()


func _pick(key: String) -> AudioStream:
	var list := streams(key)
	if list.is_empty():
		return null
	if list.size() == 1:
		return list[0]
	var last: int = _last_variant.get(key, -1)
	var i := randi() % list.size()
	if i == last:
		i = (i + 1) % list.size()
	_last_variant[key] = i
	return list[i]


func _start_warm_up() -> void:
	var keys: Array[String] = []
	var order: Array = ["music/menu_theme", "music/map_act1_lower_slopes", "ambience/amb_act1_forest", "music/climb_act1"]
	order.append_array(PlaceholderSynth.MUSIC.keys())
	order.append_array(STINGS)
	order.append_array(["ambience/amb_act2_glacier", "ambience/amb_act3_ridge", "ambience/weather_snow", "ambience/weather_storm"])
	for k in order:
		if not k in keys and load_file(k) == null:
			keys.append(k)
			_warm_pending[k] = true
	if keys.is_empty():
		return
	_warm_task = WorkerThreadPool.add_task(_warm_up.bind(keys), false, "Audio placeholders")


func _warm_up(keys: Array[String]) -> void:
	for k in keys:
		var s := PlaceholderSynth.make(k)
		_set_loop(s, is_looping(k))
		_warm_mutex.lock()
		_warm[k] = s
		_warm_mutex.unlock()


func _exit_tree() -> void:
	if _warm_task != -1:
		WorkerThreadPool.wait_for_task_completion(_warm_task)
		_warm_task = -1


func _process(_delta: float) -> void:
	if _waiting.is_empty():
		return
	for kind in _waiting.keys():
		var key: String = _waiting[kind]
		if streams(key).is_empty():
			continue
		_waiting.erase(kind)
		match kind:
			"music":
				if _music_key == key:
					_music_key = ""
					play_music(key)
			"ambience":
				if _amb_key == key:
					_amb_key = ""
					play_ambience(key)
			"weather":
				if _weather_key == key:
					_weather_key = ""
					set_weather(key)


# ---- Sounds -----------------------------------------------------------------------------

## Plays a one-shot sound. [param min_gap] skips it if the same key played
## less than that many seconds ago (hover sounds and fast ticks).
func sfx(key: String, pitch: float = 1.0, volume_db: float = 0.0, min_gap: float = 0.0) -> void:
	var now := Time.get_ticks_msec()
	if min_gap > 0.0 and now - int(_last_played.get(key, -100000)) < int(min_gap * 1000.0):
		return
	var s := _pick(key)
	if s == null:
		return
	if log_events:
		print("audio: sfx %s%s" % [key, "" if has_real(key) else " (placeholder)"])
	_last_played[key] = now
	var p := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	p.stream = s
	p.pitch_scale = clampf(pitch, 0.25, 4.0)
	p.volume_db = volume_db
	p.play()


## Plays [param key] after [param delay] seconds.
func sfx_later(delay: float, key: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if delay <= 0.0:
		sfx(key, pitch, volume_db)
		return
	get_tree().create_timer(delay).timeout.connect(sfx.bind(key, pitch, volume_db))


## Starts or stops a looping sound such as heavy breathing.
func sfx_loop(key: String, on: bool, volume_db: float = -4.0) -> void:
	var p: AudioStreamPlayer = _loops.get(key)
	if on:
		if p != null and p.playing:
			return
		if p == null:
			p = _player(SFX_BUS)
			_loops[key] = p
		var s := _pick(key)
		if s == null:
			return
		p.stream = s
		p.volume_db = volume_db
		p.play()
	elif p != null and p.playing:
		p.stop()


func is_loop_playing(key: String) -> bool:
	var p: AudioStreamPlayer = _loops.get(key)
	return p != null and p.playing


# ---- Music ------------------------------------------------------------------------------

func current_music() -> String:
	return _music_key


## Crossfades to [param key] (no change if it is already playing). An
## optional "<key>_layer" file plays in sync and follows set_intensity().
## "" fades the music out.
func play_music(key: String, fade: float = 1.5) -> void:
	if key == _music_key:
		return
	if log_events:
		print("audio: music %s" % (key if key != "" else "(fade out)"))
	_music_key = key
	var old := _music_a
	_music_a = _music_b
	_music_b = old
	_fade(old, SILENT_DB, fade, true)
	_fade(_layer, SILENT_DB, fade, true)
	_waiting.erase("music")
	if key == "":
		return
	var s := _pick(key)
	if s == null:
		if _warm_pending.has(key):
			_waiting["music"] = key
		return
	_music_a.stream = s
	_music_a.volume_db = SILENT_DB
	_music_a.play()
	_fade(_music_a, _base_db(), fade, false)
	var layer_key := key + "_layer"
	if has_real(layer_key):
		_layer.stream = _pick(layer_key)
		_layer.volume_db = SILENT_DB
		_layer.play()
		_fade(_layer, _layer_db(), fade, false)


## Tweens a player's volume, replacing any fade already running on it.
func _fade(p: AudioStreamPlayer, to_db: float, time: float, stop_after: bool) -> void:
	var old: Tween = p.get_meta(&"fade") if p.has_meta(&"fade") else null
	if old != null and old.is_valid():
		old.kill()
	if stop_after and not p.playing:
		return
	var t := create_tween()
	t.tween_property(p, "volume_db", to_db, time)
	if stop_after:
		t.tween_callback(p.stop)
	p.set_meta(&"fade", t)


func _fading(p: AudioStreamPlayer) -> bool:
	var t: Tween = p.get_meta(&"fade") if p.has_meta(&"fade") else null
	return t != null and t.is_running()


## Momentum feel, 0..1: fades the climbing layer in (or, with no layer
## file, lifts the track a few dB).
func set_intensity(t: float) -> void:
	t = clampf(t, 0.0, 1.0)
	if is_equal_approx(t, _intensity):
		return
	_intensity = t
	if not _fading(_music_a):
		_music_a.volume_db = _base_db()
	if _layer.playing and not _fading(_layer):
		_layer.volume_db = _layer_db()


func intensity() -> float:
	return _intensity


func _base_db() -> float:
	if has_real(_music_key + "_layer"):
		return MUSIC_DB
	return MUSIC_DB - 4.0 + 4.0 * _intensity


func _layer_db() -> float:
	return MUSIC_DB + linear_to_db(maxf(_intensity, 0.001))


## A short music sting (summit, failed run): the music fades out under it.
func play_sting(key: String) -> void:
	var s := _pick(key)
	if s == null and _warm_pending.has(key):
		s = PlaceholderSynth.make(key)  # not made yet: make it now (short)
	if log_events:
		print("audio: sting %s" % key)
	play_music("", 0.6)
	if s == null:
		return
	_sting.stream = s
	_sting.volume_db = MUSIC_DB + 2.0
	_sting.play()


# ---- Ambience ---------------------------------------------------------------------------

## Crossfades the ambience bed ("" for silence).
func play_ambience(key: String, fade: float = 2.0) -> void:
	if key == _amb_key:
		return
	if log_events:
		print("audio: ambience %s" % (key if key != "" else "(off)"))
	_amb_key = key
	var old := _amb_a
	_amb_a = _amb_b
	_amb_b = old
	_fade(old, SILENT_DB, fade, true)
	_waiting.erase("ambience")
	if key == "":
		return
	var s := _pick(key)
	if s == null:
		if _warm_pending.has(key):
			_waiting["ambience"] = key
		return
	_amb_a.stream = s
	_amb_a.volume_db = SILENT_DB
	_amb_a.play()
	_fade(_amb_a, AMBIENCE_DB, fade, false)


## The weather layer over the ambience ("" for none).
func set_weather(key: String, fade: float = 2.0) -> void:
	if key == _weather_key:
		return
	if log_events:
		print("audio: weather %s" % (key if key != "" else "(off)"))
	_weather_key = key
	_waiting.erase("weather")
	if key == "":
		_fade(_weather, SILENT_DB, fade, true)
		return
	var s := _pick(key)
	if s == null:
		if _warm_pending.has(key):
			_waiting["weather"] = key
		return
	if _weather.stream != s or not _weather.playing:
		_weather.stream = s
		_weather.volume_db = SILENT_DB
		_weather.play()
	_fade(_weather, WEATHER_DB, fade, false)


func current_ambience() -> String:
	return _amb_key


func current_weather() -> String:
	return _weather_key
