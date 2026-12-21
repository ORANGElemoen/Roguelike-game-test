extends Node3D
## Climbing encounter scene (Phase 2): the climber automatically climbs the
## route, driven by the simulation.
##
## Flow per beat: show the upcoming beat → the simulation resolves it
## (EncounterRunner.step) → cards trigger → the presenter animates the
## already-decided result → the HUD shows the new values. Animation can never
## change an outcome.
##
## Decision windows pause the climb before it starts, before each hazard and
## on each resting ledge: play one active card (Q W E), take the safer route
## at a hazard (S), or continue (Enter).
##
## Other keys: R restart · Space playback speed (x1, x2, x4) · 1-9 pick a
## passive card, ← → move it in the build (the climb restarts).
## Headless check: godot --headless -- --smoke  (windows are passed)
##   add --ward to play Calculated Risk at the hazard, --safer for the safer route.

@export var route: RouteDefinition
@export var cards: Array[CardDefinition] = []
## Active cards taken into the climb (up to 3).
@export var active_cards: Array[CardDefinition] = []

@onready var presenter: ClimbPresenter = $ClimbPresenter
@onready var hud: ClimbHUD = $ClimbHUD
@onready var camera: FollowCamera = $Camera

const SPEEDS: Array[float] = [1.0, 2.0, 4.0]

var runner: EncounterRunner
var _run_id: int = 0
var _speed_index: int = 0
var _smoke: bool = false
var _smoke_ward: bool = false
var _smoke_safer: bool = false
var _selected_card: int = -1

signal _window_closed


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_smoke = "--smoke" in args
	_smoke_ward = "--ward" in args
	_smoke_safer = "--safer" in args
	hud.active_card_pressed.connect(_play_active)
	hud.safer_route_pressed.connect(_take_safer_route)
	hud.continue_pressed.connect(_continue)
	if _smoke:
		presenter.playback_speed = 20.0
		get_tree().create_timer(30.0).timeout.connect(func() -> void:
			printerr("SMOKE FAIL: encounter did not finish in time")
			get_tree().quit(1))
	if presenter.beat_count_on_path() != route.beat_count():
		push_error("Route has %d beats but the climb path has %d segments" % [route.beat_count(), presenter.beat_count_on_path()])
	play()


func play() -> void:
	_run_id += 1
	var run_id := _run_id
	var state := RunState.new()
	var manager := CardManager.new()
	for card in cards:
		manager.add_card(card)
	runner = EncounterRunner.new(state, route, manager, active_cards)
	runner.start()

	presenter.reset_to_start()
	camera.snap()
	hud.setup(route, cards, state.snapshot(), state.max_grip, state.max_stamina)
	hud.set_selected_card.call_deferred(_selected_card)
	hud.hide_window()
	_update_hint()

	hud.show_upcoming(route.beats[0])
	await _handle_window()
	if run_id != _run_id:
		return

	while runner.has_next_beat():
		var beat: BeatDefinition = route.beats[runner.next_beat_index]
		hud.show_upcoming(beat)
		hud.set_beat_info(runner.next_beat_index + 1, route.beat_count(), route.danger_label)
		var r := runner.step()  # the simulation decides here
		await presenter.play_beat(r)
		if run_id != _run_id:
			return  # restarted mid-climb
		hud.show_state(r.state_after)
		hud.show_outcome(r)
		hud.show_triggers(r.triggers)
		if runner.has_open_window():
			hud.show_upcoming(route.beats[runner.next_beat_index])
			hud.set_beat_info(runner.next_beat_index + 1, route.beat_count(), route.danger_label)
			await _handle_window()
			if run_id != _run_id:
				return
		if _smoke:
			print("beat %d %s -> %s  grip %d stamina %d momentum %d score %d  [%s]" % [
				r.beat_index + 1, r.beat.display_name, r.outcome_name(), r.state_after.grip,
				r.state_after.stamina, r.state_after.momentum, r.state_after.score, r.trigger_chain()])

	hud.show_upcoming(null)
	hud.show_state(runner.result.final_state)
	hud.show_result(runner.result)
	await presenter.play_finish(runner.result.completed)
	if run_id != _run_id:
		return
	if _smoke:
		_finish_smoke()


## Waits for the player to finish with the open decision window.
func _handle_window() -> void:
	if not runner.has_open_window():
		return
	if _smoke:
		_smoke_decide()
		runner.continue_climb()
		return
	hud.show_window(runner.window, runner)
	await _window_closed
	hud.hide_window()


func _smoke_decide() -> void:
	if runner.window.kind != DecisionWindow.Kind.HAZARD:
		return
	if _smoke_safer:
		runner.take_safer_route()
	elif _smoke_ward:
		for card in runner.active_cards:
			if card.id == &"calculated_risk":
				var why := runner.play_active(card)
				print("played Calculated Risk" if why == "" else "could not play Calculated Risk: " + why)


func _play_active(index: int) -> void:
	if runner == null or not runner.has_open_window() or index >= runner.active_cards.size():
		return
	var before := runner.trigger_log.size()
	var why := runner.play_active(runner.active_cards[index])
	if why != "":
		hud.banner(why, ClimbHUD.BAD, 1.5)
		return
	hud.show_triggers(runner.trigger_log.records.slice(before))
	hud.show_state(runner.state.snapshot())
	hud.show_window(runner.window, runner)


func _take_safer_route() -> void:
	if runner == null or not runner.has_open_window():
		return
	if runner.take_safer_route():
		hud.banner("Taking the safer route", Color(0.7, 0.85, 1.0))
		hud.show_window(runner.window, runner)


func _continue() -> void:
	if runner == null or not runner.has_open_window():
		return
	runner.continue_climb()
	_window_closed.emit()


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


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_R:
			play()
		KEY_Q:
			_play_active(0)
		KEY_W:
			_play_active(1)
		KEY_E:
			_play_active(2)
		KEY_S:
			_take_safer_route()
		KEY_ENTER, KEY_KP_ENTER:
			_continue()
		KEY_SPACE:
			_speed_index = (_speed_index + 1) % SPEEDS.size()
			presenter.playback_speed = SPEEDS[_speed_index]
			_update_hint()
		KEY_LEFT, KEY_RIGHT:
			_move_selected(-1 if event.keycode == KEY_LEFT else 1)
		_:
			var n: int = event.keycode - KEY_1
			if n >= 0 and n < mini(cards.size(), 9):
				_selected_card = -1 if _selected_card == n else n
				hud.set_selected_card(_selected_card)


## Rearranges the build: the same cards in a new order can score differently.
func _move_selected(step: int) -> void:
	var to := _selected_card + step
	if _selected_card < 0 or to < 0 or to >= cards.size():
		return
	var card := cards[_selected_card]
	cards.remove_at(_selected_card)
	cards.insert(to, card)
	_selected_card = to
	play()


func _update_hint() -> void:
	hud.set_hint("Decision windows: Q W E active cards, S safer route, Enter continue.   R restart   Space speed x%d" % int(presenter.playback_speed))
