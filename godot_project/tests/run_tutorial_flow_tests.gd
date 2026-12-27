extends SceneTree
## Tutorial flow tests: How to play and the guided climb, played by key in
## the real main scene (GameShell), the way a new player would.
##
##   godot --headless --script res://tests/run_tutorial_flow_tests.gd
##
## Exit code 0 = all passed. Uses test files in user://, so the player's own
## save, settings and tutorial progress are never touched.

const MAX_FRAMES := 30000

var shell: GameShell
var failures: PackedStringArray = []
var _scenario: String = ""
var _total := 0
## Lessons the coach showed during the scenario, in order.
var _shown: Array[StringName] = []
## Focus rects seen per tip focus while a lesson showed.
var _focus_seen: Dictionary = {}


func _initialize() -> void:
	# These suites cover the v0.2 climb screen, kept behind this switch until
	# their scenarios are ported to the v0.3 pitch (tests/run_pitch_flow_tests.gd).
	ExpeditionGame.use_pitch = false
	GameSettings.path = "user://test_tutorial_settings.cfg"
	# Profiles, run saves, progress and tips in a test folder.
	SaveProfiles.root = "user://test_tutorial_profiles"
	SaveProfiles.legacy_dir = "user://test_tutorial_legacy/"
	SaveProfiles.wipe_all()
	# Stories have their own tests; elsewhere they would wait for a key.
	StoryScene.auto_skip = true
	PlayerProfile.delete()
	_run.call_deferred()


func _run() -> void:
	for name in [
		"how_to_play_opens_from_the_main_menu",
		"how_to_play_opens_from_the_pause_menu",
		"the_guided_climb_teaches_every_moment",
		"tips_off_stops_the_coach_and_a_saved_guided_run_keeps_its_tips",
		"a_normal_run_shows_no_tips",
		"the_v03_guided_climb_teaches_its_moments",
		"esc_closes_the_map_and_the_deck_before_it_pauses",
	]:
		_total += 1
		_scenario = name
		var before := failures.size()
		RunSave.delete()
		TutorialProgress.delete()
		await _start()
		await call(name)
		ExpeditionGame.use_pitch = false
		await _stop()
		if failures.size() == before:
			print("  PASS  tutorial::%s" % name)
	RunSave.delete()
	TutorialProgress.delete()
	if FileAccess.file_exists(GameSettings.path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.path))
	for f in failures:
		printerr("  FAIL  tutorial::%s" % f)
	var seen := {}
	for f in failures:
		seen[f.get_slice(":", 0)] = true
	print("\n%d tutorial flow tests, %d failed" % [_total, seen.size()])
	quit(1 if seen.size() > 0 else 0)


# ---- Scenarios ---------------------------------------------------------------------

func how_to_play_opens_from_the_main_menu() -> void:
	var menu := shell.menu
	var idx := menu.buttons.find(menu.how_button)
	_check(idx == 2, "How to play sits under Load save")
	menu.handle_key(KEY_DOWN)
	_check(menu._focus == idx, "↓ reaches How to play (Load save is greyed out and skipped)")
	menu.handle_key(KEY_ENTER)
	await _frames(2)
	var h := shell.how_to
	_check(h.is_open() and h.visible, "Enter opens How to play")
	_check(not menu.accepting_input, "the menu waits under it")
	_check(h.offers_guided and h.guided_button.visible, "the guided climb is offered")
	_check(h.page_index == 0 and h.page_text().contains("summit"), "it opens on the goal")
	var titles: Array[String] = []
	for p in h.pages:
		titles.append(String(p.title))
	_check(h.pages.size() == TutorialPages.guide().size() and h.pages.size() >= 12, "every page is listed (%d)" % h.pages.size())
	_check(h.picture_shown() and h.picture_marks().size() >= 2, "the goal page shows its picture with marks")
	h.handle_key(KEY_DOWN)
	_check(h.page_index == 1 and h.page_text().contains("glow"), "↓ shows the route map page")
	_check(h.picture_shown(), "the route map page shows its picture")
	# The picture sits beside the text, inside the panel, and doesn't cover it.
	var pr := h._picture.get_global_rect()
	var tr := h._page_text.get_global_rect()
	var panel := Rect2(h.global_position + h.panel_rect().position, h.panel_rect().size)
	_check(panel.encloses(pr) and panel.encloses(tr), "picture and text fit in the panel")
	_check(not pr.intersects(tr), "the picture doesn't cover the text")
	_check(h._picture.picture_rect().size.x >= 380.0, "the picture is big enough to read (%d wide)" % int(h._picture.picture_rect().size.x))
	# V shows it bigger; V or Esc goes back to the page, Esc again closes.
	_press(KEY_V)
	await _frames(2)
	_check(h.zoom_open() and h._zoom_picture.picture_rect().size.x > h._picture.picture_rect().size.x * 1.5, "V shows the picture bigger")
	h.handle_key(KEY_DOWN)
	_check(h.zoom_open() and h.page_index == 2 and h._zoom_picture.texture == h._picture.texture, "↓ in the big view moves to the next page's picture")
	h.handle_key(KEY_UP)
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not h.zoom_open() and h.is_open(), "Esc leaves the big view first")
	h._picture.enlarge_requested.emit()
	_check(h.zoom_open(), "clicking the picture shows it bigger")
	h.handle_key(KEY_V)
	_check(not h.zoom_open(), "V again goes back")
	for i in h.pages.size():
		h._show_page(i)
		_check(h.picture_shown(), "page %s shows its picture" % h.pages[i].id)
	h._show_page(1)
	for i in 30:
		h.handle_key(KEY_DOWN)
	_check(h.page_index == h.pages.size() - 1, "↓ stops on the last page")
	h.handle_key(KEY_UP)
	_check(h.page_index == h.pages.size() - 2, "↑ goes back a page")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not h.is_open(), "Esc closes it")
	_check(menu.accepting_input and shell.game == null, "back on the main menu")


func how_to_play_opens_from_the_pause_menu() -> void:
	await shell.start_new_run(3)
	await _frames(3)
	await _wait(func() -> bool: return shell._map_idle())
	shell.open_pause()
	_check(shell.pause_menu.is_open(), "the pause menu opens")
	_check(shell.pause_menu.buttons[2].text == "HOW TO PLAY", "How to play is in the pause menu")
	shell.pause_menu.handle_key(KEY_DOWN)
	shell.pause_menu.handle_key(KEY_DOWN)
	shell.pause_menu.handle_key(KEY_ENTER)
	await _frames(2)
	var h := shell.how_to
	_check(h.is_open() and not shell.pause_menu.visible, "How to play opens over the paused game")
	_check(not h.offers_guided and not h.guided_button.visible, "no guided climb mid-run")
	_check(paused, "the game stays paused")
	h.handle_key(KEY_ENTER)
	await _frames(2)
	_check(shell.game != null and shell.game.expedition.seed == 3, "Enter doesn't start another run")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not h.is_open() and shell.pause_menu.is_open() and shell.pause_menu.visible, "Esc goes back to the pause menu")
	shell.pause_menu.handle_key(KEY_ESCAPE)
	await _frames(2)
	_check(not paused, "Esc again resumes")


## The guided climb from How to play: every moment of the first climb, the
## reward and the way back to the mountain gets its lesson, each once, with
## the game paused under it and the right part of the screen lit up.
func the_guided_climb_teaches_every_moment() -> void:
	shell.coach.settle = 0.05
	shell.coach.lesson_shown.connect(_on_lesson_shown)
	shell.open_how_to(false)
	await _frames(2)
	shell.how_to.handle_key(KEY_ENTER)
	await _frames(3)
	_check(shell.game != null, "Enter on How to play starts the guided climb")
	if shell.game == null:
		return
	_check(not shell.how_to.is_open(), "How to play closes")
	_check(shell.game.expedition.seed == GameShell.GUIDED_SEED, "it plays the guided mountain")
	_check(shell.coach.active, "the coach is on")
	_check(TutorialProgress.guided_seed == GameShell.GUIDED_SEED, "the guided seed is remembered")
	await _wait(func() -> bool: return shell.coach.is_showing())
	_check(shell.coach.lesson_id == &"map_first", "the map lesson shows first")
	_check(paused, "the game is paused under a tip")
	_check(not shell.can_pause(), "Esc can't open the pause menu over a tip")
	_check(shell.coach.current_tip().title == "WELCOME TO THE MOUNTAIN", "it starts with a welcome")
	var tips: int = TutorialPages.lessons()[&"map_first"].size()
	for i in tips - 1:
		_press(KEY_ENTER)
		await _frames(1)
		_check(shell.coach.is_showing() and shell.coach.tip_index == i + 1, "Enter moves to tip %d" % (i + 2))
		if shell.coach.current_tip().focus != &"":
			_check(shell.coach._focus.has_area(), "tip %s lights up its part of the map" % shell.coach.current_tip().title)
	_press(KEY_ENTER)
	await _frames(2)
	_check(not shell.coach.is_showing() and not paused, "the last Enter closes the lesson and the game goes on")
	_check(TutorialProgress.has_seen(&"map_first"), "the lesson is marked seen")
	await _frames(10)
	_check(not shell.coach.is_showing(), "a seen lesson doesn't show again")
	# Climb, read every tip with Enter, until back on the mountain.
	await _enter_first_climb()
	await _play_until(func() -> bool: return TutorialProgress.has_seen(&"map_back") and not shell.coach.is_showing())
	for id in [&"climb_first", &"climbing_first", &"hazard_first", &"ledge_first", &"top_out", &"reward_first", &"map_back"]:
		_check(id in _shown, "the %s lesson showed" % id)
		_check(_shown.count(id) <= 1, "the %s lesson showed once" % id)
	_check(_shown.find(&"climb_first") < _shown.find(&"hazard_first"), "the climb lesson comes before the hazard")
	for focus in [&"hud_header", &"hud_grip", &"hud_stamina", &"hud_momentum", &"hud_score", &"window_ahead", &"window_hand", &"window_preview", &"hud_row", &"hud_result", &"map_top", &"map_legend"]:
		_check(_focus_seen.get(focus, false), "the %s tip lit up its part of the screen" % focus)
	_check(TutorialProgress.core_done, "the core of the tutorial is done")
	_check(shell.coach.active, "the coach stays on for later firsts")
	# The deck editor's first opening has its own lesson.
	shell.game.map_screen.handle_key(KEY_D)
	await _wait(func() -> bool: return shell.coach.is_showing())
	_check(shell.coach.lesson_id == &"deck_first", "opening the deck shows the deck lesson")
	shell.coach.handle_key(KEY_ESCAPE)
	await _frames(2)
	_check(not shell.coach.is_showing() and not paused, "Esc closes a lesson early")
	shell.game.deck_editor.close()
	await _frames(3)
	# A trader's first visit too.
	var stock := shell.game.expedition.trader_stock(shell.game.expedition.map.nodes[0], CardPool.load_all())
	shell.game.trader_screen.open(shell.game.expedition, stock)
	await _wait(func() -> bool: return shell.coach.is_showing())
	_check(shell.coach.lesson_id == &"trader_first", "a trader shows the trader lesson")
	shell.coach.handle_key(KEY_ENTER)
	await _frames(2)
	_check(not shell.coach.is_showing(), "a one-tip lesson closes on Enter")
	shell.game.trader_screen.close()
	await _frames(2)
	# Leaving the run stops the coach.
	shell.back_to_menu()
	await _frames(2)
	_check(not shell.coach.active, "back on the menu the coach stops")


func tips_off_stops_the_coach_and_a_saved_guided_run_keeps_its_tips() -> void:
	shell.coach.settle = 0.05
	await shell.start_guided_run()
	await _wait(func() -> bool: return shell.coach.is_showing())
	shell.coach.next_tip()
	shell.coach.next_tip()
	shell.coach.next_tip()
	shell.coach.next_tip()
	await _frames(2)
	_check(not shell.coach.is_showing(), "the map lesson closed")
	# Save and quit from the map, then load: the guided run keeps its tips.
	shell.open_pause()
	shell.pause_menu.handle_key(KEY_UP)
	shell.pause_menu.handle_key(KEY_ENTER)
	await _frames(3)
	_check(shell.game == null, "saved and quit to the menu")
	_check(not shell.coach.active, "no coach on the menu")
	_check(await shell.load_saved_run(), "the guided run loads")
	await _frames(3)
	_check(shell.coach.active, "a loaded guided run keeps its tips")
	await _frames(20)
	_check(not shell.coach.is_showing(), "the map lesson it already showed stays seen")
	await _enter_first_climb()
	await _wait(func() -> bool: return shell.coach.is_showing())
	_check(shell.coach.lesson_id == &"climb_first", "the next lesson comes at the first decision")
	_press(KEY_X)
	await _frames(2)
	_check(not shell.coach.is_showing() and not shell.coach.active, "X turns tips off")
	_check(not paused, "and the game goes on")
	_check(TutorialProgress.tips_off, "tips off is remembered")
	_check(not TutorialProgress.is_guided(GameShell.GUIDED_SEED), "a saved guided run with tips off loads without them")


func a_normal_run_shows_no_tips() -> void:
	shell.coach.settle = 0.05
	await shell.start_new_run(GameShell.GUIDED_SEED)
	await _frames(3)
	_check(not shell.coach.active, "Start run has no coach, even on the same mountain")
	await _frames(30)
	_check(not shell.coach.is_showing(), "no tips on the map")
	await _enter_first_climb()
	await _frames(60)
	_check(not shell.coach.is_showing(), "no tips in the climb")


# ---- Helpers ---------------------------------------------------------------------------

## In the whole game (menu, saves, pause): Esc over the look at the map, the
## deck or the piles goes back; only then does it pause.
func esc_closes_the_map_and_the_deck_before_it_pauses() -> void:
	ExpeditionGame.use_pitch = true
	shell.profile.pitch_lesson_done = true
	await shell.start_new_run(31)
	await _frames(3)
	var game := shell.game
	_press(KEY_D)
	await _frames(2)
	_check(game.pitch_deck_view.is_open(), "D on the map opens the deck")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not game.pitch_deck_view.is_open() and not shell.pause_menu.is_open(), "Esc closes it without pausing")
	await _enter_first_climb()
	await _wait(func() -> bool: return game.encounter is PitchScreen and not shell.loading.is_showing())
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	await _wait(func() -> bool: return enc.runner.turn >= 1 and not enc.in_motion())
	_press(KEY_M)
	await _wait(func() -> bool: return game.peeking, 60)
	_check(game.peeking, "M shows the map in the climb")
	_check(not shell.menu_plaque.visible, "with no Menu plaque in the way")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not game.peeking and enc.visible and not shell.pause_menu.is_open(), "Esc goes back to the climb without pausing")
	_press(KEY_D)
	await _frames(2)
	_check(enc.pile_view.is_open(), "D shows the deck in the climb")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not enc.pile_view.is_open() and not shell.pause_menu.is_open(), "Esc closes it without pausing")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(shell.pause_menu.is_open(), "and Esc in the climb still pauses")
	_press(KEY_ESCAPE)
	await _frames(2)
	# Quitting while the map is up frees everything cleanly.
	_press(KEY_M)
	await _frames(3)
	_check(game.peeking, "the map again")
	shell.back_to_menu()
	await _frames(4)
	_check(shell.game == null, "and the run closes from there")


## v0.3: How to play shows the turn-based pages, and the guided climb
## teaches the map, the first pitch's turn (even on a profile that has had
## it), the pick, the deck, Prue, the rock bands and the gear rack.
func the_v03_guided_climb_teaches_its_moments() -> void:
	ExpeditionGame.use_pitch = true
	shell.profile.pitch_lesson_done = true
	shell.coach.settle = 0.05
	shell.coach.lesson_shown.connect(_on_lesson_shown)
	shell.open_how_to(false)
	await _frames(2)
	_check(shell.how_to.pages.size() == TutorialPages.pitch_guide().size(), "How to play lists the v0.3 pages")
	_check(shell.how_to.pages[2].id == &"turn", "the third page is the turn")
	shell.how_to.handle_key(KEY_ENTER)
	await _frames(3)
	if shell.game == null:
		_check(false, "the guided climb didn't start")
		return
	_check(shell.game.expedition.pitch_mode, "the guided climb is a v0.3 run")
	await _wait(func() -> bool: return shell.coach.is_showing())
	_check(shell.coach.lesson_id == &"map_first", "the map lesson shows first")
	_check(shell.coach.current_tip().title == "WELCOME TO OLD TALLY", "with v0.3's welcome")
	while shell.coach.is_showing():
		_press(KEY_ENTER)
		await _frames(1)
	await _enter_first_climb()
	await _wait(func() -> bool: return shell.game.encounter is PitchScreen)
	var enc := shell.game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	await _wait(func() -> bool: return enc.runner != null and enc.runner.turn >= 1)
	_check(enc.lesson_step == 0, "the guided climb's first pitch teaches the turn, though this profile had that lesson")
	_check(shell.coach.moment() == &"", "the coach waits while the pitch's own lesson runs")
	enc.auto_play = true
	enc.auto_delay = 0.0
	enc._bot = PitchBot.new(PitchBot.Style.SKILLED, enc.pitch.seed)
	enc._autoplay.call_deferred()
	await _play_pitch_until(func() -> bool: return TutorialProgress.has_seen(&"map_back") and not shell.coach.is_showing())
	for id in [&"map_first", &"pick_first", &"map_back"]:
		_check(id in _shown, "the %s lesson showed" % id)
		_check(_shown.count(id) <= 1, "the %s lesson showed once" % id)
	_check(TutorialProgress.core_done, "the core of the tutorial is done")
	var game := shell.game
	# The deck view's first opening.
	game.map_screen.handle_key(KEY_D)
	await _wait(func() -> bool: return shell.coach.is_showing())
	_check(shell.coach.lesson_id == &"deck_first", "D shows the deck lesson")
	shell.coach.handle_key(KEY_ESCAPE)
	await _frames(2)
	game.pitch_deck_view.close()
	await _frames(3)
	# Prue's first stall.
	var shop: MapNode = null
	for n in game.expedition.map.nodes:
		if n.kind == MapNode.Kind.SHOP:
			shop = n
			break
	game._visit_prue(shop)
	await _wait(func() -> bool: return shell.coach.is_showing())
	_check(shell.coach.lesson_id == &"trader_first", "Prue's stall shows its lesson")
	shell.coach.handle_key(KEY_ENTER)
	await _frames(2)
	_press(KEY_ESCAPE)
	await _wait(func() -> bool: return not game.pick_screen.is_open())
	game.map_screen.accepting_input = true  # visit_trader's caller hands the map back
	await _frames(20)
	# The second pitch, with gear on the rack: the rock bands, Flow, the count, the rack.
	game.expedition.add_gear(&"chalk_bag")
	await _wait(func() -> bool: return shell._map_idle())
	await _enter_first_climb()
	await _play_pitch_until(func() -> bool: return TutorialProgress.has_seen(&"gear_first") and not shell.coach.is_showing())
	_check(_shown.find(&"pitch_second") >= 0 and _shown.find(&"pitch_second") < _shown.find(&"gear_first"), "the rock band lesson, then the rack")
	for focus in [&"map_legend", &"map_top", &"pitch_wall", &"pitch_stats", &"pitch_count", &"pitch_rack", &"pick_cards"]:
		_check(_focus_seen.get(focus, false), "the %s tip lit up its part of the screen" % focus)
	for id in TutorialPages.PITCH_LESSON_ORDER:
		_check(id in _shown, "every v0.3 lesson showed (%s)" % id)
	shell.back_to_menu()
	await _frames(2)


## Reads every tip, lets the bot play pitches, skips picks, until [param done].
func _play_pitch_until(done: Callable) -> void:
	var frames := 0
	while frames < MAX_FRAMES:
		await process_frame
		frames += 1
		if done.call():
			return
		var g := shell.game
		if g == null:
			continue
		if shell.coach.is_showing():
			var focus: StringName = shell.coach.current_tip().focus
			if focus != &"" and shell.coach._focus.has_area():
				_focus_seen[focus] = true
			shell.coach.handle_key(KEY_ENTER)
			continue
		if shell.coach.moment() != &"":
			continue
		if g.pick_screen.is_open():
			_press(KEY_S)
			await _frames(3)
			continue
		var enc := g.encounter as PitchScreen
		if enc == null:
			continue
		if enc.is_section_over():
			_press(KEY_ENTER)
			await _frames(3)
		elif not enc.auto_play and enc.runner != null and enc.runner.turn >= 1 and shell.coach.moment() == &"" \
				and (TutorialProgress.has_seen(&"pitch_second") or g.expedition.pitches_topped == 0) \
				and (TutorialProgress.has_seen(&"gear_first") or enc.runner.gear.is_empty()):
			enc.auto_play = true
			enc.auto_delay = 0.0
			enc._bot = PitchBot.new(PitchBot.Style.SKILLED, enc.pitch.seed)
			enc._autoplay.call_deferred()
	_check(false, "stuck (lessons shown: %s; moment %s)" % [_shown, shell.coach.moment()])


func _on_lesson_shown(id: StringName) -> void:
	_shown.append(id)


func _start() -> void:
	_shown = []
	_focus_seen = {}
	shell = load("res://scenes/main/main_menu.tscn").instantiate()
	root.add_child(shell)
	await _frames(3)


func _stop() -> void:
	paused = false
	shell.queue_free()
	await _frames(3)


func _enter_first_climb() -> void:
	for n in shell.game.expedition.reachable():
		if n.is_climb():
			shell.game.map_screen.select(n.id)
			shell.game.map_screen.handle_key(KEY_ENTER)
			break
	await _wait(func() -> bool: return shell.game.encounter != null or shell.coach.is_showing())
	await _settle_loading()


func _wait(done: Callable, frames: int = 2000) -> void:
	for i in frames:
		if done.call():
			return
		await process_frame
	_check(false, "timed out waiting")


## Plays safe choices and reads every tip (Enter) until [param done].
func _play_until(done: Callable) -> void:
	var frames := 0
	while frames < MAX_FRAMES:
		await process_frame
		frames += 1
		if done.call():
			return
		if shell.game == null:
			continue
		if shell.coach.is_showing():
			var focus: StringName = shell.coach.current_tip().focus
			if focus != &"" and shell.coach._focus.has_area():
				_focus_seen[focus] = true
			_check(paused, "the game is paused under %s" % shell.coach.lesson_id)
			shell.coach.handle_key(KEY_ENTER)
			continue
		if shell.coach.moment() != &"":
			continue  # a lesson is about to show: read it first, like a player
		if shell.game.reward_screen.is_open():
			_press(KEY_4)
			_press(KEY_ENTER)
			continue
		var enc = shell.game.encounter
		if enc == null:
			if shell._map_idle() and TutorialProgress.has_seen(&"top_out"):
				continue  # the map lesson comes on its own
			continue
		enc.presenter.playback_speed = 4.0
		if enc.hud.window_open():
			var runner: EncounterRunner = enc.runner
			if runner.window.kind == DecisionWindow.Kind.HAZARD and not runner.window.acted:
				enc.handle_key(KEY_S)
				enc.handle_key(KEY_S)
			else:
				enc.handle_key(KEY_ENTER)
		elif enc.is_section_over() and TutorialProgress.has_seen(&"top_out"):
			enc.handle_key(KEY_ENTER)
	var g := shell.game
	_check(false, "stuck (lessons shown: %s; encounter %s, reward %s, map idle %s, moment %s, paused %s, deck %s, trader %s)" % [_shown, g != null and g.encounter != null, g != null and g.reward_screen.is_open(), shell._map_idle(), shell.coach.moment(), paused, g != null and g.deck_editor.is_open(), g != null and g.trader_screen.is_open()])


func _press(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = true
	root.push_input(ev)
	var up := ev.duplicate()
	up.pressed = false
	root.push_input(up)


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
