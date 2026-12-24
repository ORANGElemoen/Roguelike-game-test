extends Node3D
## Climbing encounter scene: the climber automatically climbs the route,
## driven by the simulation.
##
## Flow per beat: show the upcoming beat → the simulation resolves it
## (EncounterRunner.step) → cards trigger → the presenter animates the
## already-decided result → the HUD shows the new values and feedback.
## Animation can never change an outcome.
##
## Decision windows pause the climb before it starts, before each hazard and
## on each resting ledge. Q W E R T Y select a card in the hand (dealt from
## the deck's climbing deck), S the safer route at a hazard; the same key
## again, Enter or the Confirm plaque plays it; or drag a card onto the
## climb to play it. Up to two cards per window. Esc clears the selection;
## Enter with nothing selected continues. Everything also works by mouse.
##
## The passive build can be reordered between encounters only: before the
## first move and after the section ends (drag, or 1-9 then ← →). Enter
## after the section ends climbs again.
##
## Deck: the build and hand come from [member deck] (the starter deck when
## none is given). D opens the DeckEditor between encounters (before the
## first move or after the section). After a completed section the
## RewardScreen offers one of three cards or Supplies; then Enter climbs
## again with the new deck. A run flow (the map) can set
## [member standalone_rewards] false, listen to [signal encounter_ended] and
## show the reward itself (see RewardScreen).
##
## Other keys: R restart · Space playback speed (x1, x2, x4).
## Expedition mode (set by ExpeditionGame before the scene enters the tree):
## the section starts from the expedition's carried Grip and Stamina, a
## generated route gets its own set (RouteStage), R is off, and Enter after
## the section emits [signal finished] instead of climbing again.
##
## Headless check: godot --headless -- --smoke  (windows are passed; uses the
##   exported cards below unless --deck is given, so its numbers stay fixed)
##   add --ward to play Calculated Risk at the hazard, --safer for the safer route.
## Preview screenshots: godot -- --capture=<folder>  (needs a display; see
##   scripts/debug/preview_capture.gd), and --capture-deck=<folder> for the
##   deck editor and reward screen (scripts/debug/deck_capture.gd)

@export var route: RouteDefinition
@export var cards: Array[CardDefinition] = []
## Active cards taken into the climb (up to 3).
@export var active_cards: Array[CardDefinition] = []
## Shown in the header. Placeholder until the mountain map and acts exist.
@export var act_text: String = "Act I"
@export var section_text: String = "Section 1 of 1"
## The deck to start from when no [member deck] is set. Empty = the starter.
@export var starter_deck: DeckPreset
## Show the reward screen here after a completed section. A run flow that
## shows rewards on the map sets this false.
@export var standalone_rewards: bool = true

const STARTER_DECK_PATH := "res://resources/decks/starter_deck.tres"

## The player's deck. When set, [member cards] and [member active_cards]
## come from its loadout at the start of each climb.
var deck: PlayerDeck
## Seed for dealing the hand from [member deck]; -1 = a new deal each climb.
var hand_seed: int = -1
var _overlay: CanvasLayer
var _rewards: RewardScreen
var _editor: DeckEditor
var _reward_pending: bool = false
var _rewards_given: int = 0

## Emitted when a section ends (completed or failed), after its finish plays.
signal encounter_ended(result: EncounterResult)

## Expedition mode, set before _ready by the expedition flow.
var expedition_mode: bool = false
## The RunState the section starts from (expedition mode). null = fresh.
var start_state: RunState = null
## The act, for a generated route's set and colours.
var act: ActDefinition = null
## The expedition's last climb (the Act III major challenge): the summit
## register stands at the top (SceneryStage).
var summit_climb: bool = false
## Points target rule: the section's points target and the Grip a miss costs
## (0 = no target, as for The Broken Ridge on its own).
var target_points: int = 0
var target_slip_grip: int = 0
## Clean climbs in a row before this one (the expedition's streak): it sets
## the starting multiplier, shown beside the tally bar.
var streak: int = 0
## Expedition mode: Fingertips can still save this run (Stage 4), so a fall
## here hangs on instead of ending it.
var fingertips_ready: bool = false
## Expedition mode: the stakes can be raised before this climb (Stage 5;
## not on the guided first climb).
var stakes_allowed: bool = true
## Play through without input (expedition smoke run): windows use the
## smoke choices and the result is reported at once.
var auto_play: bool = false
var _left: bool = false

## The section the scene was authored for; any other route gets a built set.
const AUTHORED_ROUTE := "res://resources/encounters/broken_ridge.tres"

@onready var presenter: ClimbPresenter = $ClimbPresenter
@onready var hud: ExpeditionHUD = $ExpeditionHUD
@onready var camera: FollowCamera = $Camera

const SPEEDS: Array[float] = [1.0, 2.0, 4.0]
## The playback speed carries from section to section (Space changes it).
static var remembered_speed_index: int = 0
## F: play fast until the next choice (decision window) or the end.
const SKIP_SPEED := 10.0
## Show "Esc pause" in the key hint (inside the main menu's game shell).
var pause_hint: bool = false
var _skipping: bool = false
const C := EncounterForecast.Choice

var runner: EncounterRunner
var _run_id: int = 0
var _speed_index: int = 0
var _smoke: bool = false
var _smoke_ward: bool = false
var _smoke_safer: bool = false
var _selected_card: int = -1
## True once the section's ending (the last move and the finish) has played.
## Until then Enter, D and reordering wait, even though the simulation has
## already finished the section when its last move starts animating.
var _section_over: bool = false
## Jeff's short lines over the climber (LoreText.JEFF_LINES).
var jeff_bark: JeffBark
var _beats_since_bark: int = 99

signal _window_closed
## True while a decision window is open: its own hint sits under the hand,
## so the bottom-left hint keeps only the keys that work in a pause.
var _in_window := false
## Emitted after each beat has been animated and shown (used by captures).
signal beat_presented(resolution: BeatResolution)
## Expedition mode: the player left the finished section (Enter).
signal finished(result: EncounterResult, state: RunState)


## Leaving the climb (a fall's end screen, the map, the menu) never keeps a
## hit freeze running on the next screen.
func _exit_tree() -> void:
	HitStop.reset()


func _ready() -> void:
	add_to_group(&"input_device_listeners")
	var args := OS.get_cmdline_user_args()
	_smoke = auto_play or ("--smoke" in args and not expedition_mode)
	_smoke_ward = "--ward" in args or auto_play
	_smoke_safer = "--safer" in args
	hud.option_confirmed.connect(_on_option_confirmed)
	hud.option_dropped.connect(_on_option_dropped)
	hud.stakes_requested.connect(_on_stakes_requested)
	hud.reorder_requested.connect(_reorder)
	hud.passive_clicked.connect(_toggle_passive)
	hud.next_pressed.connect(func() -> void: handle_key(KEY_ENTER))
	hud.big_moment.connect(_juice_hit)
	hud.shake_requested.connect(func(amount: float) -> void:
		if not _smoke and not _skipping and camera != null:
			camera.shake(amount))
	hud.climber_screen_pos = _climber_screen_pos
	hud.hazard_screen_pos = _hazard_screen_pos
	presenter.moment.connect(_on_moment)
	jeff_bark = JeffBark.new()
	jeff_bark.anchor_source = _climber_screen_pos
	hud.add_child(jeff_bark)
	if route.resource_path != AUTHORED_ROUTE:
		presenter.beat_end_points = RouteStage.build(self, route, act)
	else:
		# Clearance pass (22 Dec 2026): its hand-placed ledges stood in the
		# climber's way; they move beside the line.
		RouteStage.fit_authored(self)
		if act != null:
			RouteStage.apply_look(self, act)
	SceneryStage.dress(self, act, summit_climb)
	# A thin dark outline so Jeff stands out from the wall in every act.
	ClimberOutline.apply(presenter.climber_root, _act_index())
	# Hands and feet hold the rock's real surface.
	var walls := RouteStage.wall_tiles($Terrain, presenter.path, true)
	var path_xf := presenter.path.global_transform
	presenter.animator.wall_probe = func(x: float, y: float) -> float:
		var local := path_xf.affine_inverse() * Vector3(x, y, 0.0)
		var z := RouteStage.wall_z(walls, local.x, local.y)
		return NAN if z == -INF else (path_xf * Vector3(local.x, local.y, z)).z
	# The ground the hands and feet can find, gathered once: only near the
	# climb line (a hold is never more than a body length off it).
	var line := AABB(presenter.path.curve.get_baked_points()[0], Vector3.ZERO)
	for p in presenter.path.curve.get_baked_points():
		line = line.expand(p)
	var floors := RouteStage.floor_faces($Terrain, presenter.path, line.grow(3.0))
	ClimberHolds.floor_probe = func(x: float, y: float, z: float) -> float:
		var local := path_xf.affine_inverse() * Vector3(x, y, z)
		var g := RouteStage.ground_y_at(floors, local, 0.5)
		return NAN if is_nan(g) else (path_xf * Vector3(local.x, g, local.z)).y
	if not _smoke:
		_speed_index = clampi(remembered_speed_index, 0, SPEEDS.size() - 1)
		presenter.playback_speed = SPEEDS[_speed_index]
	if _smoke and expedition_mode:
		presenter.playback_speed = 20.0
	elif _smoke:
		presenter.playback_speed = 20.0
		get_tree().create_timer(30.0).timeout.connect(func() -> void:
			printerr("SMOKE FAIL: encounter did not finish in time")
			get_tree().quit(1))
	for a in args:
		if a.begins_with("--capture="):
			var cap: Node = load("res://scripts/debug/preview_capture.gd").new()
			cap.set("out_dir", a.trim_prefix("--capture="))
			cap.set("quick", "--capture-quick" in args)
			add_child(cap)
		elif a.begins_with("--capture-deck="):
			var deck_cap: Node = load("res://scripts/debug/deck_capture.gd").new()
			deck_cap.set("out_dir", a.trim_prefix("--capture-deck="))
			add_child.call_deferred(deck_cap)
		elif a.begins_with("--capture-hand="):
			var hand_cap: Node = load("res://scripts/debug/hand_capture.gd").new()
			hand_cap.set("out_dir", a.trim_prefix("--capture-hand="))
			add_child.call_deferred(hand_cap)
	var capturing := false
	for a in args:
		capturing = capturing or a.begins_with("--capture=")
	if deck == null and ("--deck" in args or not (_smoke or capturing)):
		deck = PlayerDeck.from_preset(starter_deck if starter_deck != null else load(STARTER_DECK_PATH))
	_build_overlay()
	if presenter.beat_count_on_path() != route.beat_count():
		push_error("Route has %d beats but the climb path has %d segments" % [route.beat_count(), presenter.beat_count_on_path()])
	play()


func play() -> void:
	_run_id += 1
	var run_id := _run_id
	_section_over = false
	if deck != null:
		cards = deck.build_cards()
		# Deal this section's hand from the climbing deck. The expedition
		# passes a seed per route point, so a section always deals the same.
		active_cards = deck.draw_hand(hand_seed if hand_seed >= 0 else absi(hash([_run_id, Time.get_ticks_usec()])))
	var state := start_state.copy() if start_state != null else RunState.new()
	var manager := CardManager.new()
	for card in cards:
		manager.add_card(card)
	runner = EncounterRunner.new(state, route, manager, active_cards)
	runner.target_points = target_points
	runner.target_slip_grip = target_slip_grip
	runner.stakes_allowed = stakes_allowed and expedition_mode
	runner.start()

	presenter.reset_to_start()
	camera.focus = null
	camera.snap()
	if hud.window_open():
		hud.close_window()
	hud.setup(route, cards, state.snapshot(), state.max_grip, state.max_stamina, act_text, section_text)
	hud.decision.act_index = _act_index()
	hud.set_target(target_points, state.score, target_slip_grip)
	hud.set_streak(streak)
	if not _smoke and not auto_play:
		hud.show_goal()
	hud.set_supplies(deck.supplies if deck != null and expedition_mode else -1)
	hud.set_selected_card(_selected_card)
	_update_lock()
	_update_hint()

	hud.show_upcoming(route.beats[0], runner.state.hazard_bonus)
	_beats_since_bark = 99
	if route.is_major_challenge():
		_say(LoreText.JEFF_CRUX_LINES[clampi(_act_index(), 0, LoreText.JEFF_CRUX_LINES.size() - 1)])
	await _handle_window()
	if run_id != _run_id:
		return

	while runner.has_next_beat():
		var beat: BeatDefinition = route.beats[runner.next_beat_index]
		hud.show_upcoming(beat, runner.state.hazard_bonus)
		var r := runner.step()  # the simulation decides here
		_update_lock()
		hud.hide_goal()  # the goal panel fades as the climbing starts
		await presenter.play_beat(r)
		if run_id != _run_id:
			return  # restarted mid-climb
		hud.top.combo.count_speed = presenter.playback_speed
		hud.playback_speed = presenter.playback_speed
		hud.show_beat(r)
		beat_presented.emit(r)
		_bark_for(r)
		if _smoke:
			print("beat %d %s -> %s  grip %d stamina %d momentum %d score %d  [%s]" % [
				r.beat_index + 1, r.beat.display_name, r.outcome_name(), r.state_after.grip,
				r.state_after.stamina, r.state_after.momentum, r.state_after.score, r.trigger_chain()])
		if runner.has_open_window():
			_stop_skipping()
			hud.show_upcoming(route.beats[runner.next_beat_index], runner.state.hazard_bonus)
			if not _smoke:
				# Let the beat's feedback play before the climb pauses.
				await get_tree().create_timer(0.8 / presenter.playback_speed, false).timeout
				if run_id != _run_id:
					return
			await _handle_window()
			if run_id != _run_id:
				return

	_stop_skipping()
	hud.show_upcoming(null)
	hud.show_state(runner.result.final_state)
	_update_lock()
	if expedition_mode:
		hud.show_result(runner.result, _expedition_footer(runner.result), "SEE REWARDS" if runner.result.completed else ("HANG ON" if fingertips_ready else "SEE HOW FAR YOU GOT"))
	else:
		hud.show_result(runner.result, "", "CLIMB AGAIN")
	var summit := runner.result.completed and route.is_major_challenge() and _act_index() == 2
	if runner.result.completed:
		camera.push_in()  # polish item 8: lean in on the top-out
		var missed := runner.result.target_points > 0 and not runner.result.target_met
		_say(LoreText.jeff_line(&"summit" if summit else (&"missed" if missed else &"top"), hash(route.id)))
	await presenter.play_finish(runner.result.completed, runner.result, summit)
	if run_id != _run_id:
		return
	_section_over = true
	_update_lock()
	encounter_ended.emit(runner.result)
	if expedition_mode and _smoke:
		print("  %s -> %s" % [route.display_name, runner.result.describe()])
		_leave()
		return
	if _smoke:
		_finish_smoke()
		return
	if expedition_mode and runner.result.completed:
		# The rewards open by themselves after a moment on the top; the
		# plaque (or Enter) skips the wait.
		await get_tree().create_timer(AUTO_REWARD_DELAY, false).timeout
		if run_id == _run_id and not overlay_open():
			_leave()
		return
	if standalone_rewards and deck != null and runner.result.completed:
		_show_rewards(runner.result)


## Expedition mode: hands the finished section back, once.
func _leave() -> void:
	if _left:
		return
	_left = true
	finished.emit(runner.result, runner.state)


func _expedition_footer(result: EncounterResult) -> String:
	if not result.completed and fingertips_ready:
		return "Fingertips! You catch the rock and hang on with %d Grip. This saves you once a run." % ExpeditionState.FINGERTIPS_GRIP
	if not result.completed:
		return "A fall ends the expedition."
	return "Choose your reward next, then back to the mountain."


## Seconds on the top before the rewards open by themselves (expedition).
const AUTO_REWARD_DELAY := 1.6


## Waits for the player to finish with the open decision window.
func _handle_window() -> void:
	if not runner.has_open_window():
		return
	if _smoke:
		_smoke_decide()
		runner.continue_climb()
		return
	hud.open_window(runner)
	_in_window = true
	_update_hint()
	await _window_closed
	_in_window = false
	hud.close_window()
	_update_hint()


func _smoke_decide() -> void:
	if runner.window.kind != DecisionWindow.Kind.HAZARD:
		return
	if _smoke_safer:
		runner.take_safer_route()
	elif _smoke_ward:
		for card in runner.active_cards:
			if card.family_id() == &"calculated_risk":
				var why := runner.play_active(card)
				print("played Calculated Risk" if why == "" else "could not play Calculated Risk: " + why)
				if why != "" and auto_play:
					runner.take_safer_route()


## The decision window's choice, confirmed by the player. The simulation
## applies it first; the HUD then animates what already happened.
func _on_option_confirmed(opt: Dictionary) -> void:
	if runner == null or not runner.has_open_window():
		return
	match int(opt.choice):
		C.CONTINUE:
			runner.continue_climb()
			_window_closed.emit()
		C.ACTIVE_CARD:
			var before := runner.trigger_log.size()
			var why := runner.play_active(opt.card)
			if why != "":
				hud.toast(why, Color("ff9a7a"))
				return
			var records := runner.trigger_log.records.slice(before)
			var passives: Array[TriggerRecord] = []
			for i in range(1, records.size()):  # the first record is the card itself
				passives.append(records[i])
			var after := runner.state.snapshot()
			hud.play_option(opt, func() -> void:
				hud.option_landed(opt, after)
				hud.show_triggers(passives)
				hud.refresh_window())
		C.SAFER_ROUTE:
			if runner.take_safer_route():
				var after := runner.state.snapshot()
				hud.play_option(opt, func() -> void:
					hud.option_landed(opt, after)
					hud.refresh_window())
			elif runner.safer_route_blocked():
				hud.toast(runner.why_no_safer_route(), Color("ff9a7a"))


## Raise the stakes (Stage 5): a higher target for a second reward pick.
func _on_stakes_requested() -> void:
	if runner == null or not runner.raise_stakes():
		return
	hud.set_target(runner.target_points, runner.state.score, target_slip_grip)
	hud.toast("Stakes raised: the target is %s. Meet it for a second card pick." % UIStyle.thousands(runner.target_points), UIStyle.GOLD, 2.6)
	hud.refresh_window()


## A hand card dropped for Stamina (Stage 4): the simulation applies it,
## then the card falls out of the hand and the Stamina lands.
func _on_option_dropped(opt: Dictionary) -> void:
	if runner == null or not runner.has_open_window():
		return
	var gain := runner.drop_gain()
	var why := runner.drop_card(opt.card)
	if why != "":
		hud.toast(why, Color("ff9a7a"))
		return
	var after := runner.state.snapshot()
	hud.decision.animate_drop(opt, func() -> void:
		hud.option_dropped_landed(gain, after)
		hud.refresh_window())


# ---- Build order -------------------------------------------------------------------

## The build can change only between encounters: before the first move or
## after the section has ended (its last move and finish have played).
func can_reorder() -> bool:
	return runner == null or _section_over or not runner.has_started_climbing()


## True once the section's ending has played and Enter may leave it.
func is_section_over() -> bool:
	return _section_over


func _update_lock() -> void:
	if can_reorder() and InputMode.using_pad():
		hud.set_build_locked(false, "%s / %s pick a card, then ← → move it" % [InputMode.pad_name("lb"), InputMode.pad_name("rb")])
	elif can_reorder():
		hud.set_build_locked(false, "Drag to reorder  ·  or press 1-%d, then ← →" % mini(cards.size(), 9))
	else:
		hud.set_build_locked(true, "Locked while climbing  ·  reorder before or after the climb")
		if _selected_card >= 0:
			_selected_card = -1
			hud.set_selected_card(-1)


func _toggle_passive(index: int) -> void:
	if not can_reorder():
		hud.toast("The build is locked while climbing. Reorder before or after the climb.", UIStyle.CREAM_DIM)
		return
	_selected_card = -1 if _selected_card == index else index
	hud.set_selected_card(_selected_card)


func _move_selected(step: int) -> void:
	if _selected_card < 0:
		return
	_reorder(_selected_card, _selected_card + step)


## Moves a passive card. Before the climb the running encounter takes the
## new order at once (nothing has resolved yet), so the decision window's
## previews update; after the section it applies to the next climb.
func _reorder(from: int, to: int) -> void:
	if not can_reorder():
		hud.toast("The build is locked while climbing. Reorder before or after the climb.", UIStyle.CREAM_DIM)
		return
	if from < 0 or from >= cards.size() or to < 0 or to >= cards.size() or from == to:
		return
	if deck != null:
		deck.move_in_build(from, to)
	var card := cards[from]
	cards.remove_at(from)
	cards.insert(to, card)
	if _selected_card >= 0:
		_selected_card = to
	if runner != null and not runner.is_finished():
		runner.cards.move_card(from, to)
	hud.row.setup(cards)
	hud.set_selected_card(_selected_card)
	_update_lock()
	if hud.window_open():
		hud.refresh_window()
	var names: PackedStringArray = []
	for c in cards:
		names.append(c.display_name)
	hud.toast("Build order: " + "  ▸  ".join(names), UIStyle.SANDSTONE_LIGHT, 2.2)


# ---- Input -------------------------------------------------------------------------

# ---- Rewards and the deck editor ------------------------------------------------

func _build_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 20
	add_child(_overlay)
	_rewards = RewardScreen.new()
	_overlay.add_child(_rewards)
	_rewards.deck_requested.connect(open_deck_editor)
	_editor = DeckEditor.new()
	_overlay.add_child(_editor)
	_editor.closed.connect(_on_editor_closed)


## True when Esc has something to clear in the climb (a picked option in
## the open window, or a selected card); otherwise Esc opens the pause menu.
func wants_escape() -> bool:
	if overlay_open():
		return true
	if hud.window_open() and hud.decision.selected_id() != "":
		return true
	if hud.target_details_open():
		return true
	return _selected_card >= 0


func overlay_open() -> bool:
	return (_rewards != null and _rewards.is_open()) or (_editor != null and _editor.is_open())


func _show_rewards(result: EncounterResult) -> void:
	_reward_pending = true
	_rewards_given += 1
	var seed := hash([_rewards_given, Time.get_ticks_usec()])
	_rewards.show_rewards(deck, result, seed)
	# The result panel, build row and hints would show through the reward's
	# dimmed backdrop; they come back once the reward is taken.
	hud.visible = false
	var choice: Dictionary = await _rewards.finished
	hud.visible = true
	_reward_pending = false
	if String(choice.get("text", "")) != "":
		hud.toast(choice.text, UIStyle.GOLD, 2.6)
	_after_deck_change()
	_update_hint()


## Opens the deck editor if the deck may change now: before the first move,
## after the section, or from the reward screen.
func open_deck_editor() -> void:
	if deck == null or _editor.is_open():
		return
	if not can_reorder():
		hud.toast("Your deck is locked while climbing. Change it before or after the climb.", UIStyle.CREAM_DIM)
		return
	if expedition_mode and runner != null and runner.is_finished() and not runner.result.completed:
		return  # the fall ended the expedition: nothing left to build for
	_editor.open(deck)


func _on_editor_closed(changed: bool) -> void:
	if not changed:
		return
	if _rewards.is_open():
		_rewards.refresh_notes()
	if runner != null and not runner.has_started_climbing() and not runner.is_finished():
		play()  # nothing has resolved yet: restart with the new loadout
	else:
		_after_deck_change()


## Shows the deck's loadout in the passive row after the section.
func _after_deck_change() -> void:
	if deck == null:
		return
	cards = deck.build_cards()
	active_cards = deck.active_cards()
	if expedition_mode:
		hud.set_supplies(deck.supplies)
	_selected_card = -1
	hud.row.setup(cards)
	hud._layout()  # the row's width depends on how many cards it holds
	hud.set_selected_card(-1)
	_update_lock()


## Shift was held with the key being handled (Shift+Tab, the controller's LB).
var _shift_tab: bool = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_shift_tab = event.shift_pressed
		handle_key(event.keycode)
		_shift_tab = false


## Tab / Shift+Tab (RB / LB on a controller): pick the next passive card,
## then ← → move it. Same rules as 1-4.
func _cycle_passive(step: int) -> void:
	if cards.is_empty():
		return
	var n := mini(cards.size(), 9)
	var next := (0 if step > 0 else n - 1) if _selected_card < 0 else posmod(_selected_card + step, n)
	if _selected_card == next:
		return
	_toggle_passive(next)


## The hint line follows the device (keys or controller buttons).
func on_input_device_changed() -> void:
	_update_hint()
	_update_lock()


## Keyboard shortcuts complement the mouse; both drive the same actions.
func handle_key(keycode: Key) -> void:
	if overlay_open() or _reward_pending:
		return
	var window := hud.window_open()
	match keycode:
		KEY_D:
			open_deck_editor()
		KEY_R:
			# R is the fourth hand card in a decision window, restart otherwise.
			if window:
				hud.decision.key_option("r")
			elif not expedition_mode:
				play()
		KEY_T:
			if window:
				hud.decision.key_option("t")
		KEY_Y:
			if window:
				hud.decision.key_option("y")
		KEY_Q:
			if window:
				hud.decision.key_option("q")
		KEY_W:
			if window:
				hud.decision.key_option("w")
		KEY_E:
			if window:
				hud.decision.key_option("e")
		KEY_S:
			if window:
				hud.decision.key_option("s")
		KEY_C:
			if window:
				hud.decision.key_drop()
		KEY_B:
			if window:
				hud.decision.key_stakes()
		KEY_ENTER, KEY_KP_ENTER:
			if window:
				hud.decision.key_enter()
			elif runner != null and _section_over:
				if expedition_mode:
					_leave()
				else:
					play()
		KEY_H:
			# Minimise or open the side panels of a pause.
			if window:
				hud.decision.toggle_panels()
		KEY_P:
			hud.toggle_target_details()
		KEY_ESCAPE:
			if hud.target_details_open():
				hud.toggle_target_details()
			elif window:
				hud.decision.key_cancel()
			elif _selected_card >= 0:
				_selected_card = -1
				hud.set_selected_card(-1)
		KEY_SPACE:
			# The controller's X drops the picked card in a pause (Stage 4).
			if window and InputMode.using_pad() and hud.decision.selected_id() != "":
				hud.decision.key_drop()
				return
			_speed_index = (_speed_index + 1) % SPEEDS.size()
			remembered_speed_index = _speed_index
			if not _skipping:
				presenter.playback_speed = SPEEDS[_speed_index]
			_update_hint()
		KEY_F:
			if not window and runner != null and not runner.is_finished():
				_skipping = not _skipping
				presenter.playback_speed = SKIP_SPEED if _skipping else SPEEDS[_speed_index]
				if _skipping:
					hud.top.combo.finish_count()
				_update_hint()
		KEY_LEFT, KEY_RIGHT:
			# A picked passive card moves; otherwise, in a pause, ← → walk
			# the hand (the controller's way to pick a card).
			var dir := -1 if keycode == KEY_LEFT else 1
			if _selected_card < 0 and window:
				hud.decision.key_cycle(dir)
			else:
				_move_selected(dir)
		KEY_TAB:
			# The passive row is under the hand during a pause. Before a
			# climb, the controller's RB raises the stakes (Stage 5).
			if window and InputMode.using_pad() and not _shift_tab and hud.decision.stakes_offered():
				hud.decision.key_stakes()
			if not window:
				_cycle_passive(-1 if _shift_tab else 1)
		KEY_F9:
			# Painted look off and on, to compare with the plain 3D view.
			PaintedLook.set_enabled(self, not PaintedLook.enabled)
		_:
			var n: int = keycode - KEY_1
			if n >= 0 and n < mini(cards.size(), 9):
				_toggle_passive(n)


func _update_hint() -> void:
	if InputMode.using_pad():
		var pad_deck := "   ·   %s deck" % InputMode.pad_name("y") if deck != null else ""
		var pad_speed := "%s speed x%d   ·   %s %s" % [InputMode.pad_name("x"), int(SPEEDS[_speed_index]), InputMode.pad_name("rt"), "skipping to the next choice" if _skipping else "skip to the next choice"]
		var pad_cards := "← → choose, %s play   ·   %s panels   ·   %s target   ·   " % [InputMode.pad_name("accept"), InputMode.pad_name("ls"), InputMode.pad_name("rs")]
		if expedition_mode:
			hud.set_hint("%s%s%s%s" % [pad_cards, pad_speed, pad_deck, "   ·   %s pause" % InputMode.pad_name("start") if pause_hint else ""])
		else:
			hud.set_hint("%s%s%s" % [pad_cards, pad_speed, pad_deck])
		return
	var K := KeyBindings.label
	var deck_hint := "   ·   %s deck" % K.call(KEY_D) if deck != null else ""
	if _in_window:
		# Time stands still in a pause, so speed and skip don't apply, and the
		# window's own hint is centred under the hand: keep this one short.
		if expedition_mode:
			hud.set_hint("%s deck   ·   %s panels   ·   %s target%s" % [K.call(KEY_D), K.call(KEY_H), K.call(KEY_P), "   ·   Esc pause" if pause_hint else ""])
		else:
			hud.set_hint("R restart%s" % deck_hint)
		return
	var speed := "%s speed x%d   ·   %s %s" % [K.call(KEY_SPACE), int(SPEEDS[_speed_index]), K.call(KEY_F), "skipping to the next choice" if _skipping else "skip to the next choice"]
	if expedition_mode:
		hud.set_hint("%s%s   ·   %s panels   ·   %s target%s" % [speed, deck_hint, K.call(KEY_H), K.call(KEY_P), "   ·   Esc pause" if pause_hint else ""])
	else:
		hud.set_hint("R restart   ·   %s%s" % [speed, deck_hint])


## Back to the chosen speed once a choice comes up or the section ends.
func _stop_skipping() -> void:
	if not _skipping:
		return
	_skipping = false
	if not _smoke:
		presenter.playback_speed = SPEEDS[_speed_index]
	_update_hint()


# ---- Screen positions for the HUD ---------------------------------------------------

func _climber_screen_pos() -> Vector2:
	var p := presenter.climber_root.global_position + Vector3(0, 0.9, 0)
	if camera.is_position_behind(p):
		return get_viewport().get_visible_rect().size * 0.5
	return camera.unproject_position(p)


## The end of the next hazard beat on the climb path (x < 0 when none).
func _hazard_screen_pos() -> Vector2:
	if runner == null or not runner.has_next_beat():
		return Vector2(-1, -1)
	var i := runner.next_beat_index
	if not route.beats[i].has_hazard():
		return Vector2(-1, -1)
	var curve := presenter.path.curve
	var point := presenter.beat_end_points[i] if not presenter.beat_end_points.is_empty() else i + 1
	var world := presenter.path.to_global(curve.get_point_position(point)) + Vector3(0, 0.7, 0)
	if camera.is_position_behind(world):
		return Vector2(-1, -1)
	return camera.unproject_position(world)


func _finish_smoke() -> void:
	var expected_end := presenter.offset_for_beat_end(route.beat_count() - 1)
	var at_end := absf(presenter.follow.progress - expected_end) < 0.05
	print(runner.result.describe())
	if runner.result.completed and not at_end:
		printerr("SMOKE FAIL: climber did not reach the end of the path (%.2f of %.2f)" % [presenter.follow.progress, expected_end])
		get_tree().quit(1)
		return
	print("SMOKE OK")
	get_tree().quit(0)


# ---- Jeff's lines -----------------------------------------------------------------

func _say(line: String) -> void:
	if _smoke or jeff_bark == null:
		return
	jeff_bark.say(line, presenter.playback_speed)
	_beats_since_bark = 0


## Something happening part-way through a move (ClimbPresenter.moment): the
## camera jolts and Jeff speaks as it happens, not after the move.
func _on_moment(kind: StringName, r: BeatResolution) -> void:
	var n := (r.beat_index if r != null else 0) + hash(route.id)
	match kind:
		&"slip":
			camera.shake(0.12)
			_juice_hit(0.07)
			hud.feedback.edge_flash(UIStyle.BAD, 0.4)
			_say(LoreText.jeff_line(&"slip", n))
		&"top_slip":
			camera.shake(0.08)
		&"fall":
			camera.shake(0.18)
			_juice_hit(0.11)
			hud.feedback.edge_flash(UIStyle.BAD, 0.6, 0.9)
			camera.focus = presenter.climber_root  # follow him down
			_say(LoreText.jeff_line(&"fall", n))
		&"land":
			camera.shake(0.3)


## A split-second freeze (HitStop), only at normal speeds and never while
## skipping or in smoke runs.
func _juice_hit(seconds: float) -> void:
	if _smoke or _skipping or presenter.playback_speed >= 4.0:
		return
	HitStop.hit(get_tree(), seconds)


## A line for the move just played: always on a ledge or the safer route
## (a slip's line comes as it happens); after a perfect move only now and then.
func _bark_for(r: BeatResolution) -> void:
	_beats_since_bark += 1
	var n := r.beat_index + hash(route.id)
	match r.outcome:
		BeatResolution.Outcome.REST:
			_say(LoreText.jeff_line(&"rest", n))
		BeatResolution.Outcome.SAFE:
			_say(LoreText.jeff_line(&"safe", n))
		BeatResolution.Outcome.PERFECT:
			if _beats_since_bark >= 4:
				_say(LoreText.jeff_line(&"perfect", n))


## 0 to 2 for the act this section is in (0 without one).
func _act_index() -> int:
	if act == null:
		return 0
	match act.id:
		&"glacier":
			return 1
		&"summit_ridge":
			return 2
	return 0
