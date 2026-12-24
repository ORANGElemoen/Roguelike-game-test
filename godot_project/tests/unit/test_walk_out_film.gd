extends "res://tests/test_case.gd"
## Jeff's walk (ClimberAnimator.walk_pose) and the walk out of the inn at
## the start of a run (WalkOutFilm, v0.2).


## Where the left foot is, forward of the hip, from the pose's leg angles.
static func _foot_fwd(p: Dictionary) -> float:
	var leg: Vector3 = p[&"leg_l"]
	var knee: float = (p[&"shin_l"] as Vector3).x
	var a := -leg.x
	return ClimberAnimator.THIGH * sin(a) + ClimberAnimator.SHIN * sin(a - knee)


func test_a_standing_foot_stays_put_while_the_body_walks_over_it() -> void:
	# Over the stance (0 to WALK_STANCE of a cycle) the body moves forward
	# by phase * stride; the foot, on the ground, must not slide.
	var first := INF
	for k in 9:
		var t := ClimberAnimator.WALK_STANCE * (0.05 + 0.9 * k / 8.0)
		var ground := t * ClimberAnimator.WALK_STRIDE + _foot_fwd(ClimberAnimator.walk_pose(t))
		if first == INF:
			first = ground
		assert_true(absf(ground - first) < 0.02, "the foot stays where it landed (%.3f m off at %.2f)" % [ground - first, t])


func test_the_swinging_foot_lifts_and_comes_through() -> void:
	var mid := ClimberAnimator.WALK_STANCE + (1.0 - ClimberAnimator.WALK_STANCE) * 0.5
	var p := ClimberAnimator.walk_pose(mid)
	assert_true((p[&"shin_l"] as Vector3).x > (ClimberAnimator.walk_pose(0.1)[&"shin_l"] as Vector3).x, "the knee bends more mid-swing")
	var r := ClimberAnimator.walk_pose(0.25)
	assert_true(absf((r[&"arm_l"] as Vector3).x - (r[&"arm_r"] as Vector3).x) > 0.2, "the arms swing against each other")


func test_the_film_runs_full_or_short() -> void:
	assert_eq(WalkOutFilm.duration(true), WalkOutFilm.FULL_TIME)
	assert_eq(WalkOutFilm.duration(false), WalkOutFilm.SHORT_TIME)
	assert_true(WalkOutFilm.SHORT_TIME < WalkOutFilm.FULL_TIME * 0.6, "the short one is brief")
	assert_true(WalkOutFilm.FULL_TIME <= 8.0, "and the full one is short too")
	assert_true(WalkOutFilm.DOOR_AT + WalkOutFilm.DOOR_TIME < WalkOutFilm.WALK_FROM + 0.2, "the door is open as he steps out")


func test_his_walk_eases_in_and_out_along_the_path() -> void:
	assert_eq(WalkOutFilm._ramp(0.0, 0.15), 0.0)
	assert_true(absf(WalkOutFilm._ramp(1.0, 0.15) - 1.0) < 0.0001, "he reaches the end")
	var prev := 0.0
	for k in 21:
		var d := WalkOutFilm._ramp(k / 20.0, 0.15)
		assert_true(d >= prev - 0.0001, "never walks backwards")
		prev = d
	var path := WalkOutFilm._make_path()
	assert_true(path.sample_baked(0.0).distance_to(WalkOutFilm.PATH[0]) < 0.05, "he starts in the doorway")
	assert_true(path.get_baked_length() > 4.0, "and walks a few metres towards base camp")
	var end: Vector3 = WalkOutFilm.PATH[-1]
	assert_true(end.x > 3.0, "to the right of the inn, towards base camp")
	assert_true(WalkOutFilm.MOUNTAIN_AT.x > 100.0 and WalkOutFilm.MOUNTAIN_AT.x > absf(WalkOutFilm.MOUNTAIN_AT.z), "the mountain is ahead of him, far off")
