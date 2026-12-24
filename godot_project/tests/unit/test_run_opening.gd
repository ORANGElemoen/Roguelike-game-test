extends "res://tests/test_case.gd"
## The morning at the inn before each run (RunOpening): which line Mags
## says, what the tally board shows, full or short, and what the profile
## remembers.

const PROFILE := "user://test_morning_profile.json"


func _profile() -> PlayerProfile:
	PlayerProfile.path = PROFILE
	PlayerProfile.delete()
	return PlayerProfile.new()


func _last(p: PlayerProfile, result: String, grade: int = 0, acts: int = 0, new_page: bool = false) -> void:
	p.recent.push_front({"result": result, "grade": grade, "kit": "starter", "score": 1000, "sections": 5, "seed": 1, "acts": acts, "new_page": new_page})
	p.runs_finished += 1
	p.runs_started = maxi(p.runs_started, p.runs_finished)
	if result == "fall":
		p.falls += 1
	else:
		p.summits += 1


func test_the_first_morning_names_him() -> void:
	var p := _profile()
	var line := RunOpening.choose(p, 0, Unlocks.STARTER_KIT)
	assert_eq(String(line.id), "first")
	assert_true(String(line.text).begins_with("Mags: \""), "Mags says it")
	assert_eq(line.voices, ["mags_morning_first"])
	PlayerProfile.delete()


func test_a_new_grade_comes_before_anything_else_once() -> void:
	var p := _profile()
	_last(p, "summit", 0, 3)
	var line := RunOpening.choose(p, 3, Unlocks.STARTER_KIT)
	assert_eq(String(line.id), "grade_3")
	assert_true(String(line.text).contains("Grade three"), "names the grade")
	p.start_run(line.id, line.once)
	assert_true(String(RunOpening.choose(p, 3, Unlocks.STARTER_KIT).id) != "grade_3", "plays once")
	PlayerProfile.delete()


func test_the_morning_after_a_new_page_asks_how_she_was() -> void:
	var p := _profile()
	_last(p, "summit", 2, 3, true)
	var line := RunOpening.choose(p, 0, Unlocks.STARTER_KIT)
	assert_eq(String(line.id), "page_2")
	assert_true(String(line.text).contains("How was she?"), "Mags asks")
	assert_true(String(line.text).contains("stew"), "Jeff answers with the grade 2 page")
	assert_eq(line.voices, ["mags_morning_how_was_she", "jeff_morning_page_2"])
	PlayerProfile.delete()


func test_after_a_fall_mags_talks_about_where_he_fell() -> void:
	var p := _profile()
	_last(p, "fall", 0, 1)
	var line := RunOpening.choose(p, 0, Unlocks.STARTER_KIT)
	assert_true(String(line.id).begins_with("fall_act2_"), "fell in Act II: %s" % line.id)
	assert_false(bool(line.once), "a pool line")
	PlayerProfile.delete()


func test_pool_lines_dont_repeat_the_last_few() -> void:
	var p := _profile()
	_last(p, "fall", 0, 0)
	var seen := []
	for i in 3:
		var line := RunOpening.choose(p, 0, Unlocks.STARTER_KIT)
		assert_false(seen.has(line.id), "no repeat: %s" % line.id)
		seen.append(line.id)
		p.start_run(line.id, line.once)
	PlayerProfile.delete()


func test_a_summit_with_no_new_page_and_any_other_morning() -> void:
	var p := _profile()
	_last(p, "summit", 0, 3, false)
	assert_true(String(RunOpening.choose(p, 0, Unlocks.STARTER_KIT).id).begins_with("no_page_"), "no new page")
	var q := _profile()
	q.runs_started = 4
	q.morning_seen.append("first")
	assert_true(String(RunOpening.choose(q, 0, Unlocks.STARTER_KIT).id).begins_with("any_"), "an ordinary morning")
	PlayerProfile.delete()


func test_milestones_the_cushion_and_kits_play_once() -> void:
	var p := _profile()
	for i in 9:
		_last(p, "fall", 0, 0)
	assert_eq(String(RunOpening.choose(p, 0, Unlocks.STARTER_KIT).id), "run_10")
	p.start_run("run_10", true)
	_last(p, "fall", 0, 0)
	assert_eq(String(RunOpening.choose(p, 0, Unlocks.STARTER_KIT).id), "cushion", "ten falls")
	p.start_run("cushion", true)
	assert_eq(String(RunOpening.choose(p, 0, &"alpinist").id), "kit_alpinist", "Dez's rack")
	PlayerProfile.delete()


func test_every_line_has_a_voice_line() -> void:
	for l in LoreText.morning_lines():
		assert_false(VoiceLines.line(String(l.id)).is_empty(), "%s is in the voice script" % l.id)
	assert_eq(LoreText.MORNING_GRADE.size(), DifficultyGrades.MAX + 1)
	assert_eq(LoreText.MORNING_PAGE_REPLIES.size(), DifficultyGrades.MAX + 1)
	for kit in Unlocks.KITS:
		if kit != Unlocks.STARTER_KIT:
			assert_true(LoreText.MORNING_KITS.has(kit), "%s has a line" % kit)


func test_full_on_early_runs_and_special_mornings_short_after() -> void:
	var p := _profile()
	var full := RunOpening.panels(p, 0, Unlocks.STARTER_KIT, RunOpening.Mode.AUTO, "On the Lower Slopes today: Fair.")
	assert_eq(full.size(), 4, "the inn, the watch, the walk out and the tally")
	assert_false(full[0].has("kind"), "the inn is a plain painting, no board over it")
	assert_eq(StringName(full[0].art_fallback), &"opening_4_inn_door", "Mags behind the bar")
	assert_true(String(full[1].text).contains("Lower Slopes"), "the watch names today's weather")
	assert_eq(String(full[2].kind), "film", "Jeff walks out of the inn")
	assert_true(bool(full[2].full), "the whole walk on an early run")
	assert_eq(String(full[3].kind), "tally", "the last beat is the tally on black")
	p.runs_started = 6
	p.morning_seen.append("first")
	var short := RunOpening.panels(p, 0, Unlocks.STARTER_KIT, RunOpening.Mode.AUTO)
	assert_eq(short.size(), 3, "short: Mags, the short walk out, the tally")
	assert_eq(String(short[1].kind), "film")
	assert_false(bool(short[1].full), "the short walk out")
	assert_eq(String(short[-1].kind), "tally")
	assert_eq(RunOpening.panels(p, 2, Unlocks.STARTER_KIT, RunOpening.Mode.AUTO, "", "Grade 2: rule").size(), 4, "a new grade plays in full")
	assert_eq(RunOpening.panels(p, 0, Unlocks.STARTER_KIT, RunOpening.Mode.FULL).size(), 4)
	assert_true(bool(RunOpening.panels(p, 0, Unlocks.STARTER_KIT, RunOpening.Mode.FULL)[2].full), "Full: the whole walk")
	assert_false(bool(RunOpening.panels(p, 0, Unlocks.STARTER_KIT, RunOpening.Mode.SHORT)[1].full), "Short: the short walk")
	assert_eq(RunOpening.panels(p, 0, Unlocks.STARTER_KIT, RunOpening.Mode.OFF), [], "off")
	PlayerProfile.delete()


func test_the_tally_counts_the_run_about_to_start() -> void:
	var p := _profile()
	p.runs_started = 11
	assert_eq(int(RunOpening.tally_facts(p).runs), 12)
	var panels := RunOpening.panels(p, 0, Unlocks.STARTER_KIT, RunOpening.Mode.SHORT)
	assert_eq(int((panels[-1].tally as Dictionary).runs), 12, "twelve marks on the last beat")
	PlayerProfile.delete()


func test_the_profile_keeps_the_mornings() -> void:
	var p := _profile()
	p.start_run("first", true)
	p.start_run("any_03", false)
	var l := PlayerProfile.load_from(PROFILE)
	assert_eq(l.runs_started, 2)
	assert_true(l.morning_seen.has("first"), "fire-once lines")
	assert_eq(Array(l.morning_recent), ["any_03"], "the last pool lines")
	PlayerProfile.delete()


func test_old_profiles_count_their_finished_runs() -> void:
	var p := PlayerProfile.new()
	p.from_dict({"runs_finished": 7})
	assert_eq(p.runs_started, 7)


func test_a_panel_with_its_own_lines_says_those() -> void:
	assert_eq(VoiceLines.ids_for_panel({"art": &"opening_3_watch", "voices": []}, 2), [], "the morning's watch panel isn't the prologue's narration")
	assert_eq(VoiceLines.ids_for_panel({"art": &"opening_3_watch"}, 4), ["narr_opening_3"], "the prologue's is")


func test_an_unrecorded_line_never_borrows_the_computers_voice() -> void:
	# Mags and Jeff have recorded lines, so a new line of theirs stays
	# silent until recorded rather than sounding like someone else.
	assert_true(VoiceDirector.speaker_recorded("mags_morning_first"), "Mags has her own voice")
	assert_true(VoiceDirector.speaker_recorded("jeff_morning_page_0"), "so does Jeff")
	assert_true(VoiceDirector.has_recording("mags_morning_first"), "Mags's morning lines are recorded (af_nicole, like her others)")
	for g in LoreText.MORNING_PAGE_REPLIES.size():
		assert_true(VoiceDirector.has_recording("jeff_morning_page_%d" % g), "Jeff's reply after page %d is recorded" % g)


func test_jeffs_voice_and_bubbles_turn_off_separately() -> void:
	var old_voice := GameSettings.jeff_voice
	var old_bubbles := GameSettings.jeff_bubbles
	var bark := JeffBark.new()
	bark._ready()
	var heard := []
	bark.spoke.connect(func(l: String) -> void: heard.append(l))
	for case in [[true, true, 1, true], [false, true, 0, true], [true, false, 1, false], [false, false, 0, false]]:
		GameSettings.jeff_voice = case[0]
		GameSettings.jeff_bubbles = case[1]
		heard.clear()
		bark.visible = false
		bark.say("Kevin, no.")
		assert_eq(heard.size(), case[2], "voice %s" % str(case[0]))
		assert_eq(bark.visible, case[3], "bubble %s" % str(case[1]))
	GameSettings.jeff_voice = old_voice
	GameSettings.jeff_bubbles = old_bubbles
	bark.free()
