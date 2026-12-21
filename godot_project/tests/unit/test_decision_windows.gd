extends "res://tests/test_case.gd"
## Decision windows, active cards and the safer route (decisions 8, 9, 13, 22-24, 29).

const ROUTE := "res://resources/encounters/broken_ridge.tres"
const CALCULATED_RISK := "res://resources/cards/active/calculated_risk.tres"
const ADRENALINE_RUSH := "res://resources/cards/active/adrenaline_rush.tres"
const LAST_PUSH := "res://resources/cards/active/last_push.tres"
const W := DecisionWindow.Kind
const O := BeatResolution.Outcome


func _runner(state: RunState = null, passives: Array = []) -> EncounterRunner:
	var actives: Array[CardDefinition] = [load(CALCULATED_RISK), load(ADRENALINE_RUSH), load(LAST_PUSH)]
	var m := CardManager.new()
	for c in passives:
		m.add_card(c)
	var runner := EncounterRunner.new(state if state else RunState.new(), load(ROUTE), m, actives)
	runner.start()
	return runner


func _card(path: String) -> CardDefinition:
	return load(path) as CardDefinition


## Advance until the next window opens (or the encounter ends).
func _step_to_window(runner: EncounterRunner) -> void:
	runner.step()
	while not runner.has_open_window() and runner.has_next_beat():
		runner.step()


func test_active_cards_load() -> void:
	for p in [CALCULATED_RISK, ADRENALINE_RUSH, LAST_PUSH]:
		var c := _card(p)
		assert_true(c != null and c.is_active(), p)
		assert_false(c.play_effects.is_empty(), p)


func test_windows_open_before_climb_at_hazard_and_after_rest() -> void:
	var r := _runner()
	assert_eq(r.window.kind, W.BEFORE_CLIMB)
	_step_to_window(r)  # Easy Ascent, Long Reach → hazard window before Loose Rock
	assert_eq(r.window.kind, W.HAZARD)
	assert_eq(r.window.next_beat_index, 2)
	_step_to_window(r)  # Loose Rock, Resting Ledge → rest window before Final Ascent
	assert_eq(r.window.kind, W.REST)
	assert_eq(r.window.next_beat_index, 4)


func test_ignoring_windows_gives_the_old_result() -> void:
	var state := RunState.new()
	var r := _runner(state)
	r.run_to_end()
	assert_eq(state.score, 310)


func test_calculated_risk_at_hazard_cancels_it_and_costs_momentum() -> void:
	var state := RunState.new()
	var r := _runner(state)
	_step_to_window(r)
	var momentum_before := state.momentum
	assert_eq(r.play_active(_card(CALCULATED_RISK)), "")
	assert_eq(state.momentum, momentum_before - 10)
	var loose := r.step()
	assert_eq(loose.outcome, O.PERFECT)
	assert_true(loose.hazard_avoided)


func test_cannot_afford_card_before_climb() -> void:
	var r := _runner()
	var why := r.play_active(_card(CALCULATED_RISK))
	assert_true(why.contains("Momentum"), why)
	assert_false(r.window.acted)


func test_two_cards_per_window_and_once_per_section() -> void:
	var state := RunState.new()
	var r := _runner(state)
	assert_eq(r.play_active(_card(ADRENALINE_RUSH)), "")
	assert_eq(state.momentum, 20)
	assert_eq(state.stamina, 85)
	assert_false(r.window.acted, "one play left")
	assert_eq(r.window.plays_left(), 1)
	assert_eq(r.play_active(_card(CALCULATED_RISK)), "", "the second card in the same window")
	assert_true(r.window.acted)
	assert_true(r.play_active(_card(LAST_PUSH)).contains("2 cards"))
	assert_false(r.take_safer_route())
	_step_to_window(r)
	assert_true(r.play_active(_card(ADRENALINE_RUSH)).contains("already used"))


func test_card_window_restrictions() -> void:
	var state := RunState.new()
	state.change_momentum(50)
	var r := _runner(state)
	assert_true(r.play_active(_card(LAST_PUSH)).contains("can't be played here"))


func test_last_push_doubles_the_next_movement() -> void:
	var state := RunState.new()
	state.change_momentum(20)  # no passive cards here, so start with enough
	var r := _runner(state)
	_step_to_window(r)  # hazard window
	_step_to_window(r)  # rest window before Final Ascent
	assert_eq(r.play_active(_card(LAST_PUSH)), "")
	var final := r.step()
	assert_eq(final.points_awarded, 150, "75 points x2")
	assert_true(final.reason.contains("Boosted"))


func test_safer_route_avoids_damage_scores_half_and_keeps_chain() -> void:
	var state := RunState.new()
	var r := _runner(state)
	_step_to_window(r)
	assert_eq(state.consecutive_successes, 2)
	var grip_before := state.grip
	var momentum_before := state.momentum
	assert_true(r.take_safer_route())
	assert_false(r.take_safer_route(), "only one action per window")
	var loose := r.step()
	assert_eq(loose.outcome, O.SAFE)
	assert_eq(state.grip, grip_before - 5, "only the normal Grip cost")
	assert_eq(loose.points_awarded, 5, "half of 10")
	assert_eq(state.momentum, momentum_before)
	assert_eq(state.consecutive_successes, 2, "chain kept")
	assert_true(ClimbEvent.Type.SAFER_ROUTE_TAKEN in event_types(loose.events))


func test_safer_route_only_at_hazards() -> void:
	var r := _runner()
	assert_false(r.take_safer_route())


func test_passive_cards_react_to_an_active_play_left_to_right() -> void:
	var first := make_card(&"first", ClimbEvent.Type.ACTIVE_CARD_PLAYED, [_stamina(5)] as Array[CardEffect])
	var second := make_card(&"second", ClimbEvent.Type.ACTIVE_CARD_PLAYED, [_stamina(5)] as Array[CardEffect])
	var state := RunState.new()
	var r := _runner(state, [first, second])
	r.play_active(_card(ADRENALINE_RUSH))  # -15 Stamina, then +5 +5
	assert_eq(state.stamina, 95)
	var expected: Array[StringName] = [&"adrenaline_rush", &"first", &"second"]
	assert_eq(r.trigger_log.card_ids_in_order(), expected)
	assert_true(r.trigger_log.records[0].effect_text.contains("paid 15 Stamina"))


func test_safer_route_after_one_card_ends_the_window() -> void:
	var state := RunState.new()
	state.change_momentum(30)
	var r := _runner(state)
	_step_to_window(r)  # hazard window
	assert_eq(r.play_active(_card(ADRENALINE_RUSH)), "")
	assert_true(r.take_safer_route())
	assert_true(r.window.acted)
	assert_true(r.play_active(_card(LAST_PUSH)).contains("safer route"))


func test_at_most_a_hand_of_active_cards() -> void:
	var six: Array[CardDefinition] = []
	for i in EncounterRunner.MAX_ACTIVE_CARDS + 1:
		six.append(_card(CALCULATED_RISK))
	var r := EncounterRunner.new(RunState.new(), load(ROUTE), null, six)
	assert_eq(r.active_cards.size(), EncounterRunner.MAX_ACTIVE_CARDS)


func _stamina(v: int) -> CardEffect:
	var e := ChangeStaminaEffect.new(); e.amount = v; return e
