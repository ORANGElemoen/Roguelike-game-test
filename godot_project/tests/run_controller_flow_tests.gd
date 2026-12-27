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
	# These suites cover the v0.2 climb screen, kept behind this switch until
	# their scenarios are ported to the v0.3 pitch (tests/run_pitch_flow_tests.gd).
	ExpeditionGame.use_pitch = false
	GameSettings.path = "user://test_pad_settings.cfg"
	# Profiles, run saves, progress and tips in a test folder.
	SaveProfiles.root = "user://test_pad_profiles"
	SaveProfiles.legacy_dir = "user://test_pad_legacy/"
	SaveProfiles.wipe_all()
	# Stories have their own tests; elsewhere they would wait for a key.
	StoryScene.auto_skip = true
	PlayerProfile.delete()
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
		"tooltips_close_and_turn_off",
		"side_panels_minimise_and_stay_minimised",
		"the_target_chip_opens_its_details_and_supplies_show",
		"the_pad_drops_a_card_for_stamina",
		"rb_raises_the_stakes_before_a_climb",
		"a_and_enter_explain_an_unplayable_card",
		"the_pad_walks_the_summit_log_and_picks_a_climb",
		"keys_rebind_in_controls_and_work_on_the_map",
		"the_controller_check_lights_buttons",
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
	PlayerProfile.delete()
	for p in [GameSettings.path, TutorialProgress.file()]:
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

## Settings → Controls: Enter on Deck, then G; G opens the deck on the
## map, D no longer does, and the choice is saved. Esc while waiting
## cancels; a fixed key is refused; Reset all puts D back.
func keys_rebind_in_controls_and_work_on_the_map() -> void:
	shell.menu._set_focus(shell.menu.buttons.find(shell.menu.settings_button))
	shell.menu.handle_key(KEY_ENTER)
	await _frames(2)
	var s := shell.settings
	_check(s.controls_button != null and s.controls_button.position.y >= s.jeff_bubbles.position.y, "Settings has a Controls plaque under the rows")
	s._set_focus(s._rows.find(s.controls_button))
	_press(KEY_ENTER)
	await _frames(2)
	var c := s.controls
	_check(c.is_open(), "Controls opens")
	var deck_row := -1
	for i in KeyBindings.listed().size():
		if KeyBindings.listed()[i][0] == &"deck":
			deck_row = i
	while c._focus != deck_row:
		_press(KEY_DOWN)
		await _frames(1)
	_press(KEY_ENTER)
	await _frames(1)
	_check(c.waiting == deck_row, "Enter waits for a key")
	_press(KEY_ESCAPE)
	await _frames(1)
	_check(c.waiting < 0 and c.is_open(), "Esc cancels the wait, not the panel")
	_press(KEY_ENTER)
	await _frames(1)
	_press(KEY_UP)
	await _frames(1)
	_check(c.waiting == deck_row and KeyBindings.key_for(&"deck") == KEY_D, "an arrow can't be a binding")
	_press(KEY_G)
	await _frames(2)
	_check(KeyBindings.key_for(&"deck") == KEY_G, "G is the deck key now")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not c.is_open() and s.is_open(), "Esc closes Controls back to Settings")
	_press(KEY_ESCAPE)
	await _frames(2)
	var cfg := ConfigFile.new()
	cfg.load(GameSettings.path)
	_check(int(cfg.get_value("keys", "deck", 0)) == KEY_G, "the binding is saved")
	await shell.start_new_run(3)
	await _frames(3)
	var game := shell.game
	_press(KEY_D)
	await _frames(3)
	_check(not game.deck_editor.is_open(), "D no longer opens the deck")
	_press(KEY_G)
	await _frames(3)
	_check(game.deck_editor.is_open(), "G opens the deck")
	_check(String(game.map_screen._hint_text()).contains("G deck"), "the map's hint names G")
	_press(KEY_ESCAPE)
	await _frames(2)
	KeyBindings.reset_all()
	_check(KeyBindings.key_for(&"deck") == KEY_D and not KeyBindings.has_custom(), "Reset all puts D back")


## The controller check: no pad here, so it says so; the pad's buttons
## still work the panel (the D-pad moves, B goes back).
func the_controller_check_lights_buttons() -> void:
	shell.menu._set_focus(shell.menu.buttons.find(shell.menu.settings_button))
	shell.menu.handle_key(KEY_ENTER)
	await _frames(2)
	var s := shell.settings
	s.open_controls()
	await _frames(2)
	var c := s.controls
	_check(c.tester.is_visible_in_tree(), "the controller check shows")
	_check(PadTester.pad() == -1, "no controller is connected in the test")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(c._focus == 1, "the D-pad moves down the keys")
	await _pad(JOY_BUTTON_B)
	_check(not c.is_open() and s.is_open(), "B goes back to Settings")
	KeyBindings.reset_all()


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
	await _pad(JOY_BUTTON_DPAD_DOWN)  # Master volume is the first row, Music the second
	await _stick_x(-1.0)
	_check(GameSettings.music_volume < before, "the stick pushed left turns the music down")
	await _pad(JOY_BUTTON_B)
	_check(not shell.settings.is_open() and shell.menu.accepting_input, "B closes Settings")


## Progress and the run setup by pad: the D-pad steps through the flags,
## B goes back; with a grade open, A on Start run opens the setup, the
## D-pad picks a grade and A begins the climb.
func the_pad_walks_the_summit_log_and_picks_a_climb() -> void:
	var menu := shell.menu
	var guard := 0
	while menu.buttons[menu._focus] != menu.progress_button and guard < 10:
		await _pad(JOY_BUTTON_DPAD_DOWN)
		guard += 1
	await _pad(JOY_BUTTON_A)
	_check(shell.progress.is_open(), "A opens Progress")
	_check(shell.progress.back_button.subtitle == InputMode.pad_name("back"), "the hint names the pad's button")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_check(shell.progress.selected == 0, "the D-pad steps to the first flag")
	await _pad(JOY_BUTTON_B)
	_check(not shell.progress.is_open() and menu.accepting_input, "B goes back to the menu")
	shell.profile.highest_grade = 1
	while menu.buttons[menu._focus] != menu.start_button and guard < 20:
		await _pad(JOY_BUTTON_DPAD_UP)
		guard += 1
	await _pad(JOY_BUTTON_A)
	_check(shell.run_setup.is_open(), "A on Start run opens the setup once a grade is open")
	await _pad(JOY_BUTTON_DPAD_UP)
	await _pad(JOY_BUTTON_DPAD_UP)
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_check(shell.run_setup.chosen_grade() == 1, "the D-pad picks Grade I")
	await _pad(JOY_BUTTON_A)
	await _frames(3)
	_check(shell.game != null and shell.game.expedition.grade == 1, "A begins the climb at Grade I")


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
	await shell.start_new_run(5)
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
	await shell.start_new_run(7)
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
	# LT opens Sharpen a card; B backs out of it.
	await _trigger(JOY_AXIS_TRIGGER_LEFT)
	_check(ts.pack_open() and ts.pack_picker().mode == PackPicker.Mode.SHARPEN, "LT opens Sharpen a card")
	await _pad(JOY_BUTTON_B)
	_check(not ts.pack_open() and ts.is_open(), "B goes back to the stall")
	_check(ts._selected < 0, "nothing picked after the purchase")
	await _pad(JOY_BUTTON_A)
	await _until(func() -> bool: return not ts.is_open(), 300)
	_check(not ts.is_open(), "A with nothing picked leaves")


## A map event by controller: ↓ picks, B clears, ↓ and A take it, A leaves.
func the_pad_answers_a_map_event() -> void:
	await shell.start_new_run(7)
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
	await shell.start_new_run(3)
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
	await shell.start_new_run(3)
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
	_check(tips.is_showing(), "it lingers a moment so the mouse can reach it")
	await create_timer(0.5).timeout
	_check(not tips.is_showing(), "and goes when the mouse leaves")
	ed.close()
	await _frames(2)
	_check(not tips.is_showing(), "nothing left behind when the editor closes")


func tooltips_close_and_turn_off() -> void:
	await shell.start_new_run(3)
	await _frames(3)
	var game := shell.game
	game.deck_editor.open(game.expedition.deck)
	await _frames(3)
	var ed: DeckEditor = game.deck_editor
	var view: CardView = ed._items[0].view
	var tips := root.get_node("CardTips")
	InputMode.set_device(InputMode.Device.MOUSE)
	view.force_hover(true)
	await create_timer(0.5).timeout
	_check(tips.is_showing(), "the tooltip is up")
	# Click its ×.
	var tip: KeywordTooltip = tips.tip
	_click(tip.global_position + KeywordTooltip.CLOSE.get_center())
	await _frames(2)
	_check(not tips.is_showing(), "× closes it")
	view.force_hover(true)
	await create_timer(0.5).timeout
	_check(not tips.is_showing(), "a closed tooltip stays away while the card is still under the mouse")
	view.force_hover(false)
	await _frames(1)
	view.force_hover(true)
	await create_timer(0.5).timeout
	_check(tips.is_showing(), "and comes back on the next visit")
	# "Don't show tips" turns them off, like the setting.
	_click(tip.global_position + tip._never_rect().get_center())
	await _frames(2)
	_check(not GameSettings.card_tips, "Don't show tips turns them off")
	_check(not tips.is_showing(), "and closes it")
	view.force_hover(false)
	await _frames(1)
	view.force_hover(true)
	await create_timer(0.5).timeout
	_check(not tips.is_showing(), "no tooltips while they're off")
	view.force_hover(false)
	ed.close()
	await _frames(2)
	# Back on in Settings.
	GameSettings.reset_to_defaults()
	GameSettings.set_card_tips(false)
	shell.open_pause()
	await _frames(2)
	shell.open_settings(true)
	await _frames(2)
	var s := shell.settings
	_check(s.is_open(), "Settings opens from the pause menu")
	s._set_focus(s._rows.find(s.tips))
	_check(s.tips.value < 0.5, "the Card tooltips row reads Off")
	s.handle_key(KEY_RIGHT)
	_check(GameSettings.card_tips, "Card tooltips On in Settings turns them back on")
	s.handle_key(KEY_ESCAPE)
	await _frames(2)
	shell.close_pause()
	await _frames(2)


func side_panels_minimise_and_stay_minimised() -> void:
	await shell.start_new_run(5)
	await _frames(3)
	var game := shell.game
	await _enter_first_climb(game)
	var enc = game.encounter
	_check(enc != null, "a climb opened")
	if enc == null:
		return
	await _until(func() -> bool: return enc.hud.window_open(), MAX_FRAMES)
	await _frames(15)
	var panels: Array = enc.hud.decision.side_panels()
	var ahead: InfoPanel = panels[0]
	var preview: InfoPanel = panels[1]
	var tall := ahead.size.y
	# Click the left panel's title bar.
	_click(ahead.global_position + Vector2(120, 22))
	await _frames(2)
	_check(ahead.collapsed, "clicking the title bar minimises the panel")
	_check(ahead.size.y < tall * 0.6, "it shrinks to its title")
	_check(GameSettings.is_panel_collapsed("ahead"), "and that is remembered")
	_click(ahead.global_position + Vector2(120, 22))
	await _frames(2)
	_check(not ahead.collapsed, "a second click opens it again")
	# H (LS on a pad) folds both, and again opens both.
	await _pad(JOY_BUTTON_LEFT_STICK)
	_check(ahead.collapsed and preview.collapsed, "LS minimises both side panels")
	# The next pause keeps them minimised.
	enc.presenter.playback_speed = 20.0
	await _pad(JOY_BUTTON_A)
	await _until(func() -> bool: return not enc.hud.window_open(), 600)
	await _until(func() -> bool: return enc.hud.window_open() or enc.is_section_over(), MAX_FRAMES)
	if enc.hud.window_open():
		_check(ahead.collapsed and preview.collapsed, "the next pause keeps them minimised")
		await _pad(JOY_BUTTON_LEFT_STICK)
		_check(not ahead.collapsed and not preview.collapsed, "LS again opens both")
	GameSettings.reset_to_defaults()
	GameSettings.save_settings()


## Stage 4: in a pause, pick a card on the D-pad and X drops it for +5
## Stamina; a second drop in the same pause is refused; C does it on keys.
## Stage 5: before the first move, RB (B on keys) raises the stakes: the
## target goes up a quarter, once.
func rb_raises_the_stakes_before_a_climb() -> void:
	await shell.start_new_run(5)
	await _frames(3)
	var game := shell.game
	await _enter_first_climb(game)
	var enc = game.encounter
	_check(enc != null, "a climb opened")
	if enc == null:
		return
	await _until(func() -> bool: return enc.hud.window_open(), MAX_FRAMES)
	await _frames(15)
	var runner: EncounterRunner = enc.runner
	var before := runner.target_points
	_check(enc.hud.decision.stakes_offered(), "the stakes plaque shows before the climb")
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	await _frames(4)
	_check(runner.stakes_raised, "RB raised the stakes")
	_check(runner.target_points == roundi(before * EncounterRunner.STAKES_FACTOR / 10.0) * 10, "the target went up a quarter (%d to %d)" % [before, runner.target_points])
	_check(not enc.hud.decision.stakes_offered(), "and the plaque goes")


func the_pad_drops_a_card_for_stamina() -> void:
	await shell.start_new_run(5)
	await _frames(3)
	var game := shell.game
	await _enter_first_climb(game)
	var enc = game.encounter
	_check(enc != null, "a climb opened")
	if enc == null:
		return
	await _until(func() -> bool: return enc.hud.window_open(), MAX_FRAMES)
	await _frames(15)
	var runner: EncounterRunner = enc.runner
	runner.state.stamina = 50
	enc.hud.refresh_window()
	await _frames(2)
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_check(enc.hud.decision.selected_id() == "q", "the D-pad picks the first card")
	_check(enc.hud.decision.can_drop_selected(), "it can be dropped")
	var card: CardDefinition = runner.active_cards[0]
	await _pad(JOY_BUTTON_X)
	await _frames(40)
	_check(runner.was_dropped(card), "X dropped the picked card")
	_check(runner.state.stamina == 50 + EncounterRunner.DROP_STAMINA, "+5 Stamina (got %d)" % runner.state.stamina)
	_check(enc.hud.decision.is_open(), "the pause stays open")
	InputMode.set_device(InputMode.Device.MOUSE)
	enc.hud.decision.key_option("w")
	await _frames(2)
	_check(not enc.hud.decision.can_drop_selected(), "one drop a pause")
	await _press(KEY_C)
	await _frames(20)
	_check(not runner.was_dropped(runner.active_cards[1]), "C refuses a second drop")


## A (Enter) on a picked card that can't be played says why and shakes it,
## on the pad and on the keys, and never quietly does nothing.
func a_and_enter_explain_an_unplayable_card() -> void:
	await shell.start_new_run(5)
	await _frames(3)
	var game := shell.game
	await _enter_first_climb(game)
	var enc = game.encounter
	_check(enc != null, "a climb opened")
	if enc == null:
		return
	await _until(func() -> bool: return enc.hud.window_open(), MAX_FRAMES)
	await _frames(15)
	var runner: EncounterRunner = enc.runner
	var d: DecisionWindowUI = enc.hud.decision
	runner.state.stamina = 0
	enc.hud.refresh_window()
	await _frames(2)
	var at := -1
	for i in d._options.size():
		var opt: Dictionary = d._options[i]
		if int(opt.choice) == EncounterForecast.Choice.ACTIVE_CARD and not opt.view.get("playable"):
			at = i
			break
	_check(at >= 0, "with no Stamina a hand card can't be played")
	if at < 0:
		return
	var said: Array[String] = []
	d.message.connect(func(t: String) -> void: said.append(t))
	for i in at + 1:
		await _pad(JOY_BUTTON_DPAD_RIGHT)
	var id: String = d._options[at].id
	_check(d.selected_id() == id, "the D-pad picks the unplayable card")
	var card: CardDefinition = d._options[at].card
	var home: Vector2 = d._options[at].view.get("home")
	await _pad(JOY_BUTTON_A)
	_check(said.size() == 1 and said[0].strip_edges() != "", "A says why it can't be played (said %s)" % [said])
	_check(not runner.is_active_used(card) and d.is_open(), "A didn't play it or climb on")
	var shook := false
	for f in 12:
		await process_frame
		shook = shook or d._options[at].view.get("home") != home
	_check(shook, "A shakes the card")
	InputMode.set_device(InputMode.Device.KEYBOARD)
	_press(KEY_ENTER)
	await _frames(2)
	_check(said.size() == 2 and said[1].strip_edges() != "", "Enter says why too (said %s)" % [said])
	_check(not runner.is_active_used(card) and d.is_open() and d.selected_id() == id, "Enter keeps the pause and the pick")
	# Enter again while a played card is still flying: it waits for the
	# card to land, then says the card was used (it never plays twice).
	runner.state.stamina = 99
	runner.state.momentum = 99
	enc.hud.refresh_window()
	await _frames(2)
	var play := ""
	for opt in d._options:
		if int(opt.choice) == EncounterForecast.Choice.ACTIVE_CARD and opt.view.get("playable"):
			play = opt.id
			break
	_check(play != "", "with Stamina and Momentum a card can be played")
	if play == "":
		return
	d.key_option(play)
	var played: CardDefinition = d._option(play).card
	said.clear()
	_press(KEY_ENTER)
	await process_frame
	_press(KEY_ENTER)
	await _until(func() -> bool: return not d._busy, 600)
	await _frames(2)
	_check(runner.is_active_used(played), "the first Enter played the card")
	_check(said.size() == 1 and said[0].strip_edges() != "", "the Enter pressed mid-flight answered once it landed (said %s)" % [said])
	_check(d.is_open(), "and it didn't climb on")


func the_target_chip_opens_its_details_and_supplies_show() -> void:
	await shell.start_new_run(5)
	await _frames(3)
	var game := shell.game
	game.expedition.deck.add_supplies(42)
	await _enter_first_climb(game)
	var enc = game.encounter
	if enc == null:
		_check(false, "a climb opened")
		return
	await _frames(5)
	var top: TopHud = enc.hud.top
	_check(top.supplies == game.expedition.deck.supplies, "the climb HUD shows the Supplies carried")
	_check(top.supplies_rect().size.x > 0.0, "with its crate")
	_check(top.supplies_rect().end.x <= top.combo.position.x + top.combo.size.x - 150.0, "clear of the score")
	var chip := top.target_rect()
	_check(chip.size.x > 0.0, "the climb has a target chip")
	_click(top.global_position + chip.get_center())
	await _frames(2)
	_check(enc.hud.target_details_open(), "clicking the target chip opens its details")
	var rows: Array = enc.hud.target_panel.rows
	_check(rows.size() >= 3 and String(rows[1][2]) == UIStyle.thousands(top.target), "it shows the target to meet")
	_check(rows.size() >= 3 and String(rows[2][2]) == UIStyle.thousands(ceili(top.target * RewardGenerator.OUTSTANDING_TARGET_RATIO)), "and the score to beat for the best rewards")
	_click(enc.hud.target_panel.global_position + Vector2(100, 40))
	await _frames(2)
	_check(not enc.hud.target_details_open(), "clicking the details closes them")
	await _pad(JOY_BUTTON_RIGHT_STICK)
	_check(enc.hud.target_details_open(), "RS opens them")
	await _pad(JOY_BUTTON_B)
	_check(not enc.hud.target_details_open(), "B closes them before anything else")
	_check(not shell.pause_menu.is_open(), "without pausing")


# ---- Helpers ---------------------------------------------------------------------

func _enter_first_climb(game) -> void:
	for n in game.expedition.reachable():
		if n.is_climb():
			game.map_screen.select(n.id)
			game.map_screen.handle_key(KEY_ENTER)
			break
	await _until(func() -> bool: return game.encounter != null and not _loading_busy(), 600)


func _click(at: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	# Headless windows are tiny; these coordinates are the viewport's own.
	root.push_input(mv, true)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = at
	ev.global_position = at
	ev.pressed = true
	root.push_input(ev, true)
	var up := ev.duplicate()
	up.pressed = false
	root.push_input(up, true)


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
		# Frames spent behind a loading screen don't count.
		if not _loading_busy():
			n += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame
	await _settle_loading()


## Waits while a loading screen is up (Start run, Load save, a climb, back
## to the map), up to 15 seconds.
func _settle_loading() -> void:
	var t := Time.get_ticks_msec()
	while _loading_busy() and Time.get_ticks_msec() - t < 15000:
		await process_frame


func _loading_busy() -> bool:
	if shell == null or not is_instance_valid(shell):
		return false
	return shell._starting or (shell.loading != null and shell.loading.is_busy())


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append("%s: %s" % [_scenario, message])
