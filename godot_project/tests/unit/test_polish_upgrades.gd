extends "res://tests/test_case.gd"
## The polish upgrades Orange picked on 23 Dec 2026 (POLISH_PLAN.md): one
## test or more for each item that has logic of its own.


# ---- 2. Jeff easier to see ---------------------------------------------------------

func test_climber_outline_covers_every_mesh_of_the_climber() -> void:
	var scene: PackedScene = load("res://assets/characters/climber_placeholder.glb")
	var climber := scene.instantiate()
	var meshes := _count_meshes(climber)
	assert_true(meshes > 0, "the climber has meshes")
	assert_eq(ClimberOutline.apply(climber, 2), meshes, "every mesh gets the outline")
	var m: Material = _first_mesh(climber).material_overlay
	assert_true(m is ShaderMaterial, "the outline is an overlay")
	assert_true(float((m as ShaderMaterial).get_shader_parameter("width")) > ClimberOutline.ACT_WIDTHS[0], "Act III's outline is a little wider than Act I's")
	climber.free()


func _count_meshes(n: Node) -> int:
	var c := 1 if n is MeshInstance3D else 0
	for k in n.get_children():
		c += _count_meshes(k)
	return c


func _first_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for k in n.get_children():
		var m := _first_mesh(k)
		if m != null:
			return m
	return null


# ---- 4. Settings upgrade -------------------------------------------------------------

const SETTINGS := "user://test_polish_upgrades_settings.cfg"


func test_new_settings_save_and_load() -> void:
	GameSettings.path = SETTINGS
	GameSettings.reset_to_defaults()
	GameSettings.set_master(0.5)
	GameSettings.set_ambience(0.25)
	GameSettings.set_voice(0.6)
	GameSettings.set_text_size(2)
	GameSettings.set_screen_shake(false)
	GameSettings.set_reduce_flashes(true)
	GameSettings.save_settings()
	GameSettings.reset_to_defaults()
	assert_eq(GameSettings.text_scale(), 1.0, "defaults: normal text")
	assert_true(GameSettings.screen_shake, "defaults: shake on")
	GameSettings.load_settings()
	assert_eq(GameSettings.master_volume, 0.5, "master came back")
	assert_eq(GameSettings.ambience_volume, 0.25, "ambience came back")
	assert_eq(GameSettings.voice_volume, 0.6, "voices came back")
	assert_eq(GameSettings.text_scale(), 1.3, "larger text came back")
	assert_false(GameSettings.screen_shake, "shake off came back")
	assert_true(GameSettings.reduce_flashes, "reduce flashes came back")
	assert_eq(UIStyle.hint_size(), roundi(13 * 1.3), "hints grow with the text size")
	var amb := AudioServer.get_bus_index(GameSettings.AMBIENCE_BUS)
	assert_true(amb >= 0 and AudioServer.get_bus_send(amb) == &"Master", "ambience has its own volume, not under sound effects")
	assert_true(AudioServer.get_bus_index(GameSettings.VOICE_BUS) >= 0, "there is a Voice bus")
	assert_eq(AudioServer.get_bus_volume_db(amb), GameSettings.volume_to_db(0.25), "the Ambience bus follows its slider")
	GameSettings.reset_to_defaults()
	GameSettings.path = GameSettings.PATH
	if FileAccess.file_exists(SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func test_camera_shake_follows_the_setting() -> void:
	var cam := FollowCamera.new()
	GameSettings.screen_shake = false
	cam.shake(0.3)
	assert_eq(cam._shake, 0.0, "no shake when it's off")
	GameSettings.screen_shake = true
	cam.shake(0.3)
	assert_eq(cam._shake, 0.3, "shakes when it's on")
	cam.free()


# ---- 6. Warning before a run-ending miss ---------------------------------------------

func test_target_chip_warns_when_a_miss_would_end_the_run() -> void:
	var top := TopHud.new()
	top._ready()  # builds its bars without a scene tree
	top.set_target(640, 1000, 14)
	# 100 of 640 points misses by most of the target, so the slip grows to 38 Grip.
	top.show_state({"grip": 40, "stamina": 50, "momentum": 0, "score": 1100, "multiplier": 1.0}, false)
	assert_eq(top.miss_slip(), EncounterRunner.slip_for(640, 100, 14), "the warning uses the scaled slip")
	assert_false(top.miss_would_fall(), "40 Grip survives a 38 Grip slip")
	top.show_state({"grip": 12, "stamina": 50, "momentum": 0, "score": 1100, "multiplier": 1.0}, false)
	assert_true(top.miss_would_fall(), "12 Grip doesn't")
	assert_true("YOU HAVE 12" in top.miss_warning_text(), "the warning gives the numbers")
	top.show_state({"grip": 12, "stamina": 50, "momentum": 0, "score": 1700, "multiplier": 1.0}, false)
	assert_false(top.miss_would_fall(), "no warning once the target is met")
	top.free()


# ---- 7. Prue's lines and stall ---------------------------------------------------------

func test_prue_has_lines_for_every_moment_at_her_stall() -> void:
	for moment in [&"greet", &"sale", &"buy", &"meal", &"sharpen", &"broke", &"leave"]:
		var lines: Array = LoreText.PRUE_LINES.get(moment, [])
		assert_true(lines.size() >= 2, "Prue has lines for %s" % moment)
		assert_eq(LoreText.prue_line(moment, 0), lines[0], "line 0 of %s" % moment)
		assert_eq(LoreText.prue_line(moment, lines.size()), lines[0], "picks wrap around")
	assert_true(LoreText.PRUE_LINES[&"greet"].size() >= 6, "several greetings, so visits don't repeat")


# ---- 8. Juice pass ---------------------------------------------------------------------

func test_edge_flash_is_softer_with_reduce_flashes() -> void:
	var f := FeedbackLayer.new()
	GameSettings.reduce_flashes = false
	f.edge_flash(Color.RED, 0.5)
	assert_eq(f._edge[3], 0.5, "full glow normally")
	GameSettings.reduce_flashes = true
	f.edge_flash(Color.RED, 0.5)
	assert_true(absf(float(f._edge[3]) - 0.2) < 0.001, "softer with Reduce flashes")
	GameSettings.reduce_flashes = false
	f.free()


func test_hit_stop_never_runs_headless() -> void:
	HitStop.hit(null, 0.1)
	assert_eq(Engine.time_scale, 1.0, "no freeze without a tree or a display")


## Regression (24 Dec 2026): after a slip and then a fall the game stayed in
## slow motion, because the freeze ended only if the clock had passed its
## end time when the timer fired, and the timer often fired a moment early.
func test_hit_stop_always_ends_when_its_timer_fires() -> void:
	HitStop.reset()
	var slip := HitStop._begin(0.07)
	assert_eq(Engine.time_scale, HitStop.SLOW, "a slip freezes")
	var fall := HitStop._begin(0.11)
	assert_true(fall > slip, "the fall's longer freeze takes over")
	HitStop._end(slip)
	assert_eq(Engine.time_scale, HitStop.SLOW, "the slip's timer doesn't cut the fall's freeze short")
	# The fall's timer fires (even a millisecond before its planned end).
	HitStop._end(fall)
	assert_eq(Engine.time_scale, 1.0, "back to full speed once the newest freeze ends")


func test_hit_stop_shorter_freeze_inside_a_longer_one_is_ignored() -> void:
	HitStop.reset()
	var fall := HitStop._begin(0.11)
	assert_eq(HitStop._begin(0.02), -1, "a short freeze inside a running one adds nothing")
	HitStop._end(fall)
	assert_eq(Engine.time_scale, 1.0, "the running freeze still ends it")


func test_hit_stop_reset_restores_speed() -> void:
	HitStop._begin(0.5)
	HitStop.reset()
	assert_eq(Engine.time_scale, 1.0, "leaving the climb puts the speed back")
	var stale := HitStop._token - 1
	HitStop._end(stale)
	assert_eq(Engine.time_scale, 1.0, "an old timer firing later changes nothing")


# ---- 9. Voice system and script --------------------------------------------------------

func test_every_voice_line_has_a_unique_id_and_words() -> void:
	var seen := {}
	for l in VoiceLines.all():
		assert_false(seen.has(l.id), "unique id " + l.id)
		seen[l.id] = true
		assert_true(String(l.text).strip_edges() != "", l.id + " has words to say")
		assert_true(String(l.speaker) in VoiceLines.SPEAKERS, l.id + " has a known speaker")
	assert_true(VoiceLines.all().size() >= 90, "about a hundred lines")


func test_jeffs_bubbles_and_prues_lines_find_their_recordings() -> void:
	for moment in LoreText.JEFF_LINES:
		for line in LoreText.JEFF_LINES[moment]:
			assert_false(VoiceLines.ids_for_text(line).is_empty(), "a voice id for Jeff's \"%s\"" % line)
	assert_eq(VoiceLines.base_path("prue_greet_01"), "res://assets/audio/voice/prue/prue_greet_01", "files live in voice/<speaker>/")
	assert_false(VoiceLines.line("prue_sale_03").is_empty(), "every Prue line has an id")
	assert_false(VoiceLines.ids_for_text(LoreText.EVENT_GREETINGS[&"dez"][0]).is_empty(), "Dez's greeting has an id")


func test_june_reads_her_page_and_jeff_starts_it_at_the_summit() -> void:
	var page := LoreText.page_panel(3)
	assert_eq(VoiceLines.ids_for_panel(page, 4), ["june_page_3_1974"], "summit, one-paragraph page: June reads it once")
	assert_eq(VoiceLines.ids_for_panel(page, 1), ["june_page_3_1974"], "her book: June alone")
	assert_eq(VoiceLines.ids_for_panel(LoreText.page_panel(0), 4), ["jeff_reads_page_0", "june_page_0_1966"], "summit: Jeff reads the opening line, June takes over")
	assert_eq(VoiceLines.ids_for_panel(LoreText.page_panel(8), 4), ["jeff_reads_page_8", "june_page_8_1990"], "the last page opens with Jeff too")
	assert_eq(VoiceLines.ids_for_panel(LoreText.SENT_DOWN, 2), ["narr_sent_down", "jeff_morning_mags"], "sent down: narrator, then Jeff")
	assert_eq(VoiceLines.ids_for_panel(LoreText.reply_panel(4), 4), ["june_reply_4"], "June's reply")
	assert_eq(VoiceLines.line("june_reply_4").text, "A slip's not a fall.", "her reply is her own words, ending as a sentence")
	assert_true(VoiceLines.line("june_reply_0").text.begins_with("Cheese and pickle. That's Old Tally"), "quoted pieces read as separate sentences")
	# Each person says only their own words (full playtest, 23 Dec 2026).
	assert_eq(VoiceLines.ids_for_panel(LoreText.reply_panel(3), 4), ["lily_reply_3"], "Lily says her own line on the phone")
	assert_eq(VoiceLines.line("lily_reply_3").speaker, "lily")
	assert_eq(VoiceLines.ids_for_panel(LoreText.reply_panel(8), 4), ["june_reply_8", "jeff_reply_8", "june_reply_8_end"], "June asks, Jeff answers, June has the last word")
	assert_eq(VoiceLines.line("jeff_reply_8").speaker, "jeff")
	var seracs: String = LoreText.MAGS_FALL_LINES[1][0]
	assert_eq(VoiceLines.ids_for_text(seracs), ["mags_fall_act2_01", "jeff_fall_act2_01"], "Mags asks, Jeff answers")
	for l in VoiceLines.all():
		assert_true(VoiceLines.SPEAKERS.has(String(l.speaker)), "known speaker for %s" % l.id)
	assert_eq(VoiceLines.line("june_reply_7").text, "The baby was you. Did you work that out?", "a trailing comma becomes a full stop")


func test_no_page_is_read_twice_at_the_summit() -> void:
	for g in LoreText.PAGES.size():
		var ids := VoiceLines.ids_for_panel(LoreText.page_panel(g), 4)
		var page_text := String(LoreText.PAGES[g]).replace("\n\n", " ")
		if ids.size() == 2:
			var jeff_text: String = VoiceLines.line(ids[0]).text
			assert_true(jeff_text.length() < page_text.length() / 2, "grade %d: Jeff reads only the opening line" % g)
		else:
			assert_eq(ids.size(), 1, "grade %d: June reads her page alone" % g)
		for i in ids:
			assert_false(VoiceLines.line(i).is_empty(), "grade %d: %s is a real line" % [g, i])
	for g in [1, 2, 3, 4, 5, 6, 7]:
		assert_true(VoiceLines.line("jeff_reads_page_%d" % g).is_empty(), "no line for Jeff reading the whole of page %d" % g)


func test_voice_script_and_csv_match_the_game() -> void:
	var tool: Script = load("res://scripts/tools/write_voice_script.gd")
	var md := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../documentation/VOICE_SCRIPT.md"))
	# Windows checkouts can turn line endings into CRLF: compare without them.
	assert_eq(md.replace("\r\n", "\n"), tool.script_markdown(), "VOICE_SCRIPT.md is up to date (run write_voice_script.gd)")
	assert_eq(FileAccess.get_file_as_string("res://assets/audio/voice/lines.csv").replace("\r\n", "\n"), tool.lines_csv(), "lines.csv is up to date")


func test_voices_off_says_nothing() -> void:
	var d := VoiceDirector.new()
	var old := GameSettings.voices
	GameSettings.voices = 0
	assert_false(d.can_say("jeff_perfect_01"), "off is off")
	GameSettings.voices = 1
	assert_true(VoiceDirector.has_recording("jeff_perfect_01"), "the recorded file ships with the game")
	assert_true(d.can_say("jeff_perfect_01"), "recorded-only plays a line that has a recording")
	GameSettings.voices = old
	d.free()


func test_end_of_climb_banner_stays_below_the_top_bar() -> void:
	var screen := Vector2(1280, 720)
	assert_eq(ExpeditionHUD.banner_at(Vector2(640, 20), screen).y, ExpeditionHUD.BANNER_MIN_Y, "a climber at the top of the screen")
	assert_eq(ExpeditionHUD.banner_at(Vector2(640, 400), screen), Vector2(640, 400), "left alone mid-screen")
	assert_eq(ExpeditionHUD.banner_at(Vector2(1270, 400), screen).x, 980.0, "kept inside the screen")
