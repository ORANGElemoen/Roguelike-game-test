extends "res://tests/test_case.gd"
## Achievements as tally board lines (TallyBoard): earned from the profile's
## totals, kept, chalked on in the next morning's tally beat, listed on
## Progress → The tally board.

const PROFILE := "user://test_tally_board_profile.json"


func _profile() -> PlayerProfile:
	PlayerProfile.path = PROFILE
	PlayerProfile.delete()
	return PlayerProfile.new()


func test_every_line_has_text_and_a_hint() -> void:
	var seen := {}
	for l in TallyBoard.LINES:
		assert_eq(l.size(), 4, "%s has id, line, word and hint" % l[0])
		assert_false(seen.has(l[0]), "%s is listed once" % l[0])
		seen[l[0]] = true
		assert_true(String(l[1]) != "" and String(l[2]) != "" and String(l[3]) != "", "%s has words" % l[0])
	assert_true(seen.has(&"sent_down_100") and seen.has(&"register_gerald"), "the two lines from the lore are there")


func test_a_new_profile_has_no_lines() -> void:
	var p := _profile()
	assert_eq(TallyBoard.update(p).size(), 0)
	assert_true(p.board.is_empty())


func test_falls_and_summits_earn_lines_once() -> void:
	var p := _profile()
	p.falls = 100
	p.summits = 1
	var fresh := TallyBoard.update(p)
	assert_true("sent_down_1" in fresh and "sent_down_10" in fresh and "sent_down_100" in fresh, "the falls lines")
	assert_false("sent_down_212" in fresh, "not Mags's record yet")
	assert_true("register_1" in fresh, "signed the register")
	assert_eq(TallyBoard.update(p).size(), 0, "nothing is chalked twice")
	assert_eq(p.board_new.size(), p.board.size(), "all of them wait for the morning")


func test_gerald_signs_the_register() -> void:
	assert_true(TallyBoard.is_gerald("Gerald"))
	assert_true(TallyBoard.is_gerald("  gerald the marmot"))
	assert_false(TallyBoard.is_gerald("Jeff"))
	var p := _profile()
	p.gerald_summits = 1
	assert_true("register_gerald" in TallyBoard.update(p))


func test_all_pages_and_grade_8() -> void:
	var p := _profile()
	for g in LoreText.PAGES.size() - 1:
		p.pages_read.append(g)
	assert_false(TallyBoard.met(&"all_pages", p), "one page short")
	p.pages_read.append(LoreText.PAGES.size() - 1)
	assert_true(TallyBoard.met(&"all_pages", p))
	p.best_summit_grade = DifficultyGrades.MAX
	assert_true(TallyBoard.met(&"grade_8", p))


func test_lines_are_kept_and_the_morning_shows_new_ones() -> void:
	var p := _profile()
	p.falls = 10
	TallyBoard.update(p)
	p.save()
	var q := PlayerProfile.load_from(PlayerProfile.file())
	assert_true(q.board.has("sent_down_10"), "kept in the profile")
	var facts := RunOpening.tally_facts(q)
	assert_eq((facts.board as Array).size(), 2, "two new lines for the morning")
	assert_true((facts.board as Array).has("Sent down 10 times"))
	var panels := RunOpening.panels(q, 0, &"starter", RunOpening.Mode.SHORT)
	var last: Dictionary = panels[panels.size() - 1]
	assert_true(float(last.auto_after) > RunOpening.TALLY_TIME, "the tally beat stays up longer for them")
	q.start_run()
	assert_true(q.board_new.is_empty(), "the morning chalked them on")
	assert_true(q.board.has("sent_down_10"), "they stay on the board")
	PlayerProfile.delete()


func test_old_profiles_get_their_lines_on_load() -> void:
	var p := _profile()
	p.falls = 3
	p.save()
	var q := PlayerProfile.load_from(PlayerProfile.file())
	assert_true(q.board.has("sent_down_1"), "earned before v0.2, chalked on load")
	PlayerProfile.delete()


func test_board_panel_counts_lines() -> void:
	var p := _profile()
	p.summits = 10
	TallyBoard.update(p)
	var panel := TallyBoardPanel.new()
	panel._ready()
	panel.profile = p
	assert_eq(panel.earned_count(), 2, "Signed the register, and 10 times")
	panel.free()
