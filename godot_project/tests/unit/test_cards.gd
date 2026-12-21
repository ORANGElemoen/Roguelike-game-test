extends "res://tests/test_case.gd"

const DYNAMIC_CLIMBER := "res://resources/cards/dynamic_climber.tres"
const FLOW_STATE := "res://resources/cards/flow_state.tres"
const SUMMITEERS_WATCH := "res://resources/cards/summiteers_watch.tres"
const PRECISION_FOOTWORK := "res://resources/cards/precision_footwork.tres"


func _difficult_route(count: int) -> RouteDefinition:
	var beats: Array[BeatDefinition] = []
	for i in count:
		var b := make_beat("reach_%d" % i, 10, 5, 20, 8)
		b.is_difficult = true
		beats.append(b)
	return make_route(beats)


func _manager(paths: Array[String]) -> CardManager:
	var m := CardManager.new()
	for p in paths:
		m.add_card(load(p) as CardDefinition)
	return m


func test_card_resources_load() -> void:
	for p in [DYNAMIC_CLIMBER, FLOW_STATE, SUMMITEERS_WATCH, PRECISION_FOOTWORK]:
		var card := load(p) as CardDefinition
		assert_true(card != null, p)
		if card == null:
			continue
		assert_false(card.triggers.is_empty(), "%s has triggers" % p)
		for t in card.triggers:
			assert_false(t.effects.is_empty(), "%s trigger has effects" % p)


func test_dynamic_climber_only_on_difficult_success() -> void:
	var m := _manager([DYNAMIC_CLIMBER])
	var easy := make_beat("easy", 10, 5, 10, 5)
	var hard := make_beat("hard", 10, 5, 10, 5)
	hard.is_difficult = true
	var runner := EncounterRunner.new(RunState.new(), make_route([easy, hard] as Array[BeatDefinition]), m)
	runner.run_to_end()
	assert_eq(runner.resolutions[0].triggers.size(), 0)
	assert_eq(runner.resolutions[1].triggers.size(), 1)
	assert_eq(runner.resolutions[1].momentum_gained, 15)


func test_flow_state_only_on_third_consecutive_success() -> void:
	var m := _manager([FLOW_STATE])
	var runner := EncounterRunner.new(RunState.new(), _difficult_route(4), m)
	runner.run_to_end()
	assert_eq(runner.resolutions[1].momentum_gained, 8)
	assert_eq(runner.resolutions[2].momentum_gained, 16)
	assert_eq(runner.resolutions[3].momentum_gained, 8)
	assert_eq(runner.trigger_log.size(), 1)


## Design doc section 6.3 / 14: the Momentum Machine chain.
func test_momentum_machine_chain_and_totals() -> void:
	var m := _manager([DYNAMIC_CLIMBER, FLOW_STATE, SUMMITEERS_WATCH])
	var state := RunState.new()
	var runner := EncounterRunner.new(state, _difficult_route(3), m)
	var result := runner.run_to_end()

	assert_eq(runner.trigger_log.chain_for_beat(0), "Dynamic Climber")
	assert_eq(runner.trigger_log.chain_for_beat(1), "Dynamic Climber → Summiteer's Watch")
	assert_eq(runner.trigger_log.chain_for_beat(2), "Dynamic Climber → Flow State → Summiteer's Watch")

	# Momentum: (8+10) + (8+10) + (8+10)x2
	assert_eq(runner.resolutions[2].momentum_gained, 36)
	assert_eq(state.momentum, 72)
	# Score: 20x1.0 + 20x1.5 + 20x2.0 + completion 100x2.0
	assert_eq(runner.resolutions[1].points_awarded, 30)
	assert_eq(runner.resolutions[2].points_awarded, 40)
	assert_eq(result.score_gained, 290)
	assert_eq(result.peak_multiplier, 2.0)


func test_build_order_decides_order_within_one_event() -> void:
	var first := _simple_card(&"first", "First")
	var second := _simple_card(&"second", "Second")
	var m := CardManager.new()
	m.add_card(second)
	m.add_card(first)
	var runner := EncounterRunner.new(RunState.new(), make_route([make_beat("a")] as Array[BeatDefinition]), m)
	runner.run_to_end()
	var expected: Array[StringName] = [&"second", &"first"]
	assert_eq(runner.trigger_log.card_ids_in_order(), expected)


func test_slip_resets_summiteers_watch_multiplier() -> void:
	var m := _manager([SUMMITEERS_WATCH])
	var a := make_beat("a", 5, 2, 20)
	var b := make_beat("b", 5, 2, 20)
	var loose := make_beat("loose", 5, 2, 20)
	loose.hazard_name = "Loose Rock"
	loose.hazard_severity = 10
	var c := make_beat("c", 5, 2, 20)
	var state := RunState.new()
	var runner := EncounterRunner.new(state, make_route([a, b, loose, c] as Array[BeatDefinition]), m)
	runner.run_to_end()
	assert_eq(runner.resolutions[1].multiplier_used, 1.5)
	assert_eq(runner.resolutions[3].multiplier_used, 1.0)
	assert_eq(state.peak_multiplier, 1.5)


func test_precision_footwork_on_perfect_only() -> void:
	var m := _manager([PRECISION_FOOTWORK])
	var clean := make_beat("clean", 10, 5, 10, 5)
	clean.can_be_perfect = true
	clean.perfect_grip_threshold = 50
	var runner := EncounterRunner.new(RunState.new(), make_route([clean, make_beat("plain")] as Array[BeatDefinition]), m)
	runner.run_to_end()
	assert_eq(runner.resolutions[0].points_awarded, 10 + ClimbResolver.PERFECT_BONUS_POINTS + 15)
	assert_eq(runner.resolutions[0].momentum_gained, 10)
	assert_eq(runner.resolutions[1].triggers.size(), 0)


func _simple_card(id: StringName, name: String) -> CardDefinition:
	var card := CardDefinition.new()
	card.id = id
	card.display_name = name
	var trigger := CardTrigger.new()
	trigger.event_type = ClimbEvent.Type.MOVEMENT_SUCCEEDED
	var effect := AddPendingPointsEffect.new()
	effect.amount = 1
	var effects: Array[CardEffect] = [effect]
	trigger.effects = effects
	var triggers: Array[CardTrigger] = [trigger]
	card.triggers = triggers
	return card
