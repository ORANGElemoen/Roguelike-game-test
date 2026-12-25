extends "res://tests/test_case.gd"
## Audio: every file named in documentation/AUDIO_PROMPTS.md has a
## placeholder, and a real file with the same name replaces it.



## The sound keys the prompt doc names (music/menu_theme, sfx/grab_rock ...).
static func doc_keys() -> PackedStringArray:
	var path := ProjectSettings.globalize_path("res://").path_join("../documentation/AUDIO_PROMPTS.md")
	var text := FileAccess.get_file_as_string(path)
	var re := RegEx.new()
	re.compile("`((?:music|sfx|ambience)/[a-z0-9_]+?)(?:_01)?\\.mp3`")
	var keys := PackedStringArray()
	for m in re.search_all(text):
		var k := m.get_string(1)
		if not k in keys:
			keys.append(k)
	return keys


func test_prompt_doc_lists_every_sound() -> void:
	var keys := doc_keys()
	assert_eq(keys.size(), 100, "keys in AUDIO_PROMPTS.md")
	assert_true("sfx/grab_rock" in keys)
	assert_true("music/climb_act1_layer" in keys)


func test_every_sound_has_a_placeholder_except_optional_layers() -> void:
	for key in doc_keys():
		var p := PlaceholderSynth.make(key)
		if key.ends_with("_layer"):
			assert_true(p == null, key + " layer is real-file only")
			continue
		assert_true(p != null, "placeholder for " + key)
		if p != null:
			assert_true(p.get_length() > 0.01, key + " has sound")
			var loops: bool = (p as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
			assert_eq(loops, AudioManager.is_looping(key), key + " loops")


func test_missing_file_falls_back_to_placeholders() -> void:
	var old := AudioManager.root
	AudioManager.root = "user://audio_test_empty/"
	var a := AudioManager.new()
	var list := a.streams("sfx/grab_rock")
	assert_eq(list.size(), 3, "three placeholder variants")
	assert_true(not a.has_real("sfx/grab_rock"))
	assert_eq(a.streams("sfx/not_a_sound").size(), 0, "unknown key is silent, not an error")
	a.free()
	AudioManager.root = old


func test_real_file_replaces_placeholder_and_loops() -> void:
	var dir := "user://audio_test_real/"
	DirAccess.make_dir_recursive_absolute(dir + "sfx")
	DirAccess.make_dir_recursive_absolute(dir + "music")
	var tone := PlaceholderSynth.make("sfx/ui_click") as AudioStreamWAV
	tone.save_to_wav(dir + "sfx/grab_rock_01.wav")
	tone.save_to_wav(dir + "sfx/grab_rock_02.wav")
	tone.save_to_wav(dir + "music/menu_theme.wav")
	var old := AudioManager.root
	AudioManager.root = dir
	var a := AudioManager.new()
	assert_true(a.has_real("sfx/grab_rock"))
	assert_eq(a.streams("sfx/grab_rock").size(), 2, "the two real variants, no placeholders")
	assert_true(a.has_real("music/menu_theme"))
	var music: AudioStreamWAV = a.streams("music/menu_theme")[0]
	assert_true(music.loop_mode != AudioStreamWAV.LOOP_DISABLED, "music loops")
	assert_true(not a.has_real("sfx/ui_click"))
	a.free()
	AudioManager.root = old
	for f in ["sfx/grab_rock_01.wav", "sfx/grab_rock_02.wav", "music/menu_theme.wav"]:
		DirAccess.remove_absolute(dir + f)


## Each act's climb track and its percussion layer load as real files, loop,
## and are the same length, so the layer stays on the beat loop after loop.
func test_climb_layers_match_their_tracks() -> void:
	var a := AudioManager.new()
	for act in [1, 2, 3]:
		var key := "music/climb_act%d" % act
		assert_true(a.has_real(key), key + " is a real file")
		assert_true(a.has_real(key + "_layer"), key + "_layer is a real file")
		if not (a.has_real(key) and a.has_real(key + "_layer")):
			continue
		var track: AudioStream = a.streams(key)[0]
		var layer: AudioStream = a.streams(key + "_layer")[0]
		assert_true(absf(track.get_length() - layer.get_length()) < 0.05, "%s and its layer are the same length (%.3f s, %.3f s)" % [key, track.get_length(), layer.get_length()])
		assert_true(track.get("loop") == true and layer.get("loop") == true, key + " and its layer loop")
	for key in ["music/map_act2_glacier", "music/map_act3_summit_ridge", "music/challenge_act2", "music/challenge_act3"]:
		assert_true(a.has_real(key), key + " is a real file")
		if a.has_real(key):
			assert_true(a.streams(key)[0].get_length() > 20.0, key + " is a full loop")
	a.free()
