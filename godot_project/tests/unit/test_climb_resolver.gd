extends "res://tests/test_case.gd"

const T := ClimbEvent.Type


func test_plain_success_costs_and_scores() -> void:
	var s := RunState.new()
	var beat := make_beat("step", 10, 5, 10, 5)
	var r := ClimbResolver.new().resolve(s, beat, 0)
	assert_eq(r.outcome, BeatResolution.Outcome.SUCCESS)
	assert_eq(s.stamina, 90)
	assert_eq(s.grip, 95)
	assert_eq(s.momentum, 5)
	assert_eq(s.score, 10)
	assert_eq(s.consecutive_successes, 1)


func test_event_order_for_difficult_success() -> void:
	var s := RunState.new()
	var beat := make_beat("reach", 10, 5, 25, 8)
	beat.is_difficult = true
	var r := ClimbResolver.new().resolve(s, beat, 0)
	var expected: Array[int] = [T.MOVEMENT_STARTED, T.STAMINA_CHANGED, T.GRIP_CHANGED,
		T.MOVEMENT_SUCCEEDED, T.MOMENTUM_CHANGED, T.SCORE_AWARDED]
	assert_eq(event_types(r.events), expected)
	var succeeded: ClimbEvent = r.events[3]
	assert_eq(succeeded.data.difficult, true)
	assert_eq(succeeded.data.consecutive, 1)


func test_perfect_adds_bonus_points() -> void:
	var s := RunState.new()
	var beat := make_beat("clean", 10, 5, 10, 5)
	beat.can_be_perfect = true
	beat.perfect_grip_threshold = 90
	var r := ClimbResolver.new().resolve(s, beat, 0)
	assert_eq(r.outcome, BeatResolution.Outcome.PERFECT)
	assert_eq(r.points_awarded, 10 + ClimbResolver.PERFECT_BONUS_POINTS)
	var succeeded: ClimbEvent = r.events[3]
	assert_eq(succeeded.type, T.MOVEMENT_SUCCEEDED)
	assert_eq(succeeded.data.perfect, true)


func test_not_perfect_below_grip_threshold() -> void:
	var s := RunState.new()
	s.change_grip(-20)  # 80 left, 75 after the move
	var beat := make_beat("clean", 10, 5)
	beat.can_be_perfect = true
	beat.perfect_grip_threshold = 80
	var r := ClimbResolver.new().resolve(s, beat, 0)
	assert_eq(r.outcome, BeatResolution.Outcome.SUCCESS)


func test_hazard_hit_is_slip_and_breaks_chain() -> void:
	var s := RunState.new()
	s.consecutive_successes = 2
	s.set_score_multiplier(2.0)
	var beat := make_beat("loose", 10, 5)
	beat.hazard_name = "Loose Rock"
	beat.hazard_severity = 20
	var r := ClimbResolver.new().resolve(s, beat, 0)
	assert_eq(r.outcome, BeatResolution.Outcome.SLIP)
	assert_eq(s.grip, 75)
	assert_eq(s.consecutive_successes, 0)
	assert_eq(s.score_multiplier, 1.0)
	assert_eq(s.score, 0)
	assert_eq(s.momentum, 0)
	var types := event_types(r.events)
	assert_true(T.HAZARD_HIT in types)
	assert_true(T.MOVEMENT_FAILED in types)
	assert_false(T.MOVEMENT_SUCCEEDED in types)


func test_hazard_ward_avoids_hazard() -> void:
	var s := RunState.new()
	s.hazard_wards = 1
	var beat := make_beat("loose", 10, 5)
	beat.hazard_name = "Loose Rock"
	beat.hazard_severity = 20
	var r := ClimbResolver.new().resolve(s, beat, 0)
	assert_eq(r.outcome, BeatResolution.Outcome.SUCCESS)
	assert_true(r.hazard_avoided)
	assert_eq(s.hazard_wards, 0)
	assert_eq(s.grip, 95)
	assert_true(T.HAZARD_AVOIDED in event_types(r.events))


func test_missing_stamina_is_paid_in_grip() -> void:
	var s := RunState.new()
	s.change_stamina(-95)  # 5 left
	var beat := make_beat("hard", 20, 5)
	var r := ClimbResolver.new().resolve(s, beat, 0)
	assert_eq(s.stamina, 0)
	assert_eq(s.grip, 100 - 5 - 15)
	assert_eq(r.outcome, BeatResolution.Outcome.SUCCESS)


func test_fall_when_grip_runs_out() -> void:
	var s := RunState.new()
	s.change_grip(-90)  # 10 left
	var beat := make_beat("crux", 10, 12)
	var r := ClimbResolver.new().resolve(s, beat, 0)
	assert_eq(r.outcome, BeatResolution.Outcome.FALL)
	assert_true(s.has_fallen())
	var failed: ClimbEvent = r.events.back()
	assert_eq(failed.type, T.MOVEMENT_FAILED)
	assert_eq(failed.data.fell, true)


func test_rest_restores_and_keeps_chain() -> void:
	var s := RunState.new()
	s.change_stamina(-40)
	s.change_grip(-30)
	s.consecutive_successes = 2
	var beat := make_beat("ledge")
	beat.kind = BeatDefinition.Kind.REST
	beat.stamina_restore = 25
	beat.grip_restore = 10
	var r := ClimbResolver.new().resolve(s, beat, 0)
	assert_eq(r.outcome, BeatResolution.Outcome.REST)
	assert_eq(s.stamina, 85)
	assert_eq(s.grip, 80)
	assert_eq(s.consecutive_successes, 2)
	assert_true(T.REST_STARTED in event_types(r.events))


func test_score_uses_multiplier() -> void:
	var s := RunState.new()
	s.set_score_multiplier(2.5)
	var r := ClimbResolver.new().resolve(s, make_beat("step", 10, 5, 20), 0)
	assert_eq(r.points_awarded, 50)
	assert_eq(s.score, 50)
