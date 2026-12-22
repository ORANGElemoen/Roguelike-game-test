extends SceneTree
## Controller, display and tooltip flow tests: the real game (GameShell)
## played with controller events pushed through the viewport, the way a pad
## would send them (PadBridge turns them into the game's keys).
##
##   godot --headless --script res://tests/run_controller_flow_tests.gd
##
## Exit code 0 = all passed. Uses test files in user://. A real controller
## can't be plugged in here, so this checks the events a pad sends, not the
## driver.

const GAME_SCENE := "res://scenes/main/main_menu.tscn"
const MAX_FRAMES := 20000

var shell: GameShell
var failures: PackedStringArray = []
var _scenario: String = ""
var _total := 0


func _initialize() -> void:
	RunSave.path = "user://test_pad_run_save.json"
	GameSettings.path = "user://test_pad_settings.cfg"
	TutorialProgress.path = "user://test_pad_tutorial.cfg"
	_run.call_deferred()


func _run() -> void:
	for name in [
		"the_pad_moves_through_the_menu_and_settings",
		"display_rows_change_and_grey_out",
		"the_pad_plays_a_climb_and_takes_a_reward",
		"arrows_then_enter_buy_at_the_trader",
		"the_pad_answers_a_map_event",
		"y_opens_the_deck_and_b_closes_it",
		"card_tooltips_wait_for_the_mouse_and_follow_focus",
	]:
		_total += 1
		_scenario = name
		var before := failures.size()
		RunSave.delete()
		GameSettings.reset_to_defaults()
		InputMode.set_device(InputMode.Device.MOUSE)
		await _start()
		await call(name)
		await _stop()
		if failures.size() == before:
			print("  PASS  pad::%s" % name)
	RunSave.delete()
	for p in [GameSettings.path, TutorialProgress.path]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	for f in failures:
		printerr("  FAIL  pad::%s" % f)
	var seen := {}
	for f in failures:
		seen[f.get_slice(":", 0)] = true
	print("\n%d controller flow tests, %d failed" % [_total, seen.size()])
	quit(1 if seen.size() > 0 else 0)


# ---- Scenarios ---------------------------------------------------------------------

func the_pad_moves_through_the_menu_and_settings() -> void:
	var menu := shell.menu
	var start_focus: int = menu._focus
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(InputMode.using_pad(), "a pad button switches to controller mode")
	_check(menu._focus != start_focus, "D-pad down moves the menu focus")
	_check(menu.buttons[menu._focus].focused, "the focused plaque shows it")
	# Down to Settings, then A.
	var guard := 0
	while menu.buttons[menu._focus] != menu.settings_button and guard < 10:
		await _pad(JOY_BUTTON_DPAD_DOWN)
		guard += 1
	await _pad(JOY_BUTTON_A)
	_check(shell.settings.is_open(), "A opens Settings")
	var before := GameSettings.music_volume
	await _stick_x(-1.0)
	_check(GameSettings.music_volume < before, "the stick pushed left turns the music down")
	await _pad(JOY_BUTTON_B)
	_check(not shell.settings.is_open() and shell.menu.accepting_input, "B closes Settings")


func display_rows_change_and_grey_out() -> void:
	shell.menu._set_focus(shell.menu.buttons.find(shell.menu.settings_button))
	shell.menu.handle_key(KEY_ENTER)
	await _frames(2)
	var s := shell.settings
	_check(s.display != null and s.resolution != null, "Settings has Display and Resolution rows")
	_check(s.display.position.y + s.display.size.y <= s.reset_button.position.y - 4.0, "the rows sit above the buttons")
	_check(s.panel_rect().size.y <= 720.0, "the panel fits a 720 p screen")
	s._set_focus(s._rows.find(s.display))
	s.handle_key(KEY_RIGHT)
	_check(GameSettings.display == GameSettings.Display.BORDERLESS, "→ on Display picks Borderless")
	_check(s.resolution.disabled, "Resolution greys out when the game fills the screen")
	s.handle_key(KEY_LEFT)
	_check(GameSettings.display == GameSettings.Display.WINDOWED and not s.resolution.disabled, "back to Windowed")
	s._set_focus(s._rows.find(s.resolution))
	var old := GameSettings.resolution
	s.handle_key(KEY_RIGHT)
	if GameSettings.resolutions().size() > 1:
		_check(GameSettings.resolution != old, "→ on Resolution picks the next size")
	s.handle_key(KEY_ESCAPE)
	await _frames(2)
	var saved := GameSettings.resolution
	GameSettings.reset_to_defaults()
	GameSettings.load_settings()
	_check(GameSettings.resolution == saved, "the window size was saved")


func the_pad_plays_a_climb_and_takes_a_reward() -> void:
	shell.start_new_run(5)
	await _frames(3)
	var game := shell.game
	_check(game != null, "a run started")
	if game == null:
		return
	# Map: ← → pick a point, A goes (a climb if one is in reach).
	var climb: MapNode = null
	for n in game.expedition.reachable():
		if n.is_climb():
			climb = n
	_check(climb != null, "a climb is in reach")
	if climb == null:
		return
	var guard := 0
	while game.map_screen._selected != climb.id and guard < 12:
		await _pad(JOY_BUTTON_DPAD_RIGHT)
		guard += 1
	_check(game.map_screen._selected == climb.id, "the D-pad picks the climb")
	await _pad(JOY_BUTTON_A)
	await _until(func() -> bool: return game.encounter != null, 600)
	var enc = game.encounter
	_check(enc != null, "A starts the climb")
	if enc == null:
		return
	await _until(func() -> bool: return enc.hud.window_open(), MAX_FRAMES)
	_check(enc.hud.window_open(), "the climb pauses for a choice")
	var d: DecisionWindowUI = enc.hud.decision
	await _frames(2)
	_check(d.focused_id() == "continue", "the pad starts on Continue")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	var first: String = d._options[0].id
	_check(d.selected_id() == first, "→ selects the first card")
	var view: Control = d._options[0].view
	if view is CardView:
		await _frames(1)
		var tips := root.get_node("CardTips")
		_check(tips.is_showing() and tips.owner_view() == view, "the focused card shows its keyword tooltip")
		var vs: Vector2 = root.get_visible_rect().size
		var r := Rect2(tips.tip.position, tips.tip.size)
		_check(Rect2(Vector2.ZERO, vs).encloses(r), "the tooltip stays on screen")
	await _pad(JOY_BUTTON_DPAD_LEFT)
	_check(d.focused_id() == "continue", "← from the first card wraps to Continue")
	_check(d.selected_id() == "", "Continue selects nothing (A climbs on)")
	# Speed up and let a mix of A presses play the climb through.
	enc.presenter.playback_speed = 20.0
	var frames := 0
	while frames < MAX_FRAMES and game.encounter != null and not game.reward_screen.is_open():
		await process_frame
		frames += 1
		if enc.hud.window_open() and frames % 20 == 0:
			if enc.runner.window.kind == DecisionWindow.Kind.HAZARD and not enc.runner.window.acted:
				await _trigger(JOY_AXIS_TRIGGER_LEFT)  # LT: the safer route
				await _trigger(JOY_AXIS_TRIGGER_LEFT)
			else:
				await _pad(JOY_BUTTON_A)
		elif enc.is_section_over() and frames % 20 == 0:
			await _pad(JOY_BUTTON_A)
	if game.encounter == null and not game.reward_screen.is_open():
		_check(false, "the climb ended without a reward (fell?)")
		return
	_check(game.reward_screen.is_open(), "A plays the climb to the rewards")
	var rs: RewardScreen = game.reward_screen
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_check(rs._selected == 0, "→ picks the first reward")
	await _pad(JOY_BUTTON_DPAD_LEFT)
	_check(rs._selected == 3, "← wraps to the Supplies")
	var supplies := game.expedition.deck.supplies
	await _pad(JOY_BUTTON_A)
	await _until(func() -> bool: return not rs.is_open(), 300)
	_check(game.expedition.deck.supplies > supplies, "A takes the Supplies")


func arrows_then_enter_buy_at_the_trader() -> void:
	shell.start_new_run(7)
	await _frames(3)
	var game := shell.game
	var e := game.expedition
	var trader: MapNode = null
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.SHOP and not n.prev.is_empty():
			trader = n
			break
	_check(trader != null, "this mountain has a trader")
	if trader == null:
		return
	e.current_id = trader.prev[0]
	e.deck.add_supplies(400)
	game.map_screen.refresh(false)
	game.map_screen.select(trader.id)
	game.map_screen.handle_key(KEY_ENTER)
	await _until(func() -> bool: return game.trader_screen.is_open(), 300)
	var ts: TraderScreen = game.trader_screen
	# A number pick keeps Enter as "leave".
	_press(KEY_2)
	_check(ts._selected == 1, "2 picks the second card")
	# → steps to the third; A buys it.
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_check(ts._selected == 2, "→ steps along the stall")
	var before := e.deck.supplies
	await _pad(JOY_BUTTON_A)
	await _frames(2)
	if ts.choice_open():
		_press(KEY_2)
		await _frames(1)
	_check(ts.stock.sold[2], "A buys what the D-pad is on")
	_check(e.deck.supplies < before, "it was paid for")
	_check(ts.is_open(), "and the stall stays open")
	await _pad(JOY_BUTTON_A)
	await _until(func() -> bool: return not ts.is_open(), 300)
	_check(not ts.is_open(), "A with nothing picked leaves")


## A map event by controller: ↓ picks, B clears, ↓ and A take it, A leaves.
func the_pad_answers_a_map_event() -> void:
	shell.start_new_run(7)
	await _frames(3)
	var game := shell.game
	var e := game.expedition
	var ev: MapNode = null
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.EVENT and not n.prev.is_empty():
			ev = n
			break
	_check(ev != null, "this mountain has an event")
	if ev == null:
		return
	e.current_id = ev.prev[0]
	e.deck.add_supplies(100)
	game.map_screen.refresh(false)
	game.map_screen.select(ev.id)
	game.map_screen.handle_key(KEY_ENTER)
	await _until(func() -> bool: return game.event_screen.is_open(), 300)
	var es: EventScreen = game.event_screen
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(es.selected_index() == 0, "↓ picks the first choice")
	await _pad(JOY_BUTTON_B)
	_check(es.selected_index() == -1, "B clears the pick")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(es.selected_index() == 1, "↓ again steps to the second")
	await _pad(JOY_BUTTON_A)
	_check(es.is_done() and es.visit.chosen == 1, "A takes the picked choice")
	await _pad(JOY_BUTTON_A)
	await _until(func() -> bool: return not es.is_open(), 300)
	_check(not es.is_open(), "A leaves once chosen")


func y_opens_the_deck_and_b_closes_it() -> void:
	shell.start_new_run(3)
	await _frames(3)
	var game := shell.game
	await _pad(JOY_BUTTON_Y)
	_check(game.deck_editor.is_open(), "Y opens the deck on the map")
	var ed: DeckEditor = game.deck_editor
	var first = ed._selected
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	_check(ed._selected != first, "RB moves to the next card")
	await _pad(JOY_BUTTON_B)
	_check(not game.deck_editor.is_open(), "B closes it")
	await _pad(JOY_BUTTON_START)
	_check(shell.pause_menu.is_open(), "Start pauses")
	await _pad(JOY_BUTTON_START)
	_check(not shell.pause_menu.is_open(), "Start again resumes")


func card_tooltips_wait_for_the_mouse_and_follow_focus() -> void:
	shell.start_new_run(3)
	await _frames(3)
	var game := shell.game
	game.deck_editor.open(game.expedition.deck)
	await _frames(3)
	var ed: DeckEditor = game.deck_editor
	var view: CardView = null
	for item in ed._items:
		if item.view is CardView:
			view = item.view
			break
	_check(view != null, "the deck editor shows cards")
	if view == null:
		return
	var tips := root.get_node("CardTips")
	InputMode.set_device(InputMode.Device.MOUSE)
	view.force_hover(true)
	await _frames(1)
	_check(not tips.is_showing(), "under the mouse it waits a moment")
	await create_timer(0.5).timeout
	_check(tips.is_showing() and tips.owner_view() == view, "then the tooltip shows")
	var names: Array = tips.tip.keywords.map(func(k: KeywordDefinition) -> String: return k.title)
	_check(not names.is_empty(), "it lists the card's keywords")
	view.force_hover(false)
	await _frames(1)
	_check(not tips.is_showing(), "and goes when the mouse leaves")
	ed.close()
	await _frames(2)
	_check(not tips.is_showing(), "nothing left behind when the editor closes")


# ---- Helpers ---------------------------------------------------------------------

func _start() -> void:
	shell = load(GAME_SCENE).instantiate()
	root.add_child(shell)
	await _frames(3)


func _stop() -> void:
	paused = false
	shell.queue_free()
	await _frames(3)


## A controller button press and release, then a few frames for PadBridge's
## keys to land.
func _pad(button: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	root.push_input(ev)
	await _frames(2)
	var up := ev.duplicate()
	up.pressed = false
	root.push_input(up)
	await _frames(2)


func _trigger(axis: JoyAxis) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = 1.0
	root.push_input(ev)
	await _frames(2)
	var up := ev.duplicate()
	up.axis_value = 0.0
	root.push_input(up)
	await _frames(2)


func _stick_x(value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = JOY_AXIS_LEFT_X
	ev.axis_value = value
	root.push_input(ev)
	await _frames(2)
	var up := ev.duplicate()
	up.axis_value = 0.0
	root.push_input(up)
	await _frames(2)


func _press(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = true
	root.push_input(ev)
	var up := ev.duplicate()
	up.pressed = false
	root.push_input(up)


func _until(cond: Callable, max_frames: int) -> void:
	var n := 0
	while not cond.call() and n < max_frames:
		await process_frame
		n += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append("%s: %s" % [_scenario, message])
