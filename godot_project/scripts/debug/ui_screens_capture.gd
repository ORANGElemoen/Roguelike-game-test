extends SceneTree
## Frames of the screens around a pitch for reports (UI and game feel pass,
## 26 Dec 2026): the card inspector (right-click), the result stamping in,
## the reward pick dealing its cards and a hovered offer, and a deck-view
## card zoomed to full size under the pointer.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1280x720 --script res://scripts/debug/ui_screens_capture.gd -- --out=DIR

const SCENE := "res://scenes/pitch/pitch_screen.tscn"
var out_dir := "/tmp/ui_screens"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	PitchScreen.hints_shown = false
	var s: PitchScreen = load(SCENE).instantiate()
	s.act = 0
	s.pitch = PitchDefinition.make(PitchRunSim.pitch_height(0, 2), 0, 21)
	s.deck_keys = PitchCardLibrary.starter_deck()
	s.grip = 54
	s.header_kicker = "ACT I · LOWER SLOPES · STOP 2 OF 7"
	s.header_title = "The Sunlit Buttress"
	s.hints_allowed = false
	root.add_child(s)
	await _secs(1.6)
	# Right-click the first move.
	var mv := 0
	for j in s.runner.hand.size():
		if s.runner.hand[j].kind == PitchCard.Kind.MOVE:
			mv = j
			break
	var at := s.views[mv].get_global_rect().get_center()
	await _move(at)
	_button(at, true, MOUSE_BUTTON_RIGHT)
	await _secs(0.08)
	await _shot("01_inspector_opening")
	await _secs(0.4)
	await _shot("02_inspector_move")
	_key(KEY_ESCAPE)
	await _secs(0.3)
	var sk := -1
	for j in s.runner.hand.size():
		if s.runner.hand[j].kind == PitchCard.Kind.SKILL:
			sk = j
			break
	if sk >= 0:
		CardInspector.open(s.runner.hand[sk])
		await _secs(0.45)
		await _shot("03_inspector_skill")
		_key(KEY_ESCAPE)
		await _secs(0.3)
	# Climb to the top, then show the result stamping in.
	s.auto_play = true
	s.auto_delay = 0.0
	s._bot = PitchBot.new(PitchBot.Style.SKILLED, s.pitch.seed)
	s._autoplay()
	var guard := 0
	while not s.done and guard < 4000:
		guard += 1
		await process_frame
	await _secs(0.2)
	s.auto_play = false
	await s._finish()
	for k in 7:
		await _secs(0.1)
		await _shot("04_result_%d" % k)
	await _secs(0.4)
	await _shot("05_result_done")
	s.queue_free()
	await _secs(0.1)
	# The reward pick dealing in.
	var pk := PitchPickScreen.new()
	root.add_child(pk)
	pk.choose("TOPPED OUT", "Sent it: +18 m past the top. Pick a card for your deck, or skip.", [{"kind": "card", "id": "read_the_route"}, {"kind": "card", "id": "body_weight"}, {"kind": "card", "id": "smear"}, {"kind": "gear", "id": "chalk_bag"}], "Skip")
	for k in 5:
		await _secs(0.08)
		await _shot("06_pick_deal_%d" % k)
	await _secs(0.5)
	await _move(pk._nodes[1].get_global_rect().get_center())
	await _secs(0.3)
	await _shot("07_pick_hover")
	await _move(pk._skip.get_global_rect().get_center())
	await _secs(0.35)
	await _shot("08_pick_skip_hover")
	pk.queue_free()
	# The deck view, a card hovered to full size.
	var e := ExpeditionState.new()
	e.climb_deck.assign(PitchCardLibrary.starter_deck() + ["dyno", "read_the_route", "smear"])
	e.gear.assign([&"chalk_bag", &"crimp_tape"])
	var dv := PitchDeckView.new()
	root.add_child(dv)
	dv.open(e)
	await _secs(0.3)
	await _shot("09_deck_view")
	await _move(dv._nodes[3].get_global_rect().get_center())
	await _secs(0.35)
	await _shot("10_deck_view_hover")
	quit()


func _move(at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	root.push_input(ev)
	await process_frame


func _button(at: Vector2, down: bool, b: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = at
	ev.global_position = at
	ev.button_index = b
	ev.pressed = down
	root.push_input(ev)


func _key(k: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	root.push_input(ev)


func _secs(t: float) -> void:
	await create_timer(t).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
