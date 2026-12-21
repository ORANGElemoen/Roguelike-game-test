extends Node3D
## Climbing encounter scene (Phase 2): the climber automatically climbs the
## route, driven by the simulation.
##
## Flow per beat: show the upcoming beat → the simulation resolves it
## (EncounterRunner.step) → cards trigger → the presenter animates the
## already-decided result → the HUD shows the new values. Animation can never
## change an outcome.
##
## Keys: R restart · H toggle the hazard ward (Calculated Risk stand-in) ·
## Space cycle playback speed (x1, x2, x4) · 1-9 pick a card, ← → move it
## left or right in the build (the climb restarts with the new order).
## Headless check: godot --headless res://scenes/climbing/climbing_encounter.tscn -- --smoke
## (add --ward to start with the hazard ward on).

@export var route: RouteDefinition
@export var cards: Array[CardDefinition] = []
@export var use_hazard_ward: bool = false

@onready var presenter: ClimbPresenter = $ClimbPresenter
@onready var hud: ClimbHUD = $ClimbHUD
@onready var camera: FollowCamera = $Camera

const SPEEDS: Array[float] = [1.0, 2.0, 4.0]

var runner: EncounterRunner
var _run_id: int = 0
var _speed_index: int = 0
var _smoke: bool = false
var _selected_card: int = -1


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_smoke = "--smoke" in args
	if "--ward" in args:
		use_hazard_ward = true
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
	state.hazard_wards = 1 if use_hazard_ward else 0
	var manager := CardManager.new()
	for card in cards:
		manager.add_card(card)
	runner = EncounterRunner.new(state, route, manager)
	runner.start()

	presenter.reset_to_start()
	camera.snap()
	hud.setup(route, cards, state.snapshot(), state.max_grip, state.max_stamina)
	hud.set_selected_card.call_deferred(_selected_card)
	_update_hint()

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
		KEY_H:
			use_hazard_ward = not use_hazard_ward
			play()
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
	hud.set_hint("R restart   H hazard ward (Calculated Risk stand-in): %s   Space speed x%d" % [
		"ON" if use_hazard_ward else "off", int(presenter.playback_speed)])
