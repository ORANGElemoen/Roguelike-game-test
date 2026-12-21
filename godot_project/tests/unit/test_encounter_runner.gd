extends "res://tests/test_case.gd"

const ROUTE := "res://resources/encounters/broken_ridge.tres"


func test_broken_ridge_loads_with_five_beats() -> void:
	var route := load(ROUTE) as RouteDefinition
	assert_true(route != null)
	assert_eq(route.beat_count(), 5)
	assert_true(route.beats[1].is_difficult, "Long Reach is difficult")
	assert_true(route.beats[2].has_hazard(), "Loose Rock is a hazard")
	assert_true(route.beats[3].is_rest(), "Resting Ledge is a rest")


## Baseline numbers with no cards. If you rebalance broken_ridge.tres,
## update these on purpose.
func test_broken_ridge_without_cards() -> void:
	var state := RunState.new()
	var runner := EncounterRunner.new(state, load(ROUTE) as RouteDefinition)
	var result := runner.run_to_end()
	assert_true(result.completed)
	assert_eq(runner.status, EncounterRunner.Status.COMPLETED)
	var outcomes: Array[int] = []
	for r in runner.resolutions:
		outcomes.append(r.outcome)
	var expected: Array[int] = [BeatResolution.Outcome.PERFECT, BeatResolution.Outcome.PERFECT,
		BeatResolution.Outcome.SLIP, BeatResolution.Outcome.REST, BeatResolution.Outcome.SUCCESS]
	assert_eq(outcomes, expected)
	assert_eq(state.grip, 62)
	assert_eq(state.stamina, 72)
	assert_eq(state.momentum, 25)
	assert_eq(state.score, 310)
	assert_eq(runner.events.back().type, ClimbEvent.Type.SCORE_AWARDED)


func test_hazard_ward_changes_outcome() -> void:
	var state := RunState.new()
	state.hazard_wards = 1
	var runner := EncounterRunner.new(state, load(ROUTE) as RouteDefinition)
	runner.run_to_end()
	assert_eq(runner.resolutions[2].outcome, BeatResolution.Outcome.PERFECT)
	assert_true(state.score > 310, "avoiding the hazard should score more")


func test_fall_fails_section_and_stops() -> void:
	var deadly := make_beat("deadly", 10, 5)
	deadly.hazard_name = "Collapse"
	deadly.hazard_severity = 100
	var after := make_beat("after")
	var state := RunState.new()
	var runner := EncounterRunner.new(state, make_route([deadly, after] as Array[BeatDefinition]))
	var finished: Array = []
	runner.encounter_finished.connect(func(r: EncounterResult) -> void: finished.append(r))
	var result := runner.run_to_end()
	assert_false(result.completed)
	assert_eq(runner.status, EncounterRunner.Status.FAILED)
	assert_eq(runner.resolutions.size(), 1)
	assert_eq(runner.resolutions[0].outcome, BeatResolution.Outcome.FALL)
	assert_eq(runner.events.back().type, ClimbEvent.Type.SECTION_FAILED)
	assert_eq(result.completion_points_awarded, 0)
	assert_eq(finished.size(), 1)
	assert_true(result.failure_reason.contains("Collapse"))


func test_step_emits_one_beat_at_a_time() -> void:
	var runner := EncounterRunner.new(RunState.new(), load(ROUTE) as RouteDefinition)
	var count := [0]
	runner.beat_resolved.connect(func(_r: BeatResolution) -> void: count[0] += 1)
	runner.step()
	assert_eq(count[0], 1)
	assert_eq(runner.next_beat_index, 1)
	assert_false(runner.is_finished())
	while runner.has_next_beat():
		runner.step()
	assert_eq(count[0], 5)
	assert_true(runner.is_finished())
