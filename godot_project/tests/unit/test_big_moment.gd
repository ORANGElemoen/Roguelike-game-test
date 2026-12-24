extends "res://tests/test_case.gd"
## Stage 6, the big moment (24 Dec 2026): passive cards nudge the score with
## chips in left-to-right order, the multiplier's rises ring a semitone
## higher each, and twice the target is SMASHED, once a climb.

const T := ClimbEvent.Type
const CONFIG := "res://resources/expedition/expedition_config.tres"
const FLOW_STATE := "res://resources/cards/flow_state.tres"


func _add_points(v: int) -> CardEffect:
	var e := AddPendingPointsEffect.new(); e.amount = v; return e


func _mult_points(v: float) -> CardEffect:
	var e := MultiplyPendingPointsEffect.new(); e.factor = v; return e


func _add_mult(v: float) -> CardEffect:
	var e := AddScoreMultiplierEffect.new(); e.amount = v; return e


func _mult_mult(v: float) -> CardEffect:
	var e := MultiplyScoreMultiplierEffect.new(); e.factor = v; return e


func _run(cards: Array, route: RouteDefinition) -> EncounterRunner:
	var m := CardManager.new()
	for c in cards:
		m.add_card(c)
	var runner := EncounterRunner.new(RunState.new(), route, m)
	runner.run_to_end()
	return runner


func _one_move() -> RouteDefinition:
	return make_route([make_beat("a", 10, 5, 20)] as Array[BeatDefinition], 0)


# ---- Passive nudges ----------------------------------------------------------------------

func test_nudges_come_left_to_right_with_the_right_amounts() -> void:
	var add := make_card(&"add_points", T.MOVEMENT_SUCCEEDED, [_add_points(15)] as Array[CardEffect])
	var dbl := make_card(&"double_points", T.MOVEMENT_SUCCEEDED, [_mult_points(2.0)] as Array[CardEffect])
	var plus := make_card(&"plus_half", T.MOVEMENT_SUCCEEDED, [_add_mult(0.5)] as Array[CardEffect])
	var times := make_card(&"times_two", T.MOVEMENT_SUCCEEDED, [_mult_mult(2.0)] as Array[CardEffect])
	var r := _run([add, dbl, plus, times], _one_move()).resolutions[0]
	assert_eq(r.points_awarded, 210, "(20 + 15) x 2 = 70 points, x (1 + 0.5) x 2 = x3")
	var plan := ExpeditionHUD.nudge_plan(r.triggers, 0.2)
	assert_eq(plan.size(), 4)
	var ids: Array = []
	var places: Array = []
	var texts: Array = []
	for i in plan.size():
		var step: Dictionary = plan[i]
		ids.append((step.record as TriggerRecord).card_id)
		places.append((step.record as TriggerRecord).card_index)
		assert_eq(int(step.order), i)
		assert_eq(float(step.delay), 0.2 * i, "each card a beat after the one to its left")
		assert_eq((step.chips as Array).size(), 1, "one chip for %s" % ids[i])
		texts.append(String(step.chips[0].text))
	assert_eq(ids, [&"add_points", &"double_points", &"plus_half", &"times_two"])
	assert_eq(places, [0, 1, 2, 3])
	assert_eq(texts, ["+15", "x2", "+0.5 mult", "x2 mult"])
	assert_eq(float(plan[0].chips[0].amount), 15.0)
	assert_eq(String(plan[1].chips[0].op), "x")
	assert_eq(float(plan[2].chips[0].amount), 0.5)
	assert_eq(StringName(plan[3].chips[0].kind), &"mult")


func test_reordering_changes_the_nudges_too() -> void:
	var add := make_card(&"add_points", T.MOVEMENT_SUCCEEDED, [_add_points(15)] as Array[CardEffect])
	var dbl := make_card(&"double_points", T.MOVEMENT_SUCCEEDED, [_mult_points(2.0)] as Array[CardEffect])
	var nudges := ScoreNudge.in_order(_run([dbl, add], _one_move()).resolutions[0].triggers)
	assert_eq(nudges.size(), 2)
	assert_eq(nudges[0].card_id, &"double_points")
	assert_eq(String(nudges[0].text), "x2", "20 doubled first")
	assert_eq(nudges[1].card_id, &"add_points")
	assert_eq(String(nudges[1].text), "+15")
	assert_eq(int(nudges[1].order), 1)


func test_a_card_twice_nudges_each_copy_and_momentum_makes_no_chip() -> void:
	var add := make_card(&"add_points", T.MOVEMENT_SUCCEEDED, [_add_points(10)] as Array[CardEffect])
	var flow: CardDefinition = load(FLOW_STATE)
	var runner := _run([add, flow, add], difficult_route(3))
	var plan := ExpeditionHUD.nudge_plan(runner.resolutions[2].triggers)
	var adds := plan.filter(func(s: Dictionary) -> bool: return (s.record as TriggerRecord).card_id == &"add_points")
	assert_eq(adds.size(), 2)
	assert_eq((adds[0].record as TriggerRecord).card_index, 0, "the left copy")
	assert_eq((adds[1].record as TriggerRecord).card_index, 2, "the right copy")
	for s in plan:
		if (s.record as TriggerRecord).card_id == flow.id:
			assert_true((s.chips as Array).is_empty(), "Momentum is not score: Flow State flashes but lifts no chip")


func test_a_points_card_with_nothing_to_double_says_plus() -> void:
	var n := ScoreNudge.of_effect(_mult_points(2.0), 0, 0, 1.0, 1.0)
	assert_true(n.is_empty(), "nothing changed, no chip")
	var minus := ScoreNudge.of_effect(_add_points(-5), 20, 15, 1.0, 1.0)
	assert_eq(String(minus[0].text), "-5")


func test_skipping_has_no_chips_and_faster_speeds_close_the_gap() -> void:
	assert_eq(ExpeditionHUD.nudge_gap(1.0), 0.2)
	assert_eq(ExpeditionHUD.nudge_gap(2.0), 0.1)
	assert_eq(ExpeditionHUD.nudge_gap(4.0), 0.05)
	assert_eq(ExpeditionHUD.nudge_gap(10.0), 0.05)
	assert_true(10.0 >= ExpeditionHUD.NUDGE_SKIP_SPEED, "skipping (F) is past the chips' cut-off")
	assert_true(4.0 < ExpeditionHUD.NUDGE_SKIP_SPEED, "x4 still shows them")


# ---- The rising note -----------------------------------------------------------------------

func test_each_rise_is_a_semitone_higher_and_a_break_starts_again() -> void:
	var s := MultiplierSteps.new()
	s.reset(1.0)
	assert_eq(s.observe(1.0), 0, "no change, no note")
	assert_eq(s.observe(1.5), 1)
	assert_eq(s.observe(1.5), 0, "the same value again is no step")
	assert_eq(s.observe(2.0), 2)
	assert_eq(s.observe(3.0), 3)
	assert_eq(MultiplierSteps.pitch_for(1), 1.0)
	assert_eq(MultiplierSteps.pitch_for(2), pow(2.0, 1.0 / 12.0), "one semitone up")
	assert_eq(MultiplierSteps.pitch_for(3), pow(2.0, 2.0 / 12.0), "two semitones up")
	assert_eq(s.observe(1.0), 0, "the slip breaks the streak: no note")
	assert_eq(s.step, 0, "and the count starts again")
	assert_eq(s.observe(1.5), 1, "back to the first note")


func test_a_new_climb_starts_the_note_again_from_its_streak() -> void:
	var s := MultiplierSteps.new()
	s.observe(1.5)
	s.observe(2.0)
	s.reset(1.44)  # the next climb starts on a streak of two
	assert_eq(s.step, 0)
	assert_eq(s.observe(1.44), 0, "the streak's starting multiplier is not a rise")
	assert_eq(s.observe(1.94), 1)


func test_the_note_tops_out_an_octave_up() -> void:
	assert_eq(MultiplierSteps.pitch_for(MultiplierSteps.MAX_STEP + 1), 2.0)
	assert_eq(MultiplierSteps.pitch_for(40), 2.0, "held at the top")
	assert_eq(MultiplierSteps.pitch_for(0), 1.0)


func test_the_combo_display_resets_its_steps_on_a_new_climb() -> void:
	var c := ComboDisplay.new()
	c.steps.observe(2.0)
	c.steps.observe(3.0)
	c.set_values(0, 1.2, 0, false)  # a new climb's first values come without animation
	assert_eq(c.steps.step, 0)
	assert_eq(c.steps.observe(1.7), 1)
	c.free()


# ---- SMASHED ------------------------------------------------------------------------------

func test_smashed_fires_once_at_twice_the_target_and_not_below() -> void:
	assert_eq(TopHud.crossed_levels(0, 499, 500), [] as Array[int])
	assert_eq(TopHud.crossed_levels(0, 600, 500), [1] as Array[int])
	assert_eq(TopHud.crossed_levels(600, 999, 500), [2] as Array[int], "a quarter past is on fire, not smashed")
	assert_eq(TopHud.crossed_levels(990, 999, 500), [] as Array[int], "just below twice: nothing")
	assert_eq(TopHud.crossed_levels(999, 1000, 500), [3] as Array[int], "twice the target: SMASHED")
	assert_eq(TopHud.crossed_levels(1000, 1600, 500), [] as Array[int], "already past it: never again")
	assert_eq(TopHud.crossed_levels(400, 1200, 500), [1, 3] as Array[int], "one big step: SMASHED stands for on fire")
	assert_eq(TopHud.crossed_levels(0, 5000, 0), [] as Array[int], "no target, no moment")
	assert_false(EncounterRunner.is_smashed(500, 999))
	assert_true(EncounterRunner.is_smashed(500, 1000))
	assert_false(EncounterRunner.is_smashed(0, 1000))


func test_the_result_and_the_logs_know_a_smashed_climb() -> void:
	var route: RouteDefinition = load("res://resources/encounters/broken_ridge.tres")
	var low := EncounterRunner.new(RunState.new(), route, CardManager.new(), [] as Array[CardDefinition])
	low.target_points = 10
	var got := low.run_to_end()
	assert_true(got.completed)
	assert_true(got.smashed, "%d points against a target of 10" % got.target_score)
	var high := EncounterRunner.new(RunState.new(), route, CardManager.new(), [] as Array[CardDefinition])
	high.target_points = maxi(got.target_score, 20)
	var met := high.run_to_end()
	assert_true(met.target_met and not met.smashed, "met but not doubled")
	var none := EncounterRunner.new(RunState.new(), route, CardManager.new(), [] as Array[CardDefinition])
	assert_false(none.run_to_end().smashed, "no target, never smashed")

	var e := RunSetup.make(load(CONFIG), 3)
	var node: MapNode = null
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.CLIMB:
			node = n
			break
	e.finish_section(node, got, e.make_run_state())
	assert_true(bool(e.climb_log[e.climb_log.size() - 1].smashed), "the climb log keeps it")
	var stats := RunStats.new()
	stats.record_section(e, node, got)
	stats.record_section(e, node, met)
	assert_eq(stats.smashed_count(), 1)
	assert_eq(RunStats.from_dict(stats.to_dict()).smashed_count(), 1, "kept through Save and quit")
	stats.sections.append({"title": "old", "act": 0, "kind": 0, "moves": 1, "score": 1, "completed": true, "peak_multiplier": 1.0, "triggers": 0})
	assert_eq(stats.smashed_count(), 1, "a section saved before Stage 6 counts as not smashed")
	assert_eq(RunEndScreen._cleared_text(stats), "3 of 3  ·  1 smashed")
