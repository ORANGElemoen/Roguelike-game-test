extends "res://tests/test_case.gd"
## EncounterRunner.fork and EncounterForecast: the outcome previews shown in
## decision windows must match what really happens, and must never change
## the real encounter.

const ROUTE := "res://resources/encounters/broken_ridge.tres"
const CALCULATED_RISK := "res://resources/cards/active/calculated_risk.tres"
const ADRENALINE_RUSH := "res://resources/cards/active/adrenaline_rush.tres"
const LAST_PUSH := "res://resources/cards/active/last_push.tres"
const PASSIVES := [
	"res://resources/cards/dynamic_climber.tres",
	"res://resources/cards/flow_state.tres",
	"res://resources/cards/summiteers_watch.tres",
	"res://resources/cards/precision_footwork.tres",
]
const C := EncounterForecast.Choice
const O := BeatResolution.Outcome


func _runner(state: RunState = null) -> EncounterRunner:
	var actives: Array[CardDefinition] = [load(CALCULATED_RISK), load(ADRENALINE_RUSH), load(LAST_PUSH)]
	var m := CardManager.new()
	for p in PASSIVES:
		m.add_card(load(p))
	var runner := EncounterRunner.new(state if state else RunState.new(), load(ROUTE), m, actives)
	runner.start()
	return runner


func _to_hazard(r: EncounterRunner) -> void:
	r.step()
	while not r.has_open_window() and r.has_next_beat():
		r.step()


func test_forecast_leaves_the_real_encounter_alone() -> void:
	var r := _runner()
	_to_hazard(r)
	var before := r.state.snapshot()
	var log_size := r.trigger_log.size()
	var beats := r.next_beat_index
	EncounterForecast.make(r, C.ACTIVE_CARD, load(CALCULATED_RISK))
	EncounterForecast.make(r, C.SAFER_ROUTE)
	EncounterForecast.make(r, C.CONTINUE)
	assert_eq(r.state.snapshot(), before)
	assert_eq(r.trigger_log.size(), log_size)
	assert_eq(r.next_beat_index, beats)
	assert_true(r.has_open_window())
	assert_false(r.window.acted)


func test_doing_nothing_at_the_hazard_forecasts_the_slip() -> void:
	var r := _runner()
	_to_hazard(r)
	var f := EncounterForecast.make(r, C.CONTINUE)
	assert_true(f.is_possible())
	assert_eq(f.next_move.outcome, O.SLIP)
	assert_eq(int(f.after_next().grip), int(f.now.grip) - 25, "5 Grip cost + 20 hazard")
	assert_eq(f.after_next().multiplier, 1.0, "the slip resets the multiplier")


func test_calculated_risk_forecast_matches_the_real_play() -> void:
	var r := _runner()
	_to_hazard(r)
	var f := EncounterForecast.make(r, C.ACTIVE_CARD, load(CALCULATED_RISK))
	assert_eq(int(f.after_choice.momentum), int(f.now.momentum) - 10)
	assert_eq(r.play_active(load(CALCULATED_RISK)), "")
	var real := r.step()
	assert_eq(f.next_move.outcome, real.outcome)
	assert_eq(f.after_next(), real.state_after)
	r.run_to_end()
	assert_eq(int(f.section_end.score), r.state.score)
	assert_eq(f.section_completed, r.result.completed)


func test_safer_route_forecast_matches_the_real_play() -> void:
	var r := _runner()
	_to_hazard(r)
	var f := EncounterForecast.make(r, C.SAFER_ROUTE)
	assert_true(r.take_safer_route())
	var real := r.step()
	assert_eq(f.next_move.outcome, O.SAFE)
	assert_eq(f.after_next(), real.state_after)


func test_unaffordable_card_forecast_gives_the_reason() -> void:
	var r := _runner()
	var f := EncounterForecast.make(r, C.ACTIVE_CARD, load(CALCULATED_RISK))
	assert_false(f.is_possible())
	assert_true(f.why_not.contains("Momentum"), f.why_not)
	assert_eq(f.next_move, null)


func test_before_climb_forecast_covers_the_rest_of_the_section() -> void:
	# Calculated Risk can't be afforded at the start, but Adrenaline Rush can;
	# its Momentum shows in the section forecast even though it is spent later.
	var r := _runner()
	var f := EncounterForecast.make(r, C.ACTIVE_CARD, load(ADRENALINE_RUSH))
	assert_eq(int(f.after_choice.stamina), int(f.now.stamina) - 15)
	assert_eq(int(f.after_choice.momentum), int(f.now.momentum) + 20)
	assert_true(f.section_completed)
	var nothing := EncounterForecast.make(r, C.CONTINUE)
	assert_eq(nothing.section_score_gained, 385, "same as the smoke run with the default build")


func test_fork_keeps_build_order_and_used_cards() -> void:
	var r := _runner()
	assert_eq(r.play_active(load(ADRENALINE_RUSH)), "")
	var f := r.fork()
	assert_eq(f.cards.card_names(), r.cards.card_names())
	assert_true(f.is_active_used(load(ADRENALINE_RUSH)))
	assert_eq(f.window.plays, 1)
	f.cards.move_card(0, 3)
	assert_eq(r.cards.cards[0].id, &"dynamic_climber", "moving a card in the fork leaves the real build alone")
