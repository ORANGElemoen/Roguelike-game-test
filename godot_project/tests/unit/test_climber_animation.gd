extends "res://tests/test_case.gd"
## The climber's animation (animation pass, 22 Dec 2026): the model has
## elbows and knees, every state makes a pose, and the presenter's timing
## (rise on the pull) holds together. Presentation only.

const CLIMBER := "res://assets/characters/climber_placeholder.glb"


func _climber() -> ClimberAnimator:
	var animator := ClimberAnimator.new()
	var model: Node3D = (load(CLIMBER) as PackedScene).instantiate()
	animator.add_child(model)
	animator._ready()
	return animator


func test_the_climber_bends_at_elbows_and_knees() -> void:
	var model: Node3D = (load(CLIMBER) as PackedScene).instantiate()
	for pair in [["arm_l", "forearm_l"], ["arm_r", "forearm_r"], ["leg_l", "shin_l"], ["leg_r", "shin_r"]]:
		var upper := model.find_child(pair[0], true, false)
		assert_true(upper != null, "%s exists" % pair[0])
		if upper != null:
			assert_true(upper.get_node_or_null(pair[1]) != null, "%s hangs off %s" % [pair[1], pair[0]])
	for part in ["body", "head", "backpack"]:
		assert_true(model.find_child(part, true, false) != null, "%s exists" % part)
	model.free()


func test_the_arms_and_head_move_with_the_body() -> void:
	var animator := _climber()
	var body := animator.find_child("body", true, false)
	for part in ["arm_l", "arm_r", "head", "backpack"]:
		var n := animator.find_child(part, true, false)
		assert_true(n != null and n.get_parent() == body, "%s is carried by the body" % part)
	animator.free()


func test_every_state_poses_the_climber() -> void:
	var animator := _climber()
	var forearm: Node3D = animator.find_child("forearm_l", true, false)
	for state in ClimberAnimator.State.values():
		animator.set_state(state)
		for i in 30:
			animator._process(1.0 / 30.0)
		for j in ClimberAnimator.JOINTS:
			var n: Node3D = animator.find_child(String(j), true, false)
			assert_true(n.rotation.is_finite(), "%s finite in state %d" % [j, state])
		assert_true(forearm.rotation.x <= 0.001, "elbow never bends backwards (state %d)" % state)
	animator.free()


func test_a_climbing_move_reaches_then_pulls() -> void:
	# The lead hand is highest mid-move and back at the chest at the end.
	var start: Vector3 = ClimberAnimator.move_pose(0.0, 1, false)[&"arm_l"]
	var reach: Vector3 = ClimberAnimator.move_pose(0.45, 1, false)[&"arm_l"]
	var end: Vector3 = ClimberAnimator.move_pose(1.0, 1, false)[&"arm_l"]
	assert_true(reach.x < start.x - 0.5, "reaches up")
	assert_true(absf(end.x - start.x) < 0.01, "pulls back down to the chest")
	# The opposite foot steps high on the reach.
	var step: Vector3 = ClimberAnimator.move_pose(0.45, 1, false)[&"leg_r"]
	assert_true(step.x < -1.2, "right foot steps high when the left hand leads")
	# Mirrored for the right hand.
	var mirrored: Vector3 = ClimberAnimator.move_pose(0.45, -1, false)[&"arm_r"]
	assert_eq(mirrored.x, reach.x)
	assert_eq(mirrored.z, -reach.z)


func test_the_climber_rises_on_the_pull() -> void:
	assert_eq(ClimbPresenter.move_progress(0.0), 0.0)
	assert_true(ClimbPresenter.move_progress(0.3) < 0.01, "still while reaching")
	assert_eq(ClimbPresenter.move_progress(1.0), 1.0)
	var last := 0.0
	for i in 41:
		var p := ClimbPresenter.moves_progress(i / 40.0, 2)
		assert_true(p >= last - 0.0001, "never slides back down (%d)" % i)
		last = p
	assert_eq(ClimbPresenter.moves_progress(1.0, 2), 1.0)
	assert_true(absf(ClimbPresenter.moves_progress(0.5, 2) - 0.5) < 0.01, "half way after the first move")


func test_jeff_has_lines_for_a_stumble_and_a_fall() -> void:
	assert_true(LoreText.jeff_line(&"missed", 0) != "", "a line for a missed target")
	assert_true(LoreText.jeff_line(&"fall", 3) != "", "a line as he comes off")
