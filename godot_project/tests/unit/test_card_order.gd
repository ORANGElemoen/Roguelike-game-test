extends "res://tests/test_case.gd"
## Strict left-to-right card resolution (Orange's decision, 21 Dec 2026).

const T := ClimbEvent.Type
const DYNAMIC_CLIMBER := "res://resources/cards/dynamic_climber.tres"
const FLOW_STATE := "res://resources/cards/flow_state.tres"


func _run(cards: Array, route: RouteDefinition, state: RunState = null) -> EncounterRunner:
	var m := CardManager.new()
	for c in cards:
		m.add_card(c)
	var runner := EncounterRunner.new(state if state else RunState.new(), route, m)
	runner.run_to_end()
	return runner


## Orange's arrangement A: Flow State → Dynamic Climber. Base 5: x2 = 10, +10 = 20.
func test_flow_state_then_dynamic_climber_gives_20() -> void:
	var runner := _run([load(FLOW_STATE), load(DYNAMIC_CLIMBER)], difficult_route(3))
	assert_eq(runner.resolutions[2].momentum_gained, 20)
	assert_eq(runner.trigger_log.chain_for_beat(2), "Flow State → Dynamic Climber")


## Orange's arrangement B: Dynamic Climber → Flow State. Base 5: +10 = 15, x2 = 30.
func test_dynamic_climber_then_flow_state_gives_30() -> void:
	var runner := _run([load(DYNAMIC_CLIMBER), load(FLOW_STATE)], difficult_route(3))
	assert_eq(runner.resolutions[2].momentum_gained, 30)
	assert_eq(runner.trigger_log.chain_for_beat(2), "Dynamic Climber → Flow State")


func test_moving_a_card_changes_the_result() -> void:
	var m := CardManager.new()
	m.add_card(load(FLOW_STATE))
	m.add_card(load(DYNAMIC_CLIMBER))
	m.move_card(1, 0)
	assert_eq(m.card_names(), PackedStringArray(["Dynamic Climber", "Flow State"]))
	var runner := EncounterRunner.new(RunState.new(), difficult_route(3), m)
	runner.run_to_end()
	assert_eq(runner.resolutions[2].momentum_gained, 30)


func test_set_order_by_ids() -> void:
	var m := CardManager.new()
	m.add_card(load(DYNAMIC_CLIMBER))
	m.add_card(load(FLOW_STATE))
	var order: Array[StringName] = [&"flow_state"]
	m.set_order(order)
	assert_eq(m.card_names(), PackedStringArray(["Flow State", "Dynamic Climber"]))


## +multiplier then xmultiplier: (1 + 0.5) x 2 = 3.0. Reversed: 1 x 2 + 0.5 = 2.5.
func test_multiplier_order_matters() -> void:
	var plus := make_card(&"plus_half", T.MOVEMENT_SUCCEEDED, [_add_mult(0.5)] as Array[CardEffect])
	var times := make_card(&"times_two", T.MOVEMENT_SUCCEEDED, [_mult_mult(2.0)] as Array[CardEffect])
	var route := make_route([make_beat("a", 10, 5, 20)] as Array[BeatDefinition], 0)
	var a := _run([plus, times], route)
	assert_eq(a.resolutions[0].multiplier_used, 3.0)
	assert_eq(a.resolutions[0].points_awarded, 60)
	var b := _run([times, plus], route)
	assert_eq(b.resolutions[0].multiplier_used, 2.5)
	assert_eq(b.resolutions[0].points_awarded, 50)


## +15 points then x2 points = (20 + 15) x 2 = 70. Reversed: 20 x 2 + 15 = 55.
func test_points_order_matters() -> void:
	var add := make_card(&"add_points", T.MOVEMENT_SUCCEEDED, [_add_points(15)] as Array[CardEffect])
	var dbl := make_card(&"double_points", T.MOVEMENT_SUCCEEDED, [_mult_points(2.0)] as Array[CardEffect])
	var route := make_route([make_beat("a", 10, 5, 20)] as Array[BeatDefinition], 0)
	assert_eq(_run([add, dbl], route).resolutions[0].points_awarded, 70)
	assert_eq(_run([dbl, add], route).resolutions[0].points_awarded, 55)


## Each card reads the live value left by the cards before it: a Grip check
## placed after a Grip loss sees the lower Grip.
func test_later_cards_read_earlier_changes() -> void:
	var low_grip := ResourceThresholdCondition.new()
	low_grip.threshold = 90
	var lose := make_card(&"lose_grip", T.MOVEMENT_SUCCEEDED, [_grip(-10)] as Array[CardEffect])
	var desperate := make_card(&"desperate", T.MOVEMENT_SUCCEEDED, [_add_points(100)] as Array[CardEffect], [low_grip] as Array[TriggerCondition])
	var route := make_route([make_beat("a", 10, 5, 20)] as Array[BeatDefinition], 0)
	# Grip 95 after the move: Desperate only fires if Lose Grip went first.
	assert_eq(_run([lose, desperate], route).resolutions[0].points_awarded, 120)
	assert_eq(_run([desperate, lose], route).resolutions[0].points_awarded, 20)


## Follow-ups wait for the current pass to finish, then resolve in order.
func test_follow_up_events_resolve_after_the_current_pass() -> void:
	var a := make_card(&"a", T.MOVEMENT_SUCCEEDED, [_grip(-1)] as Array[CardEffect])
	var b := make_card(&"b", T.MOVEMENT_SUCCEEDED, [_add_points(1)] as Array[CardEffect])
	var c := make_card(&"c", T.GRIP_CHANGED, [_add_points(1)] as Array[CardEffect])
	var runner := _run([a, b, c], make_route([make_beat("x")] as Array[BeatDefinition], 0))
	# c fires on the move's own Grip cost first, then a, b, then c again
	# on the follow-up raised by a.
	var expected: Array[StringName] = [&"c", &"a", &"b", &"c"]
	assert_eq(runner.trigger_log.card_ids_in_order(), expected)
	assert_eq(runner.trigger_log.records.back().depth, 1)
	assert_true(T.GRIP_CHANGED in event_types(runner.resolutions[0].events))


## A card that feeds itself stops at the depth limit and leaves a note.
func test_self_feeding_chain_stops_at_depth_limit() -> void:
	var loop := make_card(&"loop", T.GRIP_CHANGED, [_grip(-1)] as Array[CardEffect])
	var runner := _run([loop], make_route([make_beat("x", 10, 5)] as Array[BeatDefinition], 0))
	var fired := 0
	for r in runner.resolutions[0].triggers:
		if not r.is_limit_note:
			fired += 1
	assert_eq(fired, CardManager.MAX_CHAIN_DEPTH + 1)
	assert_eq(runner.trigger_log.limit_notes().size(), 1)
	assert_true(runner.is_finished())


## A card that fans out stops at the trigger limit.
func test_fan_out_chain_stops_at_trigger_limit() -> void:
	var fan := make_card(&"fan", T.GRIP_CHANGED, [_grip(-1), _grip(-1), _grip(-1)] as Array[CardEffect])
	var state := RunState.new(1000, 100)
	var runner := _run([fan], make_route([make_beat("x", 10, 5)] as Array[BeatDefinition], 0), state)
	var fired := 0
	for r in runner.resolutions[0].triggers:
		if not r.is_limit_note:
			fired += 1
	assert_eq(fired, CardManager.MAX_TRIGGERS_PER_CHAIN)
	assert_false(runner.trigger_log.limit_notes().is_empty())


func test_trigger_log_is_numbered_and_shows_values() -> void:
	var runner := _run([load(DYNAMIC_CLIMBER), load(FLOW_STATE)], difficult_route(3))
	var lines := runner.trigger_log.format_lines()
	assert_true(lines[0].begins_with("1. "), lines[0])
	assert_true("(5 → 15)" in lines[0], lines[0])
	var last := lines[lines.size() - 1]
	assert_true(last.contains("Flow State") and last.contains("(15 → 30)"), last)


func _add_mult(v: float) -> CardEffect:
	var e := AddScoreMultiplierEffect.new(); e.amount = v; return e


func _mult_mult(v: float) -> CardEffect:
	var e := MultiplyScoreMultiplierEffect.new(); e.factor = v; return e


func _add_points(v: int) -> CardEffect:
	var e := AddPendingPointsEffect.new(); e.amount = v; return e


func _mult_points(v: float) -> CardEffect:
	var e := MultiplyPendingPointsEffect.new(); e.factor = v; return e


func _grip(v: int) -> CardEffect:
	var e := ChangeGripEffect.new(); e.amount = v; return e
