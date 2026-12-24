extends "res://tests/test_case.gd"
## Stage 4 of the fun plan (24 Dec 2026, Orange's pick): drop a hand card
## for Stamina once a pause, Fingertips once a run, steeper Acts II and
## III, "why you fell" on the end screen and the local run log.

const CONFIG := "res://resources/expedition/expedition_config.tres"


func _pool() -> CardPool:
	return CardPool.load_all()


func _runner_at_window(cards: Array[CardDefinition], state: RunState) -> EncounterRunner:
	var r := EncounterRunner.new(state, load("res://resources/encounters/broken_ridge.tres"), CardManager.new(), cards)
	r.start()
	while not r.has_open_window() and r.has_next_beat():
		r.step()
	return r


func test_a_hand_card_drops_for_five_stamina_once_a_pause() -> void:
	var pool := _pool()
	var a := pool.get_card(&"let_go")
	var b := pool.get_card(&"big_push")
	var state := RunState.new()
	var r := _runner_at_window([a, b] as Array[CardDefinition], state)
	assert_true(r.has_open_window(), "a pause opened")
	state.stamina = 50
	state.grip = 5  # Let Go can't be played on 5 Grip: dropping it still works
	assert_true(r.why_not_playable(a) != "", "Let Go isn't playable here")
	assert_eq(r.why_not_drop(a), "")
	assert_eq(r.drop_card(a), "")
	assert_eq(state.stamina, 50 + EncounterRunner.DROP_STAMINA, "+5 Stamina")
	assert_true(r.is_active_used(a) and r.was_dropped(a), "spent for the section")
	assert_true(r.why_not_drop(b).begins_with("You've already dropped"), "one drop a pause")
	assert_eq(r.window.plays, 0, "dropping isn't one of the pause's plays")
	assert_true(r.fork().was_dropped(a), "a fork knows what was dropped")


func test_dropping_needs_room_for_stamina_and_an_unused_pause() -> void:
	var c := _pool().get_card(&"big_push")
	var state := RunState.new()
	var r := _runner_at_window([c] as Array[CardDefinition], state)
	state.stamina = state.max_stamina
	assert_true(r.why_not_drop(c).begins_with("Your Stamina is already full"), "full Stamina")
	state.stamina = state.max_stamina - 2
	assert_eq(r.drop_gain(), 2, "capped at the maximum")
	r.window.acted = true
	assert_true(r.why_not_drop(c).begins_with("This pause's choices"), "used-up pause")


func test_the_first_fall_hangs_on_and_a_major_challenge_must_be_climbed_again() -> void:
	var e := ExpeditionState.create(load(CONFIG), 5)
	var crux := e.map.node(e.map.crux_ids[0])
	# Walk to the stop just below the first major challenge.
	var guard := 0
	while e.current() == null or not crux.id in e.current().next:
		var next := e.reachable()
		var pick: MapNode = next[0]
		for n in next:
			if n.id == crux.id:
				pick = n
		if pick.id == crux.id:
			break
		e.enter(pick.id)
		guard += 1
		assert_true(guard < 40, "found the way")
		if guard >= 40:
			return
	var below := e.current_id
	assert_true(e.fingertips_ready(), "Fingertips ready")
	e.enter(crux.id)
	var fall := EncounterResult.new()
	fall.completed = false
	var s := e.make_run_state()
	s.change_grip(-100)
	e.finish_section(crux, fall, s)
	assert_eq(e.status, ExpeditionState.Status.CLIMBING)
	assert_true(e.fingertips_just_now and e.fingertips_used, "used once")
	assert_eq(e.grip, ExpeditionState.FINGERTIPS_GRIP)
	assert_eq(e.current_id, below, "back below the major challenge")
	assert_true(e.can_enter(crux.id), "and it's the way on again")
	assert_eq(e.streak, 0, "the streak ends")
	assert_true(not e.fingertips_ready(), "not twice")


func test_why_you_fell_names_the_climbs_that_cost_the_most_grip() -> void:
	var e := ExpeditionState.create(load(CONFIG), 7)
	e.fingertips_used = true
	var n := e.reachable()[0]
	e.enter(n.id)
	var miss := EncounterResult.new()
	miss.completed = true
	miss.target_points = 800
	miss.target_score = 500
	miss.slip_grip_lost = 18
	var s := e.make_run_state()
	s.grip = 60
	e.finish_section(n, miss, s)
	var n2 := e.reachable()[0]
	e.enter(n2.id)
	var fall := EncounterResult.new()
	fall.completed = false
	var s2 := e.make_run_state()
	s2.grip = 0
	e.finish_section(n2, fall, s2)
	assert_eq(e.status, ExpeditionState.Status.LOST)
	var worst := e.worst_climbs(3)
	assert_eq(worst.size(), 2)
	assert_eq(int(worst[0].lost), 60, "the fall took the last 60, and comes first")
	assert_eq(int(worst[1].lost), 40)
	var lines := RunEndScreen.why_you_fell(e)
	assert_true("lost 60 Grip" in lines[0] and "the fall" in lines[0], lines[0])
	assert_true("missing the target by 300 points (500 of 800)" in lines[1], lines[1])


func test_later_acts_ask_for_more() -> void:
	var config: ExpeditionConfig = load(CONFIG)
	assert_true(absf(config.acts[1].target_factor - 3.0) < 0.001, "Act II x3.0")
	assert_true(absf(config.acts[2].target_factor - 5.0) < 0.001, "Act III x5.0")


func test_the_run_log_keeps_what_balance_needs() -> void:
	var e := ExpeditionState.create(load(CONFIG), 11)
	e.log_offer(["iron_grip", "grind", "let_go"], "grind")
	var log := RunLog.make(e)
	for key in ["version", "seed", "grade", "kit", "result", "score", "build", "passives", "actives", "climbs", "offers", "fingertips_used"]:
		assert_true(log.has(key), "has %s" % key)
	assert_eq(String(log.offers[0].picked), "grind")
	var path := RunLog.write(e)
	assert_true(path != "" and FileAccess.file_exists(path), "written to %s" % path)
	var back: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert_true(back is Dictionary and int(back.seed) == 11, "reads back")
	DirAccess.remove_absolute(path)



func test_the_streak_stops_growing_at_four_clean_climbs() -> void:
	assert_true(absf(ExpeditionState.streak_multiplier_for(4) - 2.07) < 0.001, "x2.07 at four")
	assert_eq(ExpeditionState.streak_multiplier_for(9), ExpeditionState.streak_multiplier_for(4), "and no higher")
	assert_true(ExpeditionState.streak_multiplier_for(3) < ExpeditionState.streak_multiplier_for(4), "still grows before")
