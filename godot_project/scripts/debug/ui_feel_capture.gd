extends SceneTree
## Frames of the hand's feel for reports (UI and game feel pass, 26 Dec
## 2026): the fan at rest, a hovered card with its neighbours opening, a card
## dragged up over the wall, the play it makes, a refused play, the pile
## tip, the turn banner and the result's Go on button. The pointer is moved
## by pushing real mouse events, so hover and drag run the game's own code.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1280x720 --script res://scripts/debug/ui_feel_capture.gd -- --out=DIR

const SCENE := "res://scenes/pitch/pitch_screen.tscn"
var out_dir := "/tmp/ui_feel"
var s: PitchScreen


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	PitchScreen.hints_shown = false
	s = load(SCENE).instantiate()
	s.act = 0
	s.pitch = PitchDefinition.make(PitchRunSim.pitch_height(0, 2), 0, 21)
	s.pitch.title = "The Sunlit Buttress"
	s.deck_keys = PitchCardLibrary.starter_deck()
	s.grip = 54
	s.header_kicker = "ACT I · LOWER SLOPES · STOP 2 OF 7"
	s.header_title = "The Sunlit Buttress"
	s.hints_allowed = false
	root.add_child(s)
	# The intro: panels come together.
	await _secs(0.12)
	await _shot("01_intro_mid")
	await _secs(1.4)
	await _shot("02_hand_at_rest")
	# Hover the middle card.
	var mid := s.views[2]
	await _move(_centre(mid))
	await _secs(0.3)
	await _shot("03_hover_middle")
	# The draw pile under the pointer.
	await _move(s._draw_pile.get_global_rect().get_center())
	await _secs(0.2)
	await _shot("04_draw_pile_hover")
	# Drag a move up over the wall.
	var mv := -1
	for j in s.runner.hand.size():
		if s.runner.hand[j].kind == PitchCard.Kind.MOVE:
			mv = j
			break
	var v := s.views[mv]
	var start := _centre(v)
	await _move(start)
	await _secs(0.2)
	_button(start, true)
	await _frames(2)
	for k in 8:
		await _move(start.lerp(Vector2(470, 300), (k + 1) / 8.0))
		await _frames(2)
	await _secs(0.1)
	await _shot("05_drag_over_wall")
	_button(Vector2(470, 300), false)
	for k in 5:
		await _secs(0.06)
		await _shot("06_play_%d" % k)
	while s.busy:
		await process_frame
	await _secs(0.3)
	await _shot("07_after_play")
	# Spend the rest of the Stamina, then try a card that costs too much.
	while true:
		var p := -1
		for j in s.runner.hand.size():
			if s.runner.can_play(j):
				p = j
				break
		if p < 0:
			break
		s.play_card(p)
		while s.busy:
			await process_frame
		await _secs(0.05)
	await _secs(0.4)
	await _shot("08_nothing_left_end_turn_glows")
	if not s.views.is_empty():
		s.play_card(0)
		await _secs(0.08)
		await _shot("09_refused_play")
	await _move(Vector2(640, 360))
	s.end_turn()
	for k in 4:
		await _secs(0.08)
		await _shot("10_end_turn_%d" % k)
	while s.busy:
		await process_frame
	await _secs(0.15)
	await _shot("11_turn_banner")
	await _secs(0.35)
	await _shot("12_new_hand_gems")
	# Climb to the top for the result.
	s.auto_play = true
	s.auto_delay = 0.0
	s._bot = PitchBot.new(PitchBot.Style.SKILLED, s.pitch.seed)
	s._autoplay()
	var guard := 0
	while not s.done and guard < 4000:
		guard += 1
		await process_frame
	await _secs(0.3)
	s.auto_play = false
	s._result.visible = true
	s._veil.visible = true
	await _secs(0.6)
	await _move(s._go_btn.get_global_rect().get_center())
	await _secs(0.3)
	await _shot("13_result_go_on_hover")
	quit()


func _centre(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func _move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	root.push_input(e)
	await _frames(1)


func _button(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = at
	e.global_position = at
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	root.push_input(e)


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _secs(t: float) -> void:
	await create_timer(t).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
