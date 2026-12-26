extends "res://tests/test_case.gd"
## v0.3's progression: the milestones open gear (not v0.2 cards), the chalk
## line counts metres apart from v0.2's points, the guidebook asks for v0.3
## things, and the end screen shows metres and pitches. Uses test files in
## user://.

const CONFIG := "res://resources/expedition/expedition_config.tres"
const PROFILE := "user://test_v03_progression_profile.json"


func _profile() -> PlayerProfile:
	PlayerProfile.path = PROFILE
	PlayerProfile.delete()
	return PlayerProfile.load_profile()


func _run(won: bool, metres: int = 1200) -> ExpeditionState:
	var e := ExpeditionState.create(load(CONFIG), 7)
	e.begin_pitch_run()
	e.status = ExpeditionState.Status.WON if won else ExpeditionState.Status.LOST
	e.metres = metres
	e.score = metres
	return e


func test_v03_milestones_open_gear_that_exists() -> void:
	var gear_milestones := 0
	for m in Unlocks.milestones():
		assert_true(m.kind != Unlocks.Kind.CARD, "%s opens no v0.2 card in v0.3" % m.id)
		if m.kind == Unlocks.Kind.GEAR:
			gear_milestones += 1
			assert_true(PitchGear.get_gear(StringName(m.reward)) != null, "%s opens real gear (%s)" % [m.id, m.reward])
			assert_true(Unlocks.reward_text(m).ends_with("gear"), "its reward reads as gear: %s" % Unlocks.reward_text(m))
		assert_false(String(m.goal).contains("section") or String(m.goal).contains("points"), "%s speaks of pitches and metres: %s" % [m.id, m.goal])
	assert_eq(gear_milestones, Unlocks.PITCH_GEAR.size(), "every card milestone opens gear")
	assert_true(PitchGear.all().size() - Unlocks.PITCH_GEAR.size() >= 6, "enough gear is open from the start for a storm's three and Prue's two")


func test_locked_gear_follows_the_profile_and_stays_out_of_offers() -> void:
	var p := _profile()
	var locked := Unlocks.locked_gear(p)
	assert_eq(locked.size(), Unlocks.PITCH_GEAR.size(), "a new profile has all six locked")
	p.unlocked.append("summit")
	assert_false(&"tally_stick" in Unlocks.locked_gear(p), "the summit opens the Tally Stick")
	assert_eq(Unlocks.milestone_for_gear(&"tally_stick").id, &"summit")
	ExpeditionState.locked_gear = locked
	var e := _run(false)
	for node in e.map.nodes:
		for g in e.pitch_gear_offer(node):
			assert_false(g in locked, "locked gear isn't offered (%s)" % g)
		for it in e.prue_stock(node):
			if it.kind == "gear":
				assert_false(StringName(it.id) in locked, "Prue doesn't sell locked gear (%s)" % it.id)
	ExpeditionState.locked_gear = []


func test_the_v03_chalk_line_counts_metres_apart_from_points() -> void:
	var p := _profile()
	p.lifetime_score = 500000  # a big v0.2 total
	assert_eq(p.chalk_total(), 0, "v0.3's line starts empty whatever v0.2 scored")
	assert_eq(ChalkLine.steps(), ChalkLine.PITCH_STEPS, "v0.3 uses the metre marks")
	var news := p.record_run(_run(false, 1100), false)
	assert_eq(p.pitch_lifetime_metres, 1100, "a fall's metres go on the line")
	assert_eq(p.lifetime_score, 500000, "and not on v0.2's points")
	assert_eq(p.pitch_best_metres, 1100)
	assert_true(news.any(func(n: Dictionary) -> bool: return n.kind == "chalk" and String(n.text).contains("1,000 m")), "the first mark at 1,000 m is passed")
	assert_true(ChalkLine.next_text(p.chalk_total()).ends_with(" m"), "the next mark reads in metres: %s" % ChalkLine.next_text(p.chalk_total()))
	assert_true(ChalkLine.opened(p, "picture", "rockfall"), "a picture opened on the v0.2 line stays open")
	for st in ChalkLine.PITCH_STEPS:
		if String(st.kind) == "card":
			assert_true(PitchCardLibrary.make(StringName(st.id)) != null, "the chalk line holds back a real v0.3 card (%s)" % st.id)


func test_chalk_line_cards_stay_out_of_v03_offers_until_their_mark() -> void:
	var p := _profile()
	assert_true(&"big_wall" in Unlocks.pitch_locked_cards(p), "Big Wall starts held back")
	p.pitch_lifetime_metres = 1000
	assert_false(&"big_wall" in Unlocks.pitch_locked_cards(p), "and opens at 1,000 m")
	ExpeditionState.locked_cards = [&"big_wall", &"lock_off"]
	var e := _run(false)
	for node in e.map.nodes:
		var offer := e.pitch_card_offer(node, 30)
		assert_false(&"big_wall" in offer or &"lock_off" in offer, "held-back cards aren't offered")
	ExpeditionState.locked_cards = []


func test_the_score_milestone_counts_metres_in_v03() -> void:
	var p := _profile()
	p.best_score = 99999
	assert_false(Unlocks.met(Unlocks.milestone(&"score_goal"), p), "v0.2 points don't meet v0.3's metre goal")
	p.pitch_best_metres = Unlocks.PITCH_SCORE_GOAL
	assert_true(Unlocks.met(Unlocks.milestone(&"score_goal"), p), "%d m in one run does" % Unlocks.PITCH_SCORE_GOAL)


func test_v03_guidebook_asks_for_v03_things() -> void:
	assert_eq(Guidebook.goals(), Guidebook.PITCH_GOALS)
	for g in Guidebook.PITCH_GOALS:
		var text := String(g.goal).to_lower()
		for old in ["target", "stakes", "slip", "multiplier", "sharpen", "drop", "combo"]:
			assert_false(text.contains(old), "%s asks for nothing from v0.2 (%s)" % [g.id, old])
	var e := _run(false)
	assert_false(Guidebook.met(&"clean_act", e), "v0.2's Not a slip can't tick in a v0.3 run")
	var log: Array[Dictionary] = [
		{"completed": true, "grip_before": 60, "grip_after": 60, "overshoot": 2.0, "technical": false},
		{"completed": true, "grip_before": 60, "grip_after": 60, "overshoot": 16.0, "technical": true},
		{"completed": true, "grip_before": 60, "grip_after": 60, "overshoot": 0.0, "technical": false},
	]
	e.climb_log = log
	assert_true(Guidebook.met(&"sent_it", e), "16 m past the top sends it")
	assert_true(Guidebook.met(&"storm_clean", e), "a storm pitch with no Grip lost")
	assert_true(Guidebook.met(&"untouched_3", e), "three clean pitches in a row")
	e.climb_log[1].grip_after = 50
	assert_false(Guidebook.met(&"untouched_3", e), "a hit breaks the three")
	e.best_move = 41.0
	assert_true(Guidebook.met(&"big_move", e), "a 41 m move")
	var rack: Array[StringName] = [&"chalk_bag", &"old_cams", &"crimp_tape", &"jug_gloves", &"ice_axe"]
	e.gear = rack
	assert_true(Guidebook.met(&"full_rack", e), "five gear")


func test_v03_build_goals_read_the_v03_deck() -> void:
	var e := _run(true)
	var deck: Array[String] = PitchCardLibrary.starter_deck(&"")
	deck.append_array(["flash", "quick_feet", "send_it", "clip_in"])
	e.climb_deck = deck
	assert_eq(Guidebook.pitch_leading_build(e), &"hum", "three Hum cards against one Iron Grip")
	assert_true(Guidebook.met(&"build_the_hum", e), "a Hum summit")
	assert_false(Guidebook.met(&"build_iron_grip", e))


func test_a_v02_tick_still_loads_and_counts_once() -> void:
	var p := _profile()
	p.goals_done = ["clean_act", "reach_act_3"]
	p.save()
	var q := PlayerProfile.load_profile()
	assert_true(q.goals_done.has("clean_act"), "a v0.2-only tick isn't dropped on load in v0.3")
	assert_eq(Guidebook.done_count(q), 1, "only the shared goal counts toward v0.3's guidebook")
	PlayerProfile.delete()


func test_tally_board_speaks_metres_in_v03() -> void:
	assert_eq(TallyBoard.text(&"sections_100"), "Topped 100 pitches")
	assert_true(TallyBoard.text(&"chalk_100k").contains(" m "), "the chalk lines read in metres")
	var p := _profile()
	p.pitch_best_metres = TallyBoard.PITCH_BIG_RUN
	assert_true(TallyBoard.met(&"score_50k", p), "a big v0.3 run earns the big run line")


func test_the_end_screen_shows_metres_and_pitches() -> void:
	var e := _run(true, 1905)
	e.best_move = 33.0
	var stats := RunStats.begin(e)
	var screen: RunEndScreen = RunEndScreen.new()
	screen._pitch_lines(e, stats, "Act III, stop 7 of 7")
	var heads: Array = screen.headline.map(func(h: Array) -> String: return String(h[0]))
	assert_true("METRES CLIMBED" in heads and "PITCHES TOPPED" in heads, "headline: %s" % ", ".join(heads))
	for row in screen.stat_rows:
		for old in ["combo", "trigger", "Stamina", "score", "section"]:
			assert_false(String(row[0]).to_lower().contains(old.to_lower()), "no v0.2 row (%s)" % row[0])
	screen.free()
