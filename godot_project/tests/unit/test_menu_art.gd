extends "res://tests/test_case.gd"
## The main menu's painted backdrop: the layers move smoothly (no pixel
## snapping, no frame-rate dependent easing) and always cover the screen.


func _run(fps: float, seconds: float, target: Vector2) -> Vector2:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var steps := int(round(fps * seconds))
	for i in steps:
		var r: Array = MenuArt.smooth_damp(pos, target, vel, MenuArt.FOLLOW_TIME, 1.0 / fps)
		pos = r[0]
		vel = r[1]
	return pos


func test_parallax_easing_is_the_same_at_any_frame_rate() -> void:
	var target := Vector2(1.0, -0.6)
	for seconds in [0.2, 0.5, 1.0, 2.0]:
		var slow := _run(30.0, seconds, target)
		var fast := _run(165.0, seconds, target)
		assert_true(slow.distance_to(fast) < 0.02, "30 vs 165 fps after %.1f s: %s vs %s" % [seconds, slow, fast])


func test_parallax_eases_in_and_never_overshoots() -> void:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var target := Vector2(1.0, 0.0)
	var last := 0.0
	var first_step := -1.0
	for i in 240:
		var r: Array = MenuArt.smooth_damp(pos, target, vel, MenuArt.FOLLOW_TIME, 1.0 / 60.0)
		pos = r[0]
		vel = r[1]
		if first_step < 0.0:
			first_step = pos.x
		assert_true(pos.x >= last - 0.000001, "moves one way only (frame %d)" % i)
		assert_true(pos.x <= 1.0 + 0.000001, "never passes the target (frame %d)" % i)
		last = pos.x
	assert_true(first_step < 0.01, "starts gently, first frame moved %f" % first_step)
	assert_true(absf(pos.x - 1.0) < 0.01, "arrives within 4 s, at %f" % pos.x)


func test_painted_layers_are_not_pixel_snapped_controls() -> void:
	var art := MenuArt.new()
	if not art._load_painted():
		fail("menu layers missing")
		art.free()
		return
	var count := 0
	for c in art.get_children():
		assert_false(c is Control, "%s is a Control, which snaps to whole pixels" % c.name)
		if c is Sprite2D:
			count += 1
	assert_eq(count, MenuArt.LAYERS.size(), "one sprite per layer")
	art.free()


func test_painted_layers_cover_the_screen_at_full_shift() -> void:
	for screen in [Vector2(1280, 720), Vector2(1920, 1080), Vector2(1024, 768), Vector2(2560, 1080)]:
		var art := MenuArt.new()
		art._load_painted()
		art.size = screen
		for shift in [Vector2(1.25, 1.1), Vector2(-1.25, -1.1), Vector2(1.25, -1.1), Vector2(-1.25, 1.1)]:
			art._parallax = shift
			art._layout_painted()
			for p in art._painted:
				var sp: Sprite2D = p[0]
				var r := Rect2(sp.position, sp.texture.get_size() * sp.scale)
				assert_true(r.position.x <= 0.01 and r.position.y <= 0.01 and r.end.x >= screen.x - 0.01 and r.end.y >= screen.y - 0.01,
					"%s at %s, shift %s: %s" % [sp.name, screen, shift, r])
		art.free()
