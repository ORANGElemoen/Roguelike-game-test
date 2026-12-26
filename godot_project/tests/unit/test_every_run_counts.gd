extends "res://tests/test_case.gd"
## Stage 7, every run counts (24 Dec 2026): the chalk line (ChalkLine, the
## lifetime total in PlayerProfile), Mags's guidebook (Guidebook) and the
## pictures and board lines they open. Uses test files in user://.


func _init() -> void:
	v02_only = true  # the v0.2 game's progression; v0.3's is in test_v03_progression.gd

const CONFIG := "res://resources/expedition/expedition_config.tres"
const PROFILE := "user://test_every_run_counts_profile.json"


func _config() -> ExpeditionConfig:
	return load(CONFIG)


func _fresh_profile() -> PlayerProfile:
	PlayerProfile.path = PROFILE
	PlayerProfile.delete()
	return PlayerProfile.current()


func _done() -> void:
	PlayerProfile.delete()
	PlayerProfile.path = PlayerProfile.PATH
	PlayerProfile.reset_cache()


## A finished run on seed [param seed]: a fall in Act I unless [param won].
func _run(score: int, won: bool = false, seed: int = 3, kit: StringName = &"starter") -> ExpeditionState:
	var e := RunSetup.make(_config(), seed, 0, kit)
	e.score = score
	e.status = ExpeditionState.Status.WON if won else ExpeditionState.Status.LOST
	return e


func _line(extra: Dictionary) -> Dictionary:
	var c := {"title": "A climb", "act": 0, "kind": "climb", "grip_before": 80, "grip_after": 70, "slip": 0, "grip_back": 0, "target": 100, "got": 120, "completed": true, "fingertips": false, "drops": 0, "technical": false, "stakes": false, "peak": 1.5}
	c.merge(extra, true)
	return c


func _first(e: ExpeditionState, kind: MapNode.Kind, act: int = -1) -> MapNode:
	for n in e.map.nodes:
		if n.kind == kind and (act < 0 or n.act == act):
			return n
	return null


# ---- The chalk line ----------------------------------------------------------------------

func test_the_marks_rise_and_spread_over_about_forty_runs() -> void:
	var steps := ChalkLine.STEPS
	assert_true(steps.size() >= 10 and steps.size() <= 15, "10 to 15 marks (%d)" % steps.size())
	var last := 0
	for s in steps:
		assert_true(int(s.at) > last, "the marks rise (%d)" % int(s.at))
		last = int(s.at)
	# A new player scores about 7,000 a run; a decent one about 25,000.
	assert_true(int(steps[0].at) <= 3 * 7000, "the first mark within three runs of a new player")
	assert_true(int(steps[0].at) > 7000, "but not on the very first run of one")
	var runs_to_last := float(last) / 25000.0
	assert_true(runs_to_last >= 35.0 and runs_to_last <= 45.0, "the last mark after about 40 decent runs (%.1f)" % runs_to_last)
	# Each gap is at least as long as the one before, so no mark is a cheap pop.
	for i in range(2, steps.size()):
		assert_true(int(steps[i].at) - int(steps[i - 1].at) >= int(steps[i - 1].at) - int(steps[i - 2].at), "gap %d doesn't shrink" % i)


func test_every_mark_opens_something_real() -> void:
	var pool := CardPool.load_all()
	var kits := []
	for k in Unlocks.KITS:
		var d := PlayerDeck.from_preset(Unlocks.kit_preset(k))
		for c in d.owned:
			kits.append(c.id)
	var milestone_cards := []
	for m in Unlocks.MILESTONES:
		milestone_cards.append_array(Unlocks.cards_of(m))
	for s in ChalkLine.STEPS:
		assert_true(ChalkLine.reward_text(s) != "", "%s has words" % s.id)
		match String(s.kind):
			"card":
				assert_true(pool.get_card(StringName(s.id)) != null, "%s is a card" % s.id)
				assert_false(kits.has(StringName(s.id)), "%s isn't in a starting kit" % s.id)
				assert_false(milestone_cards.has(StringName(s.id)), "%s isn't a milestone's card" % s.id)
				assert_eq(CardBuilds.build_of(pool.get_card(StringName(s.id))), &"", "%s isn't a build card" % s.id)
			"picture":
				var i := ProfileLook.avatar_index(String(s.id))
				assert_true(i >= ProfileLook.OPEN_AVATARS, "%s is one of the locked pictures" % s.id)
				assert_true(ProfileLook.texture(i) != null, "%s has art" % s.id)
			"board":
				assert_false(TallyBoard.line(StringName(s.id)).is_empty(), "%s is a tally board line" % s.id)
				assert_eq(ChalkLine.board_at(StringName(s.id)), int(s.at))
			_:
				fail("%s: unknown kind %s" % [s.id, s.kind])
	# Every locked picture opens on the line.
	for i in range(ProfileLook.OPEN_AVATARS, ProfileLook.AVATARS.size()):
		assert_true(ChalkLine.picture_at(String(ProfileLook.AVATARS[i].id)) > 0, "%s opens on the chalk line" % ProfileLook.AVATARS[i].id)


func test_reached_next_and_segment() -> void:
	var first := int(ChalkLine.STEPS[0].at)
	var second := int(ChalkLine.STEPS[1].at)
	assert_eq(ChalkLine.reached(0), 0)
	assert_eq(ChalkLine.reached(first - 1), 0)
	assert_eq(ChalkLine.reached(first), 1, "a mark is reached on the number")
	assert_eq(ChalkLine.next_step(0).id, ChalkLine.STEPS[0].id)
	assert_eq(ChalkLine.segment(first + 10), [first, second])
	assert_eq(ChalkLine.segment(0), [0, first])
	assert_true(is_equal_approx(ChalkLine.fraction(first / 2), 0.5), "halfway to the first mark")
	assert_true(is_equal_approx(ChalkLine.fraction(first), 0.0), "a new segment starts empty")
	var end := int(ChalkLine.STEPS[ChalkLine.STEPS.size() - 1].at)
	assert_true(ChalkLine.next_step(end).is_empty(), "nothing after the last mark")
	assert_true(is_equal_approx(ChalkLine.fraction(end * 2), 1.0), "the bar stays full after the end")
	assert_true(ChalkLine.next_text(0).contains("Bold Line"), ChalkLine.next_text(0))
	assert_eq(ChalkLine.passed(0, second).size(), 2, "one run can pass two marks")
	assert_eq(ChalkLine.passed(first, first + 1).size(), 0, "a mark already passed isn't passed again")


func test_every_finished_run_adds_its_score_falls_too() -> void:
	var p := _fresh_profile()
	assert_eq(p.lifetime_score, 0)
	var news := p.record_run(_run(7000))
	assert_eq(p.lifetime_score, 7000, "a fall's score goes on the line")
	assert_eq(p.last_chalk_before, 0)
	assert_false(news.any(func(u: Dictionary) -> bool: return u.kind == "chalk"), "no mark yet")
	news = p.record_run(_run(9000, true))
	assert_eq(p.lifetime_score, 16000, "and a summit's")
	assert_eq(p.last_chalk_before, 7000)
	var chalk := news.filter(func(u: Dictionary) -> bool: return u.kind == "chalk")
	assert_eq(chalk.size(), 1, "the second run passes the first mark")
	assert_eq(int(chalk[0].id), 0)
	assert_true(String(chalk[0].text).contains("Bold Line"), chalk[0].text)
	# A run still being climbed adds nothing.
	var climbing := RunSetup.make(_config(), 3)
	climbing.score = 5000
	p.record_run(climbing)
	assert_eq(p.lifetime_score, 16000, "only finished runs count")
	PlayerProfile.reset_cache()
	assert_eq(PlayerProfile.current().lifetime_score, 16000, "saved")
	_done()


func test_profiles_from_before_start_from_their_best_score() -> void:
	var p := PlayerProfile.new()
	p.from_dict({"runs_finished": 12, "best_score": 34500})
	assert_eq(p.lifetime_score, 34500, "best score, as nothing added runs up before")
	assert_eq(ChalkLine.reached(p.lifetime_score), 1, "so the first mark is open at once")
	var q := PlayerProfile.new()
	q.from_dict({"best_score": 34500, "lifetime_score": 90000, "goals_done": ["technical", "no_such_goal", "technical"]})
	assert_eq(q.lifetime_score, 90000, "a saved total is kept")
	assert_eq(q.goals_done, ["technical"] as Array[String], "goals load once, unknown ones dropped")
	var round := PlayerProfile.new()
	round.from_dict(q.to_dict())
	assert_eq(round.lifetime_score, 90000)
	assert_eq(round.goals_done, q.goals_done)


func test_chalk_line_cards_are_held_back_until_their_mark() -> void:
	var p := PlayerProfile.new()
	var full := CardPool.load_all()
	for id in ChalkLine.cards():
		assert_true(Unlocks.lockable_cards().has(id), "%s starts locked" % id)
		assert_true(Unlocks.locked_cards(p).has(id), "%s is locked on a new profile" % id)
	p.lifetime_score = int(ChalkLine.STEPS[0].at)
	assert_false(Unlocks.locked_cards(p).has(&"bold_line"), "Bold Line opens at its mark")
	assert_true(Unlocks.locked_cards(p).has(&"big_reach"), "Big Reach waits for its own")
	var pool := Unlocks.filter_pool(full, p)
	assert_true(pool.cards.any(func(c: CardDefinition) -> bool: return c.id == &"bold_line"), "and joins rewards and traders")
	assert_false(pool.cards.any(func(c: CardDefinition) -> bool: return c.id == &"big_reach"))
	assert_true(pool.get_card(&"big_reach") != null, "a locked card is still found by id")


func test_pictures_open_on_the_line() -> void:
	var p := PlayerProfile.new()
	for i in ProfileLook.OPEN_AVATARS:
		assert_true(ProfileLook.avatar_open(i, p), "%s is open from the start" % ProfileLook.AVATARS[i].id)
		assert_true(ProfileLook.avatar_open(i, null))
	var rock := ProfileLook.avatar_index("rockfall")
	assert_false(ProfileLook.avatar_open(rock, p), "Rockfall starts locked")
	assert_false(ProfileLook.avatar_open(rock, null))
	p.lifetime_score = ChalkLine.picture_at("rockfall")
	assert_true(ProfileLook.avatar_open(rock, p), "and opens at its mark")
	assert_false(ProfileLook.avatar_open(ProfileLook.avatar_index("thin_air"), p))


func test_board_lines_on_the_line_and_for_the_guidebook() -> void:
	var p := PlayerProfile.new()
	assert_false(TallyBoard.met(&"chalk_100k", p))
	p.lifetime_score = 100000
	assert_true(TallyBoard.met(&"chalk_100k", p), "100,000 on the line")
	assert_false(TallyBoard.met(&"chalk_500k", p))
	var fresh := TallyBoard.update(p)
	assert_true(fresh.has("chalk_100k") and p.board_new.has("chalk_100k"), "chalked on the next morning")
	assert_false(TallyBoard.met(&"guidebook_all", p))
	for g in Guidebook.GOALS:
		p.goals_done.append(String(g.id))
	assert_true(TallyBoard.met(&"guidebook_all", p), "every goal ticked")


# ---- Mags's guidebook --------------------------------------------------------------------

func test_the_guidebook_has_fifteen_to_twenty_goals_with_words() -> void:
	var n := Guidebook.GOALS.size()
	assert_true(n >= 15 and n <= 20, "15 to 20 goals (%d)" % n)
	var ids := {}
	for g in Guidebook.GOALS:
		assert_false(ids.has(g.id), "%s is listed once" % g.id)
		ids[g.id] = true
		for key in ["title", "goal", "who", "tick"]:
			assert_true(String(g.get(key, "")) != "", "%s has a %s" % [g.id, key])
	for id in Guidebook.BUILD_GOALS:
		assert_true(CardBuilds.BUILDS.has(Guidebook.BUILD_GOALS[id]), "%s names a build" % id)
	for id in Guidebook.KIT_GOALS:
		assert_true(Unlocks.KITS.has(Guidebook.KIT_GOALS[id]), "%s names a kit" % id)
	assert_eq(Guidebook.BUILD_GOALS.size(), CardBuilds.BUILDS.size(), "a goal for every build")


func test_raising_the_stakes_and_meeting_them() -> void:
	var e := _run(1000)
	e.climb_log = [_line({"stakes": true, "got": 90})]
	assert_false(Guidebook.met(&"stakes_won", e), "raised but missed")
	e.climb_log = [_line({"got": 200})]
	assert_false(Guidebook.met(&"stakes_won", e), "met but not raised")
	e.climb_log = [_line({"stakes": true, "got": 130})]
	assert_true(Guidebook.met(&"stakes_won", e), "raised and met")
	e.climb_log = [_line({"stakes": true, "got": 130, "completed": false})]
	assert_false(Guidebook.met(&"stakes_won", e), "a fall doesn't count")


func test_meeting_a_technical_climbs_target() -> void:
	var e := _run(1000)
	e.climb_log = [_line({"got": 500})]
	assert_false(Guidebook.met(&"technical", e), "an ordinary climb")
	e.climb_log = [_line({"technical": true, "got": 99})]
	assert_false(Guidebook.met(&"technical", e), "missed")
	e.climb_log = [_line({"technical": true, "got": 100})]
	assert_true(Guidebook.met(&"technical", e), "met on the number")


func test_a_clean_act() -> void:
	var e := _run(1000)
	e.climb_log = [_line({}), _line({}), _line({"kind": "crux", "target": 0, "got": 0})]
	assert_true(Guidebook.met(&"clean_act", e), "every climb clean and the major challenge climbed")
	assert_true(Guidebook.clean_act(e, 0))
	e.climb_log = [_line({}), _line({"slip": 8}), _line({"kind": "crux", "target": 0})]
	assert_false(Guidebook.met(&"clean_act", e), "a slip spoils it")
	e.climb_log = [_line({}), _line({"got": 50}), _line({"kind": "crux", "target": 0})]
	assert_false(Guidebook.met(&"clean_act", e), "so does a missed target")
	e.climb_log = [_line({}), _line({})]
	assert_false(Guidebook.met(&"clean_act", e), "the act must be cleared")
	e.climb_log = [_line({"fingertips": true, "completed": false}), _line({"act": 1}), _line({"act": 1, "kind": "crux", "target": 0})]
	assert_true(Guidebook.met(&"clean_act", e), "Act II clean after a bad Act I")
	assert_false(Guidebook.clean_act(e, 0))


func test_drops_streaks_and_prue() -> void:
	var e := _run(1000)
	e.climb_log = [_line({"drops": 4}), _line({"drops": 5})]
	assert_false(Guidebook.met(&"drop_10", e), "nine drops")
	assert_eq(Guidebook.run_progress(&"drop_10", e), "9 of 10 this run")
	e.climb_log.append(_line({"drops": 1}))
	assert_true(Guidebook.met(&"drop_10", e), "ten drops over the run")
	e.best_streak = 5
	assert_false(Guidebook.met(&"streak_6", e))
	e.best_streak = 6
	assert_true(Guidebook.met(&"streak_6", e), "six clean in a row")
	e.cards_removed = 1
	assert_false(Guidebook.met(&"prue_takes_2", e))
	e.cards_removed = 2
	assert_true(Guidebook.met(&"prue_takes_2", e), "Prue took two")
	assert_eq(Guidebook.run_progress(&"technical", e), "", "yes-or-no goals have no count")


func test_prue_sharpening_three_cards_is_counted() -> void:
	var e := _run(1000)
	e.status = ExpeditionState.Status.CLIMBING
	var pool := CardPool.load_all()
	e.deck.add_supplies(1000)
	for i in 3:
		var stock := TraderStock.make(e.deck, pool, 40 + i)
		var card: CardDefinition = null
		for c in e.deck.owned:
			if stock.why_not_sharpen_card(e, c) == "":
				card = c
				break
		assert_true(card != null, "a card to sharpen")
		assert_eq(stock.sharpen_card(e, card), "", "sharpened")
	assert_eq(e.cards_sharpened, 3, "counted on the run")
	assert_true(Guidebook.met(&"sharpen_3", e), "three in one run")
	var saved := RunSave.to_dict(e, null)
	assert_eq(int(saved.fields.get("cards_sharpened", -1)), 3, "the count is saved with the run")


func test_reaching_act_three_and_three_events() -> void:
	var e := _run(1000)
	assert_false(Guidebook.met(&"reach_act_3", e))
	e.visited.append(_first(e, MapNode.Kind.CLIMB, 2).id)
	assert_true(Guidebook.met(&"reach_act_3", e), "a stop in Act III")
	var events := e.map.nodes.filter(func(n: MapNode) -> bool: return n.kind == MapNode.Kind.EVENT)
	assert_true(events.size() >= 3, "the test mountain has three events")
	for i in 2:
		e.visited.append(events[i].id)
	assert_false(Guidebook.met(&"events_3", e))
	e.visited.append(events[2].id)
	assert_true(Guidebook.met(&"events_3", e), "three ? stops")


func test_a_climb_at_x5() -> void:
	var e := _run(1000)
	e.climb_log = [_line({"peak": 4.9})]
	assert_false(Guidebook.met(&"x5", e))
	e.climb_log = [_line({"peak": 5.2, "completed": false})]
	assert_false(Guidebook.met(&"x5", e), "the climb must be finished")
	e.climb_log = [_line({"peak": 5.0})]
	assert_true(Guidebook.met(&"x5", e), "x5 on the number")


func test_summit_goals() -> void:
	var e := _run(30000, true)
	e.climb_log = [_line({})]
	var camp := _first(e, MapNode.Kind.REST_CAMP)
	assert_true(Guidebook.met(&"no_camp", e), "a summit with no rest camp")
	e.visited.append(camp.id)
	assert_false(Guidebook.met(&"no_camp", e), "a camp spoils it")
	assert_false(Guidebook.met(&"fingertips_summit", e))
	e.climb_log.append(_line({"fingertips": true, "completed": false}))
	assert_true(Guidebook.met(&"fingertips_summit", e), "caught by Fingertips and still summited")
	var fall := _run(30000)
	fall.climb_log = [_line({"fingertips": true, "completed": false})]
	assert_false(Guidebook.met(&"fingertips_summit", fall), "a fall doesn't count")
	assert_false(Guidebook.met(&"no_camp", fall))


func test_build_and_kit_summits() -> void:
	var pool := CardPool.load_all()
	var e := _run(30000, true)
	assert_false(Guidebook.met(&"build_iron_grip", e), "the starter leans nowhere")
	e.deck.owned.append(pool.get_card(&"iron_grip"))
	e.deck.owned.append(pool.get_card(&"white_knuckles"))
	assert_true(Guidebook.met(&"build_iron_grip", e), "Iron Grip leads")
	assert_false(Guidebook.met(&"build_long_haul", e))
	e.status = ExpeditionState.Status.LOST
	assert_false(Guidebook.met(&"build_iron_grip", e), "it needs the summit")
	var a := _run(30000, true, 3, &"alpinist")
	assert_true(Guidebook.met(&"kit_alpinist", a), "a summit with the Alpinist")
	assert_false(Guidebook.met(&"kit_big_wall", a))
	assert_false(Guidebook.met(&"kit_alpinist", _run(30000, false, 3, &"alpinist")), "not a fall")


func test_a_goal_is_ticked_once_and_saved() -> void:
	var p := _fresh_profile()
	var e := _run(2000)
	e.best_streak = 6
	var news := p.record_run(e)
	var goals := news.filter(func(u: Dictionary) -> bool: return u.kind == "goal")
	assert_eq(goals.size(), 1, "one goal this run")
	assert_eq(goals[0].id, &"streak_6")
	assert_true(String(goals[0].text).contains("Kasia"), "with its writer's line")
	assert_true(p.goals_done.has("streak_6"))
	var again := _run(2000)
	again.best_streak = 7
	news = p.record_run(again)
	assert_false(news.any(func(u: Dictionary) -> bool: return u.kind == "goal"), "ticked only once")
	PlayerProfile.reset_cache()
	assert_true(PlayerProfile.current().goals_done.has("streak_6"), "saved")
	_done()


func test_the_climb_log_keeps_what_the_guidebook_reads() -> void:
	var e := RunSetup.make(_config(), 3)
	var node := _first(e, MapNode.Kind.TECHNICAL)
	if node == null:
		node = _first(e, MapNode.Kind.CLIMB)
	var r := EncounterResult.new()
	r.completed = true
	r.target_points = 100
	r.target_score = 150
	r.target_met = true
	r.stakes_raised = true
	r.peak_multiplier = 3.456
	var rs := e.make_run_state()
	e.finish_section(node, r, rs)
	var c: Dictionary = e.climb_log[e.climb_log.size() - 1]
	assert_eq(bool(c.technical), node.kind == MapNode.Kind.TECHNICAL)
	assert_true(bool(c.stakes), "stakes kept")
	assert_true(is_equal_approx(float(c.peak), 3.46), "peak kept: %s" % c.peak)
