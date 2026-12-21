extends "res://tests/test_case.gd"


func test_starts_full() -> void:
	var s := RunState.new(100, 80)
	assert_eq(s.grip, 100)
	assert_eq(s.stamina, 80)
	assert_eq(s.momentum, 0)
	assert_eq(s.score, 0)
	assert_eq(s.score_multiplier, 1.0)


func test_grip_and_stamina_clamp_and_return_applied_delta() -> void:
	var s := RunState.new()
	assert_eq(s.change_grip(10), 0, "(already at max)")
	assert_eq(s.change_grip(-130), -100)
	assert_eq(s.grip, 0)
	assert_true(s.has_fallen())
	assert_eq(s.change_stamina(-30), -30)
	assert_eq(s.change_stamina(50), 30)


func test_momentum_never_negative() -> void:
	var s := RunState.new()
	s.change_momentum(5)
	assert_eq(s.change_momentum(-20), -5)
	assert_eq(s.momentum, 0)


func test_reset_chain_keeps_peak_multiplier() -> void:
	var s := RunState.new()
	s.consecutive_successes = 4
	s.set_score_multiplier(2.5)
	s.reset_chain()
	assert_eq(s.consecutive_successes, 0)
	assert_eq(s.score_multiplier, 1.0)
	assert_eq(s.peak_multiplier, 2.5)


func test_signals_fire_on_change() -> void:
	var s := RunState.new()
	var seen: Array = []
	s.grip_changed.connect(func(old: int, new: int) -> void: seen.append([old, new]))
	s.change_grip(-10)
	s.change_grip(20)  # back to 100: one more signal
	s.change_grip(5)   # already full: no signal
	assert_eq(seen, [[100, 90], [90, 100]])
