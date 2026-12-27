class_name ExpeditionGame
extends Node
## The game flow (main scene): base camp → choose a route point on the
## mountain map → climb its section in the climbing view (or rest at a camp
## or cache) → back to the map, until the summit or a fall.
##
## Grip and Stamina carry between sections; Momentum and the multiplier
## reset each section (ExpeditionState). A fall ends the expedition; Enter or
## N then starts a new one on a new mountain.
##
## Command line (after --):
##   --seed=N             play the mountain with seed N (default: random)
##   --smoke-expedition   play a whole expedition fast with no input and
##                        exit 0 when it ends (summit or fall), 1 on a hang
##   --capture-map=DIR    save map screenshots (needs a display)
##   --capture-events=DIR save map event screenshots (needs a display)
##   --smoke / --capture=DIR / --capture-deck=DIR / --capture-hand=DIR   the climbing view's own
##                        checks: these open The Broken Ridge on its own,
##                        as before the map

const CLIMBING_SCENE := "res://scenes/climbing/climbing_encounter.tscn"
## v0.3: the turn-based pitch (documentation/V0_3_PITCH.md).
const PITCH_SCENE := "res://scenes/pitch/pitch_screen.tscn"
## New runs climb v0.3 pitches. The legacy flow tests set this false to
## keep testing the automatic climb until it is removed.
static var use_pitch: bool = true
## The next pitch is the first-ever one: it teaches moves, Brace and End turn.
var guided_pitch: bool = false
signal pitch_lesson_done
## Card and gear picks and Prue's stall in a v0.3 run.
var pick_screen: PitchPickScreen
var pitch_deck_view: PitchDeckView
## Map and Deck over rewards, camps, Prue's stall and events.
var run_buttons: RunButtons
## Looking at the map in the middle of something (Orange's playtest, 27 Dec
## 2026): the climb, reward or stall behind it is held still and comes back
## exactly as it was. Nothing on the map can be chosen, and nothing in the
## run changes.
var peeking: bool = false
var _peek_added_map: bool = false
var _peek_encounter: bool = false

## Hooks for GameShell (main menu, saves, end-of-run screen):
## a new expedition began (a fresh one or a loaded one).
signal expedition_started(expedition: ExpeditionState)
## Back on the map and taking input after a stop (a good moment to save).
signal map_ready
## A climbing section ended (before the reward).
signal section_finished(node: MapNode, result: EncounterResult)
## A v0.3 pitch ended (before the reward).
signal pitch_finished(node: MapNode, result: PitchResult)
## The expedition ended (summit or fall), back on the map.
signal expedition_ended(expedition: ExpeditionState)
## Between pitches above the summit: the moment the run can be saved there.
signal above_checkpoint

@export var config: ExpeditionConfig
## Set by GameShell: the end of a run hands over to the shell's end screen
## instead of the map's own end panel.
var menu_mode: bool = false
## Set before adding to the tree to resume a saved expedition.
var start_state: ExpeditionState = null
## The grade and starting kit new expeditions start with (also N on the
## map). Set by GameShell from the run setup; 0 and the starter by default.
var run_grade: int = 0
var run_kit: StringName = Unlocks.STARTER_KIT
## A Daily Climb or a challenge route (Stage 9, SpecialRuns): N on the map
## climbs the same mountain with the same rules again. "" = a normal run.
var run_special: StringName = &""
var run_daily_date: String = ""
## The cards rewards and traders offer (GameShell holds back the cards not
## unlocked yet). Null = every card.
var card_pool: CardPool = null
## The loading screen before a climb and back to the map (GameShell passes
## its own; on its own this scene makes one).
var loading: LoadingScreen = null

var expedition: ExpeditionState
var map_screen: MapScreen
var encounter: Node = null
## True from picking a stop on the map until back on the map: the run saved
## at the stop before, so quitting now loses this climb or trader visit.
var in_section: bool = false
## The kind of stop [member in_section] is about.
var section_kind: MapNode.Kind = MapNode.Kind.CLIMB
## Reward screen and deck editor, above the map and the climbing view.
var overlay: CanvasLayer
var reward_screen: RewardScreen
var deck_editor: DeckEditor
var trader_screen: TraderScreen
var event_screen: EventScreen
var _pool: CardPool
var _reward_text: String = ""
var _smoke: bool = false
var _seed: int = -1
## Acts whose first climb has shown its loading screen (with the act's
## backdrop and intro line) this session.
var _acts_shown: Array[int] = []


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--smoke" or a.begins_with("--capture=") or a.begins_with("--capture-deck=") or a.begins_with("--capture-hand="):
			# The climbing view's own checks run on The Broken Ridge alone.
			get_tree().change_scene_to_file.call_deferred(CLIMBING_SCENE)
			return
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
	_smoke = "--smoke-expedition" in args
	if loading == null:
		loading = LoadingScreen.new()
		add_child(loading)
	if config == null:
		config = load("res://resources/expedition/expedition_config.tres")
	map_screen = MapScreen.new()
	map_screen.node_confirmed.connect(_on_node_confirmed)
	map_screen.new_expedition_requested.connect(func() -> void: new_expedition())
	map_screen.deck_requested.connect(open_deck_editor)
	add_child(map_screen)
	overlay = CanvasLayer.new()
	overlay.layer = 30
	add_child(overlay)
	reward_screen = RewardScreen.new()
	reward_screen.deck_requested.connect(open_deck_editor)
	overlay.add_child(reward_screen)
	trader_screen = TraderScreen.new()
	trader_screen.deck_requested.connect(open_deck_editor)
	overlay.add_child(trader_screen)
	event_screen = EventScreen.new()
	event_screen.deck_requested.connect(open_deck_editor)
	overlay.add_child(event_screen)
	deck_editor = DeckEditor.new()
	deck_editor.closed.connect(_on_deck_editor_closed)
	overlay.add_child(deck_editor)
	pick_screen = PitchPickScreen.new()
	overlay.add_child(pick_screen)
	run_buttons = RunButtons.new()
	run_buttons.visible = false
	run_buttons.map_pressed.connect(open_map_peek)
	run_buttons.deck_pressed.connect(open_deck_editor)
	overlay.add_child(run_buttons)
	map_screen.look_closed.connect(close_map_peek)
	pitch_deck_view = PitchDeckView.new()
	pitch_deck_view.closed.connect(func() -> void: map_screen.accepting_input = not in_section and encounter == null and not pick_screen.is_open())
	overlay.add_child(pitch_deck_view)
	if start_state != null:
		use_expedition(start_state)
		start_state = null
	else:
		new_expedition(_seed)
	for a in args:
		if a.begins_with("--capture-map="):
			var cap: Node = load("res://scripts/debug/map_capture.gd").new()
			cap.set("out_dir", a.trim_prefix("--capture-map="))
			add_child(cap)
		if a.begins_with("--capture-upgrades="):
			var ucap: Node = load("res://scripts/debug/polish_upgrades_capture.gd").new()
			ucap.set("out_dir", a.trim_prefix("--capture-upgrades="))
			add_child(ucap)
		if a.begins_with("--capture-builds="):
			var bcap: Node = load("res://scripts/debug/builds_capture.gd").new()
			bcap.set("out_dir", a.trim_prefix("--capture-builds="))
			add_child(bcap)
		if a.begins_with("--capture-stage5="):
			var s5cap: Node = load("res://scripts/debug/stage5_capture.gd").new()
			s5cap.set("out_dir", a.trim_prefix("--capture-stage5="))
			add_child(s5cap)
		if a.begins_with("--capture-big-moment="):
			var bmcap: Node = load("res://scripts/debug/big_moment_capture.gd").new()
			bmcap.set("out_dir", a.trim_prefix("--capture-big-moment="))
			add_child(bmcap)
		if a.begins_with("--capture-stage4="):
			var s4cap: Node = load("res://scripts/debug/stage4_capture.gd").new()
			s4cap.set("out_dir", a.trim_prefix("--capture-stage4="))
			add_child(s4cap)
		if a.begins_with("--capture-colour="):
			var ccap: Node = load("res://scripts/debug/colour_capture.gd").new()
			ccap.set("out_dir", a.trim_prefix("--capture-colour="))
			add_child(ccap)
		if a.begins_with("--capture-crux-sharpen="):
			var cscap: Node = load("res://scripts/debug/crux_sharpen_capture.gd").new()
			cscap.set("out_dir", a.trim_prefix("--capture-crux-sharpen="))
			add_child(cscap)
		if a == "--probe-hitch":
			add_child(load("res://scripts/debug/hitch_probe.gd").new())
		if a.begins_with("--capture-events="):
			var ecap: Node = load("res://scripts/debug/event_capture.gd").new()
			ecap.set("out_dir", a.trim_prefix("--capture-events="))
			add_child(ecap)
	if _smoke:
		get_tree().create_timer(300.0).timeout.connect(func() -> void:
			printerr("SMOKE FAIL: expedition did not finish in time")
			get_tree().quit(1))
		_autoplay.call_deferred()


## The map is taken out of the tree while a climb is on screen. Quitting to
## the menu mid-climb (or from the reward) frees the game then, and the map,
## no longer a child, would stay behind: about 70 nodes and their looping
## tweens leaked on every such quit (perf playtest, 24 Dec 2026).
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(map_screen) and map_screen.get_parent() == null:
		map_screen.free()


func _process(_delta: float) -> void:
	if run_buttons == null or expedition == null:
		return
	run_buttons.visible = expedition.pitch_mode and not _smoke and _beside_the_map()
	if run_buttons.visible:
		run_buttons.map_btn.visible = _map_has_more()
		run_buttons.place(overlay.get_viewport().get_visible_rect().size.x - 24)


func _unhandled_input(e: InputEvent) -> void:
	# M and D over a reward, a camp, Prue's stall or an event.
	if run_buttons == null or not run_buttons.visible or not (e is InputEventKey and e.pressed and not e.echo):
		return
	if e.keycode in [KEY_M, KEY_HOME] and _map_has_more():
		get_viewport().set_input_as_handled()
		open_map_peek()
	elif e.keycode == KEY_D:
		get_viewport().set_input_as_handled()
		open_deck_editor()


## A reward, a camp, Prue's stall or an event is open (not a yes-or-no question).
func _beside_the_map() -> bool:
	return event_screen.is_open() or (pick_screen.is_open() and not pick_screen.is_asking())


## There is a route ahead to look at (not above the summit).
func _map_has_more() -> bool:
	return expedition.status == ExpeditionState.Status.CLIMBING


## Shows the map to look at, over whatever stop you're at.
func open_map_peek() -> void:
	if peeking or not in_section or not expedition.pitch_mode or not _map_has_more() or pitch_deck_view.is_open():
		return
	if loading != null and loading.is_showing():
		return
	peeking = true
	_peek_encounter = encounter != null and encounter.visible
	if encounter != null:
		encounter.visible = false
		encounter.process_mode = Node.PROCESS_MODE_DISABLED
	overlay.visible = false
	overlay.process_mode = Node.PROCESS_MODE_DISABLED
	_peek_added_map = map_screen.get_parent() == null
	if _peek_added_map:
		add_child(map_screen)
	map_screen.begin_look(encounter as PitchScreen)


func close_map_peek() -> void:
	if not peeking:
		return
	peeking = false
	map_screen.end_look()
	if _peek_added_map:
		remove_child(map_screen)
	overlay.visible = true
	overlay.process_mode = Node.PROCESS_MODE_INHERIT
	if encounter != null and is_instance_valid(encounter):
		encounter.process_mode = Node.PROCESS_MODE_INHERIT
		encounter.visible = _peek_encounter


func new_expedition(seed: int = -1) -> void:
	close_map_peek()
	if seed < 0:
		seed = randi() % 1000000
	if deck_editor != null and deck_editor.is_open():
		deck_editor.close()
	var e: ExpeditionState = null
	if run_special != &"":
		e = SpecialRuns.make(config, run_special, run_daily_date)
		if e != null:
			seed = e.seed
	if e == null:
		e = RunSetup.make(config, seed, run_grade, run_kit)
	if use_pitch:
		e.begin_pitch_run()
	use_expedition(e)
	if not _smoke:
		map_screen.toast(LoreText.NEW_MOUNTAIN % seed, UIStyle.SANDSTONE_LIGHT, 2.4)


## Plays [param e] from where it stands (a new or a loaded expedition).
func use_expedition(e: ExpeditionState) -> void:
	if deck_editor != null and deck_editor.is_open():
		deck_editor.close()
	expedition = e
	map_screen.setup(expedition)
	map_screen.view.focus_on_current(false)
	expedition_started.emit(expedition)
	if expedition.status == ExpeditionState.Status.CLIMBING:
		map_ready.emit()


func _on_node_confirmed(id: int) -> void:
	if encounter != null:
		return
	var node := expedition.enter(id)
	if node == null:
		return
	in_section = true
	section_kind = node.kind
	map_screen.accepting_input = false
	var trail := expedition.last_trail_stamina
	if expedition.last_trail_grip > 0 and not _smoke:
		map_screen.toast("+%d Grip on the walk to %s" % [expedition.last_trail_grip, node.title()], UIStyle.GRIP, 0.7)
	if node.is_climb():
		map_screen.refresh()
		if trail > 0 and not _smoke:
			map_screen.toast("+%d Stamina on the walk to %s" % [trail, node.title()], UIStyle.COOL, 0.7)
			await get_tree().create_timer(0.6, false).timeout
		await _climb(node)
	elif node.kind == MapNode.Kind.SHOP:
		map_screen.refresh()
		await visit_trader(node)
		map_screen.refresh(false)
		map_screen.view.focus_on_current()
	elif node.kind == MapNode.Kind.EVENT:
		map_screen.refresh()
		if not _smoke:
			# A beat on the map so the burst on the chosen point reads before
			# the event screen comes up (map feel pass, 27 Dec 2026).
			await get_tree().create_timer(0.3, false).timeout
		await visit_event(node)
		# Back on the map, Grip, Supplies and metres count to their new values
		# where you can see them (feel pass, 27 Dec 2026).
		map_screen.refresh()
		map_screen.view.focus_on_current()
	elif node.kind == MapNode.Kind.REST_CAMP and expedition.pitch_mode and not _smoke and await _camp_trains(node):
		map_screen.refresh()
		map_screen.view.focus_on_current()
	else:
		var gain := expedition.use_camp(node)
		map_screen.refresh()
		var place := LoreText.CACHE_NAME if node.kind == MapNode.Kind.SUPPLY_CACHE else node.kind_name()
		var text := "%s: +%d Grip, +%d Stamina" % [place, int(gain.grip), int(gain.stamina) + trail]
		if int(gain.supplies) > 0:
			text += ", +%d Supplies" % int(gain.supplies)
		map_screen.toast(text, UIStyle.COOL)
		map_screen.view.focus_on_current()
	if expedition.status == ExpeditionState.Status.WON and expedition.pitch_mode and not _smoke and above_offered:
		await _climb_above()
	map_screen.accepting_input = true
	in_section = false
	if expedition.status == ExpeditionState.Status.CLIMBING:
		map_ready.emit()
	else:
		expedition_ended.emit(expedition)


## Swaps the map for the climbing view, waits for the section to end and
## feeds the result back into the expedition.
func _climb(node: MapNode) -> void:
	if expedition.pitch_mode:
		await _climb_pitch(node)
		return
	var act_def := config.acts[node.act]
	# The loading screen: the act's backdrop, where the climb is, and the
	# act's intro line on its first climb (always shown then), else a tip.
	var first_in_act := node.act not in _acts_shown
	if first_in_act:
		_acts_shown.append(node.act)
	var intro := LoreText.act_intro(node.act)
	var line := intro if first_in_act and intro != "" else LoadingScreen.next_line()
	var kicker := "%s · %s  ·  %s" % [expedition.act_label(node.act).to_upper(), act_def.display_name.to_upper(), expedition.section_label(node).to_upper()]
	loading.begin(&"climb", kicker, node.title(), line, ScreenArt.act_backdrop(node.act), [CLIMBING_SCENE], 2, first_in_act and not _smoke)
	var files := await loading.load_files()
	var packed: PackedScene = files.get(CLIMBING_SCENE)
	if packed == null:
		packed = load(CLIMBING_SCENE)
	var enc: Node = packed.instantiate()
	enc.pause_hint = menu_mode
	enc.route = node.route
	enc.deck = expedition.deck  # the build, hand and order come from the deck
	enc.hand_seed = ExpeditionAutopilot.hand_seed(expedition, node)
	enc.standalone_rewards = false  # the reward shows here, in reward_step()
	enc.expedition_mode = true
	enc.start_state = expedition.make_run_state()
	enc.target_points = node.target_points
	enc.target_slip_grip = node.slip_grip
	enc.streak = expedition.streak
	enc.fingertips_ready = expedition.fingertips_ready()
	enc.stakes_allowed = not TutorialProgress.is_guided(expedition.seed)
	enc.act = act_def
	enc.summit_climb = node == expedition.map.summit()
	enc.act_text = "%s · %s" % [expedition.act_label(node.act), act_def.display_name]
	enc.section_text = expedition.section_label(node)
	enc.auto_play = _smoke
	# Caught here in case the climb ends while the loading screen fades.
	var out: Array = []
	enc.finished.connect(func(r: EncounterResult, st: RunState) -> void: out.append_array([r, st]), CONNECT_ONE_SHOT)
	await loading.run_step("Setting up the climb", func() -> void:
		remove_child(map_screen)
		encounter = enc
		add_child(enc))
	await loading.frame_step("Drawing the climb")
	await loading.finish()
	while out.is_empty():
		if not is_inside_tree():
			return  # quit to the menu mid-climb: the game is being freed
		await get_tree().process_frame
	var result: EncounterResult = out[0]
	var state: RunState = out[1]
	expedition.finish_section(node, result, state)
	section_finished.emit(node, result)
	await reward_step(node, result)
	# Back to the mountain: the loading screen shows only if this was slow
	# last time (nothing to read from disk).
	loading.begin(&"map", "BACK ON THE MOUNTAIN", node.title(), LoadingScreen.next_line(), ScreenArt.act_backdrop(expedition.current_act()), [], 2)
	await loading.run_step("Back to the map", func() -> void:
		encounter = null
		enc.queue_free()
		add_child(map_screen)
		map_screen.refresh(false)
		map_screen.view.focus_on_current(false))
	await loading.frame_step("Drawing the mountain")
	await loading.finish()
	if _reward_text != "":
		map_screen.toast(_reward_text, UIStyle.GOLD, 2.4)
		_reward_text = ""
	if expedition.fingertips_just_now:
		var again := " Climb %s again to go on." % node.title() if node.kind == MapNode.Kind.CRUX else ""
		map_screen.toast("You hung on by your fingertips: %d Grip left. The next fall ends the run.%s" % [expedition.grip, again], UIStyle.CREAM, 4.5)
	if result.completed and not expedition.last_act_camp.is_empty():
		var next_act := config.acts[node.act + 1]
		var next_intro := LoreText.act_intro(node.act + 1)
		map_screen.toast("Camp above %s: +%d Grip, Stamina refilled. %s · %s" % [node.title(), int(expedition.last_act_camp.grip), expedition.act_label(node.act + 1), next_intro if next_intro != "" else next_act.display_name], UIStyle.GOLD, 4.0)


## v0.3: swaps the map for the pitch, waits for it to end, then the
## rewards: a card pick after every topped pitch, and a gear pick after a
## storm pitch or a crux.
## Above the summit (v0.3 endless): after a summit, Claude asks whether to
## climb on; each pitch above is harder, until a fall. The summit counts
## either way. False skips the question (tests that end at the summit).
var above_offered: bool = true


func _climb_above() -> void:
	# The map's own "expedition over" panel would show through the question.
	map_screen.end_panel.visible = false
	var go: bool = await pick_screen.ask("SUMMIT!", "Old Tally keeps going above the summit. Your summit is counted. Climb on, each pitch harder than the last, until you fall?", "Climb above the summit", "Head down")
	if not go:
		return
	var g := expedition.begin_above()
	PitchAudio.sfx("above_enter", 1.0, -3.0)
	if g > 0:
		map_screen.toast("A rest by the summit register: +%d Grip" % g, UIStyle.GOLD, 2.6)
	await _climb_above_pitches()


func _climb_above_pitches() -> void:
	while not expedition.above_fell and is_inside_tree():
		above_checkpoint.emit()
		await _climb_pitch(expedition.above_node(expedition.above))


## A loaded run that was saved above the summit: climb on from where it was
## (no question this time), then end the run as usual.
func resume_above() -> void:
	map_screen.accepting_input = false
	in_section = true
	await _climb_above_pitches()
	in_section = false
	if is_inside_tree():
		expedition_ended.emit(expedition)


func _climb_pitch(node: MapNode) -> void:
	var above := expedition.is_above(node)
	var act_def := config.acts[node.act]
	var first_in_act := node.act not in _acts_shown and not above
	if first_in_act:
		_acts_shown.append(node.act)
	var intro := LoreText.act_intro(node.act)
	var line := intro if first_in_act and intro != "" else LoadingScreen.next_line()
	var kicker := "%s · %s  ·  %s" % [expedition.act_label(node.act).to_upper(), act_def.display_name.to_upper(), expedition.section_label(node).to_upper()]
	if above:
		kicker = "ABOVE THE SUMMIT  ·  PITCH %d  ·  %s M ABOVE" % [node.id - ExpeditionState.ABOVE_BASE + 1, PitchFormat.metres(expedition.above_metres)]
	loading.begin(&"climb", kicker, node.title(), line, ScreenArt.act_backdrop(node.act), [PITCH_SCENE], 2, first_in_act and not _smoke)
	var files := await loading.load_files()
	var packed: PackedScene = files.get(PITCH_SCENE)
	if packed == null:
		packed = load(PITCH_SCENE)
	var enc: PitchScreen = packed.instantiate()
	enc.pitch = expedition.make_pitch(node)
	enc.deck_keys = expedition.climb_deck.duplicate()
	enc.gear = expedition.gear.duplicate()
	enc.grip = expedition.grip
	enc.max_grip = expedition.max_grip
	enc.fingertips_ready = expedition.fingertips_ready()
	enc.pitches_topped = expedition.pitches_topped
	enc.act = node.act
	enc.header_kicker = kicker
	var kind := " · STORM" if node.kind == MapNode.Kind.TECHNICAL else (" · MAJOR CHALLENGE" if node.kind == MapNode.Kind.CRUX else "")
	enc.header_title = node.title()
	enc.header_kicker = kicker + kind
	enc.pause_hint = menu_mode
	enc.auto_play = _smoke
	enc.guided = guided_pitch and not _smoke
	enc.hints_allowed = GameSettings.route_hints and expedition.grade == 0 and not _smoke
	enc.map_allowed = not above and not _smoke
	enc.map_requested.connect(open_map_peek)
	enc.lesson_done.connect(func() -> void:
		guided_pitch = false
		pitch_lesson_done.emit())
	var out: Array = []
	enc.finished.connect(func(r: PitchResult) -> void: out.append(r), CONNECT_ONE_SHOT)
	await loading.run_step("Setting up the climb", func() -> void:
		remove_child(map_screen)
		encounter = enc
		add_child(enc))
	await loading.frame_step("Drawing the climb")
	await loading.finish()
	while out.is_empty():
		if not is_inside_tree():
			return
		await get_tree().process_frame
	var result: PitchResult = out[0]
	expedition.finish_pitch(node, result)
	pitch_finished.emit(node, result)
	await pitch_reward_step(node, result)
	loading.begin(&"map", "BACK ON THE MOUNTAIN", node.title(), LoadingScreen.next_line(), ScreenArt.act_backdrop(expedition.current_act()), [], 2)
	await loading.run_step("Back to the map", func() -> void:
		encounter = null
		enc.queue_free()
		add_child(map_screen)
		map_screen.refresh(false)
		map_screen.view.focus_on_current(false))
	await loading.frame_step("Drawing the mountain")
	await loading.finish()
	if _reward_text != "":
		map_screen.toast(_reward_text, UIStyle.GOLD, 2.4)
		_reward_text = ""
	if expedition.fingertips_just_now:
		map_screen.toast("You hung on by your fingertips: %d Grip left. The next fall ends the run." % expedition.grip, UIStyle.CREAM, 4.5)
	if above:
		if result.topped and not expedition.last_act_camp.is_empty():
			map_screen.toast("A camp above the summit: +%d Grip" % int(expedition.last_act_camp.grip), UIStyle.GOLD, 3.0)
		return
	if result.topped and not expedition.last_act_camp.is_empty():
		var next_intro := LoreText.act_intro(node.act + 1)
		map_screen.toast("Camp above %s: +%d Grip. %s · %s" % [node.title(), int(expedition.last_act_camp.grip), expedition.act_label(node.act + 1), next_intro if next_intro != "" else config.acts[node.act + 1].display_name], UIStyle.GOLD, 4.0)


## Rarity weights for v0.3 card picks (ExpeditionState.pitch_card_offer).
func pitch_card_offer(node: MapNode, rare_bonus: int) -> Array[StringName]:
	return expedition.pitch_card_offer(node, rare_bonus)


func pitch_gear_offer(node: MapNode, n: int = 3) -> Array[StringName]:
	return expedition.pitch_gear_offer(node, n)


func pitch_reward_step(node: MapNode, result: PitchResult) -> void:
	if not result.topped or (expedition.status != ExpeditionState.Status.CLIMBING and not expedition.is_above(node)):
		return
	var storm := node.kind == MapNode.Kind.TECHNICAL
	var crux := node.kind == MapNode.Kind.CRUX
	var texts: PackedStringArray = []
	var cards := pitch_card_offer(node, 20 if storm else (30 if crux else 0))
	var gear_offer: Array[StringName] = []
	if (storm or crux) and expedition.gear.size() < PitchGear.RACK_SIZE:
		gear_offer = pitch_gear_offer(node)
	if _smoke:
		texts.append(expedition.add_climb_card(cards[0]))
		if not gear_offer.is_empty():
			expedition.add_gear(gear_offer[0])
			texts.append(PitchGear.get_gear(gear_offer[0]).title)
		print("  reward: %s" % ", ".join(texts))
		return
	var climb_hud: Node = encounter
	if climb_hud != null:
		climb_hud.set("visible", false)
	if not gear_offer.is_empty():
		var items: Array = gear_offer.map(func(g) -> Dictionary: return {"kind": "gear", "id": g})
		var head := "STORM PITCH DONE" if storm else "MAJOR CHALLENGE DONE"
		var gi: int = await pick_screen.choose(head, "Pick a piece of gear for your rack. It fires on every move, left to right.", items, "No gear")
		if gi >= 0 and await _rack_gear(gear_offer[gi]):
			texts.append(PitchGear.get_gear(gear_offer[gi]).title)
	var citems: Array = cards.map(func(c) -> Dictionary: return {"kind": "card", "id": c})
	var sub := "Pick a card for your deck, or skip to keep it lean."
	if result.overshoot > 0.0:
		sub = "Sent it: +%s m past the top. Pick a card for your deck, or skip." % PitchFormat.metres(result.overshoot)
	var ci: int = await pick_screen.choose("TOPPED OUT", sub, citems, "Skip")
	if ci >= 0:
		texts.append(expedition.add_climb_card(cards[ci]))
	if not texts.is_empty():
		texts = PackedStringArray(["Packed: %s" % " and ".join(texts)])
	expedition.log_offer(cards.map(func(c) -> String: return String(c)), String(cards[ci]) if ci >= 0 else "")
	if climb_hud != null and is_instance_valid(climb_hud):
		climb_hud.set("visible", true)
	_reward_text = "  ".join(texts)


## The reward after a section (decision 31), before the map comes back:
## pick one of three cards or take Supplies (RewardScreen applies the
## choice to the deck). D on the reward screen opens the deck editor.
## Only completed sections earn rewards, and none after the summit.
func reward_step(node: MapNode, result: EncounterResult) -> void:
	if not result.completed or expedition.status != ExpeditionState.Status.CLIMBING:
		return
	if _pool == null:
		_pool = card_pool if card_pool != null else CardPool.load_all()
	if _smoke:
		print("  reward: %s" % ExpeditionAutopilot.take_first_reward(expedition, node, result, _pool))
		return
	# Stage 5: a technical climb that met its target offers a rare card,
	# and a climb whose stakes were raised and met gives a second pick.
	var rare_pick := node.kind == MapNode.Kind.TECHNICAL and result.target_points > 0 and result.target_met
	var picks := 2 if result.stakes_raised and result.target_met else 1
	var texts: PackedStringArray = []
	for pick in picks:
		reward_screen.heading = ""
		reward_screen.subheading = ""
		if rare_pick and pick == 0:
			reward_screen.heading = "TECHNICAL CLIMB DONE"
			reward_screen.subheading = "You met a technical climb's target: a rare card is in this pick."
		if pick == 1:
			reward_screen.heading = "STAKES WON"
			reward_screen.subheading = "You raised the stakes and met the target: one more pick."
		reward_screen.show_rewards(expedition.deck, result, hash([expedition.seed, node.id, pick]), _pool, expedition.rare_pity, rare_pick and pick == 0)
		if not reward_screen.is_open():
			break
		expedition.rare_pity = RewardGenerator.next_pity(expedition.rare_pity, reward_screen.offer)
		# The climb's result panel, build row and hints would show through the
		# reward's dimmed backdrop; the reward says everything they did.
		var climb_hud: Node = encounter.get("hud") if encounter != null and is_instance_valid(encounter) else null
		if climb_hud != null:
			climb_hud.set("visible", false)
		var choice: Dictionary = await reward_screen.finished
		if reward_screen.offer != null:
			var ids: Array = []
			for c in reward_screen.offer.cards:
				ids.append(String(c.id))
			var picked: CardDefinition = choice.get("card")
			expedition.log_offer(ids, String(picked.id) if picked != null else "")
		if climb_hud != null and is_instance_valid(climb_hud):
			climb_hud.set("visible", true)
		texts.append(String(choice.get("text", "")))
	reward_screen.heading = ""
	reward_screen.subheading = ""
	_reward_text = "  ".join(texts)


## The trader's stall (see "Traders" in DESIGN_DECISIONS.md): buy cards or a meal for Supplies,
## then Next goes back to the mountain.
func visit_trader(node: MapNode) -> void:
	if expedition.pitch_mode:
		await _visit_prue(node)
		return
	if _pool == null:
		_pool = card_pool if card_pool != null else CardPool.load_all()
	var stock := expedition.trader_stock(node, _pool)
	if _smoke:
		print("  trader: %s" % ExpeditionAutopilot.shop(expedition, stock))
		return
	trader_screen.open(expedition, stock)
	await trader_screen.finished
	# Prue's goodbye on the map (polish item 7).
	map_screen.toast("Prue: \"%s\"" % LoreText.prue_line(&"leave", absi(hash([expedition.seed, node.id]))), UIStyle.SANDSTONE_LIGHT, 2.6)


## v0.3 Prue: three cards and two pieces of gear, bought one at a time
## until you leave. Prices by rarity. (Removal and sharpening come back with
## the full stall.)
const PRUE_CARD_PRICES := PitchCardLibrary.PRUE_PRICES
const PRUE_GEAR_PRICES := PitchGear.PRUE_PRICES


## A v0.3 rest camp: Rest (heal, as before) or Train (upgrade one card).
## Puts gear [param id] on the rack. When the rack is full, asks which
## piece to take off for it (the new piece takes that slot); false if the
## player keeps the rack as it is. Before this a full rack swallowed the
## pick with no word (playtest, 26 Dec 2026).
func _rack_gear(id: StringName) -> bool:
	if expedition.add_gear(id):
		return true
	if not expedition.rack_full() or id in expedition.gear:
		return false
	var items: Array = expedition.gear.map(func(g) -> Dictionary: return {"kind": "gear", "id": g})
	var slot: int = await pick_screen.choose("YOUR RACK IS FULL", "Take one piece off to make room for %s. It goes in that piece's place." % PitchGear.get_gear(id).title, items, "Keep my rack")
	if slot < 0:
		return false
	var old_title := PitchGear.get_gear(expedition.gear[slot]).title
	expedition.replace_gear(slot, id)
	map_screen.toast("%s off the rack, %s on." % [old_title, PitchGear.get_gear(id).title], UIStyle.MOMENTUM, 2.4)
	return true


## Returns true when Jeff trained (no heal); false to rest as usual.
func _camp_trains(node: MapNode) -> bool:
	var options := expedition.train_options()
	if options.is_empty():
		return false
	map_screen.accepting_input = false
	var heal := int(expedition.camp_gain(node).grip)
	var items: Array = [
		{"kind": "service", "id": &"rest", "text": "+%d Grip.\nYou have %d of %d." % [heal, expedition.grip, expedition.max_grip]},
		{"kind": "service", "id": &"train", "text": "Upgrade one card in your deck. No Grip back."},
	]
	var pick: int = await pick_screen.choose("REST CAMP", "Rest by the fire, or spend the evening training.", items, "Rest")
	if pick != 1:
		return false
	var cards: Array = options.map(func(k: String) -> Dictionary: return {"kind": "card", "id": k + "+"})
	var ci: int = await pick_screen.choose("TRAIN", "Pick a card to upgrade. Each shows how it climbs once trained.", cards, "Rest instead")
	if ci < 0:
		return false
	var name := expedition.train_card(options[ci])
	PitchAudio.sfx("card_upgrade", 1.0, -3.0)
	map_screen.toast("Trained: %s" % name, UIStyle.MOMENTUM, 2.2)
	return true


func prue_stock(node: MapNode) -> Array:
	return expedition.prue_stock(node)


func _visit_prue(node: MapNode) -> void:
	var stock := prue_stock(node)
	if _smoke:
		for it in stock:
			if it.kind == "service":
				continue
			if expedition.deck.supplies >= int(it.price):
				expedition.deck.add_supplies(-int(it.price))
				if it.kind == "card":
					expedition.add_climb_card(it.id)
				else:
					expedition.add_gear(it.id)
				print("  prue: bought %s" % it.id)
				break
		return
	map_screen.accepting_input = false
	PitchAudio.sfx("biscuit_bell", 1.0, -4.0)
	while not stock.is_empty():
		var i: int = await pick_screen.choose("PRUE'S STALL", "\"%s\"" % LoreText.prue_line(&"greet", absi(hash([expedition.seed, node.id]))), stock, "Leave", expedition.deck.supplies)
		if i < 0:
			break
		var it: Dictionary = stock[i]
		if it.kind == "service":
			# Lighten the pack: pick the card Prue takes out.
			var options := expedition.remove_options()
			var cards: Array = options.map(func(k: String) -> Dictionary: return {"kind": "card", "id": k})
			var ri: int = await pick_screen.choose("LIGHTEN THE PACK", "Prue takes one card out of your deck for good.", cards, "Keep them all")
			if ri < 0:
				continue
			expedition.deck.add_supplies(-int(it.price))
			expedition.remove_card(options[ri])
			PitchAudio.sfx("buy", 1.0, -3.0)
			stock.remove_at(i)
			map_screen.top_bar.show_values(expedition, true)
			continue
		expedition.deck.add_supplies(-int(it.price))
		PitchAudio.sfx("buy", 1.0, -3.0)
		if it.kind == "card":
			expedition.add_climb_card(it.id)
		elif not await _rack_gear(it.id):
			expedition.deck.add_supplies(int(it.price))
			continue
		stock.remove_at(i)
		map_screen.top_bar.show_values(expedition, true)
	map_screen.toast("Prue: \"%s\"" % LoreText.prue_line(&"leave", absi(hash([expedition.seed, node.id]))), UIStyle.SANDSTONE_LIGHT, 2.6)


## A map event (see "Map events" in DESIGN_DECISIONS.md): the story and its
## choices, then Next goes back to the mountain.
func visit_event(node: MapNode) -> void:
	if _pool == null:
		_pool = CardPool.load_all()
	var visit := expedition.event_visit(node, _pool)
	if _smoke:
		print("  event: %s" % ExpeditionAutopilot.event(expedition, visit))
		return
	event_screen.open(expedition, visit, config.acts[node.act])
	await event_screen.finished


## The deck editor, between encounters (on the map or from the reward).
func open_deck_editor() -> void:
	if expedition.pitch_mode:
		# On the map, or over a reward, camp, stall or event. A climb shows
		# the deck itself, with its piles.
		if not pitch_deck_view.is_open() and not peeking and not pick_screen.is_asking() and (encounter == null or pick_screen.is_open()):
			map_screen.accepting_input = false
			pitch_deck_view.open(expedition)
		return
	if deck_editor.is_open() or expedition.status != ExpeditionState.Status.CLIMBING:
		return
	if encounter != null and not reward_screen.is_open():
		return  # the climbing view has its own D key
	map_screen.accepting_input = false
	deck_editor.open(expedition.deck)


func _on_deck_editor_closed(_changed: bool) -> void:
	if reward_screen.is_open():
		reward_screen.refresh_notes()
	if trader_screen.is_open():
		trader_screen.refresh_notes()
	map_screen.accepting_input = encounter == null and not trader_screen.is_open() and not event_screen.is_open()
	if map_screen.is_inside_tree():
		map_screen.refresh(false)


# ---- Expedition smoke run ------------------------------------------------------------------

## Plays the whole expedition through the real screens: the map picks like
## the balance autopilot, sections play at 20x with Calculated Risk at
## hazards (the safer route when it can't be afforded).
func _autoplay() -> void:
	var guard := 0
	while expedition.status == ExpeditionState.Status.CLIMBING and guard < 100:
		guard += 1
		await get_tree().process_frame
		var options := expedition.reachable()
		var pick := PitchExpeditionSim.choose(expedition, options) if expedition.pitch_mode else ExpeditionAutopilot._choose(expedition, options)
		var n := expedition.map.node(pick.id)
		print("%s %s: %s (%s)" % [expedition.act_label(n.act), expedition.section_label(n), n.title(), n.kind_name()])
		await _on_node_confirmed(pick.id)
		print("  grip %d stamina %d score %d" % [expedition.grip, expedition.stamina, expedition.score])
	var won := expedition.status == ExpeditionState.Status.WON
	print("EXPEDITION %s: %s Score %d, %d sections." % ["WON" if won else "OVER", expedition.end_reason, expedition.score, expedition.sections_climbed])
	print("SMOKE OK")
	get_tree().quit(0)

