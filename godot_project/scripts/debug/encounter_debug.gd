extends Control
## Debug panel for the climbing simulation (no art).
##
## Pick cards, optionally prepare a hazard ward (placeholder for the
## Calculated Risk active card), then run the whole encounter or step one
## beat at a time. Output also goes to the Output panel / stdout.
##
## Headless: godot --headless --path godot_project -- --autorun
## runs two scenarios (with and without the ward), prints them and quits.

const ROUTE_PATH := "res://resources/encounters/broken_ridge.tres"
const CARD_PATHS: Array[String] = [
	"res://resources/cards/dynamic_climber.tres",
	"res://resources/cards/flow_state.tres",
	"res://resources/cards/summiteers_watch.tres",
	"res://resources/cards/precision_footwork.tres",
]

var _route: RouteDefinition
var _cards: Array[CardDefinition] = []
var _card_toggles: Array[CheckBox] = []
var _ward_toggle: CheckBox
var _output: RichTextLabel
var _runner: EncounterRunner


func _ready() -> void:
	_route = load(ROUTE_PATH) as RouteDefinition
	for path in CARD_PATHS:
		_cards.append(load(path) as CardDefinition)
	if "--autorun" in OS.get_cmdline_user_args():
		_autorun()
		return
	_build_ui()
	_reset()


func _autorun() -> void:
	for use_ward in [false, true]:
		var runner := _make_runner(_cards, use_ward)
		runner.run_to_end()
		print("==== %s ====" % ("WITH hazard ward (Calculated Risk placeholder)" if use_ward else "No hazard ward"))
		print("\n".join(EncounterReport.format_encounter(runner)))
		print("")
	get_tree().quit(0)


func _make_runner(cards: Array[CardDefinition], use_ward: bool) -> EncounterRunner:
	var state := RunState.new()
	state.hazard_wards = 1 if use_ward else 0
	var manager := CardManager.new()
	for card in cards:
		manager.add_card(card)
	return EncounterRunner.new(state, _route, manager)


func _selected_cards() -> Array[CardDefinition]:
	var selected: Array[CardDefinition] = []
	for i in _cards.size():
		if _card_toggles[i].button_pressed:
			selected.append(_cards[i])
	return selected


func _reset() -> void:
	_runner = _make_runner(_selected_cards(), _ward_toggle.button_pressed)
	_output.clear()
	_write("\n".join(_route.preview_lines()))
	_write("Ready. Run or step the encounter.\n")


func _on_run_pressed() -> void:
	_reset()
	while _runner.has_next_beat() or _runner.status == EncounterRunner.Status.NOT_STARTED:
		_step_once()


func _on_step_pressed() -> void:
	if _runner.is_finished():
		_reset()
	_step_once()


func _step_once() -> void:
	var r := _runner.step()
	_write("\n".join(EncounterReport.format_beat(r, _runner.state.snapshot())))
	if _runner.is_finished():
		_write("\n" + _runner.result.describe())


func _write(text: String) -> void:
	print(text)
	_output.append_text(text + "\n")


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)

	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)

	var controls := VBoxContainer.new()
	controls.custom_minimum_size = Vector2(300, 0)
	root.add_child(controls)

	var title := Label.new()
	title.text = "Climb simulation debug"
	title.add_theme_font_size_override("font_size", 20)
	controls.add_child(title)

	var cards_label := Label.new()
	cards_label.text = "Build (trigger order = list order):"
	controls.add_child(cards_label)
	for card in _cards:
		var toggle := CheckBox.new()
		toggle.text = card.display_name
		toggle.tooltip_text = card.description
		toggle.button_pressed = true
		toggle.toggled.connect(func(_on: bool) -> void: _reset())
		controls.add_child(toggle)
		_card_toggles.append(toggle)

	_ward_toggle = CheckBox.new()
	_ward_toggle.text = "Prepare hazard ward (Calculated Risk stand-in)"
	_ward_toggle.toggled.connect(func(_on: bool) -> void: _reset())
	controls.add_child(_ward_toggle)

	var run_button := Button.new()
	run_button.text = "Run encounter"
	run_button.pressed.connect(_on_run_pressed)
	controls.add_child(run_button)

	var step_button := Button.new()
	step_button.text = "Step one beat"
	step_button.pressed.connect(_on_step_pressed)
	controls.add_child(step_button)

	var reset_button := Button.new()
	reset_button.text = "Reset"
	reset_button.pressed.connect(_reset)
	controls.add_child(reset_button)

	_output = RichTextLabel.new()
	_output.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_output.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_output.scroll_following = true
	_output.selection_enabled = true
	root.add_child(_output)
