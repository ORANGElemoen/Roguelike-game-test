class_name ClimbHUD
extends CanvasLayer

## Decision panel buttons. The encounter scene decides what they do.
signal active_card_pressed(index: int)
signal safer_route_pressed
signal continue_pressed
## Climbing screen HUD, laid out as in the design doc (section 11.1):
## top: section info, Grip, Stamina, Momentum; top right: combo and score;
## upcoming-movement preview; bottom: the build's cards, which flash when
## they trigger; a short trigger feed; a centre banner for outcomes.
##
## Built in code so it stays easy to change while the UI design is open.
## It only displays values handed to it; it never reads the simulation live.

const ACCENT := Color(0.95, 0.45, 0.12)
const PANEL_BG := Color(0.06, 0.07, 0.09, 0.72)
const GOOD := Color(0.55, 0.85, 0.55)
const BAD := Color(0.95, 0.4, 0.35)

var _section_label: Label
var _sub_label: Label
var _grip_bar: ProgressBar
var _grip_value: Label
var _stamina_bar: ProgressBar
var _stamina_value: Label
var _momentum_value: Label
var _combo_label: Label
var _score_label: Label
var _upcoming_title: Label
var _upcoming_body: Label
var _feed: VBoxContainer
var _banner: Label
var _hint: Label
var _cards_row: HBoxContainer
var _card_panels: Dictionary = {}  # card_id -> PanelContainer
var _decision: PanelContainer
var _decision_box: VBoxContainer
var _banner_tween: Tween


func _ready() -> void:
	layer = 10
	_build()


func setup(route: RouteDefinition, cards: Array[CardDefinition], state: Dictionary, max_grip: int, max_stamina: int) -> void:
	_section_label.text = route.display_name.to_upper()
	_grip_bar.max_value = max_grip
	_stamina_bar.max_value = max_stamina
	for child in _cards_row.get_children():
		child.queue_free()
	_card_panels.clear()
	for i in cards.size():
		var card := cards[i]
		var panel := _card_panel(card, i + 1)
		_cards_row.add_child(panel)
		_card_panels[card.id] = panel
	for child in _feed.get_children():
		child.queue_free()
	_banner.modulate.a = 0.0
	show_state(state)
	set_beat_info(0, route.beat_count(), route.danger_label)


func set_beat_info(beat_number: int, total: int, danger: String) -> void:
	var where := "Start" if beat_number == 0 else "Beat %d / %d" % [beat_number, total]
	_sub_label.text = "Climbing encounter · %s · Danger: %s" % [where, danger]


func show_state(s: Dictionary) -> void:
	_grip_bar.value = s.grip
	_grip_value.text = "%d / %d" % [s.grip, _grip_bar.max_value]
	_stamina_bar.value = s.stamina
	_stamina_value.text = "%d / %d" % [s.stamina, _stamina_bar.max_value]
	_momentum_value.text = str(s.momentum)
	_combo_label.text = "x%.1f" % s.multiplier
	_score_label.text = _thousands(s.score)


func show_upcoming(beat: BeatDefinition) -> void:
	if beat == null:
		_upcoming_title.text = "Upcoming movement"
		_upcoming_body.text = "Route complete."
		return
	_upcoming_title.text = "Upcoming: %s" % beat.display_name
	var lines: PackedStringArray = []
	if beat.is_rest():
		lines.append("Rest: +%d Stamina, +%d Grip." % [beat.stamina_restore, beat.grip_restore])
	else:
		lines.append("Costs %d Stamina, %d Grip. %d points." % [beat.stamina_cost, beat.grip_cost, beat.base_points])
		if beat.is_difficult:
			lines.append("Difficult movement.")
		if beat.has_hazard():
			lines.append("Hazard: %s (-%d Grip if unprepared)." % [beat.hazard_name, beat.hazard_severity])
	_upcoming_body.text = "\n".join(lines)


func show_triggers(records: Array[TriggerRecord]) -> void:
	# Oldest at the top, in trigger order, so the chain reads downwards.
	for record in records:
		var line := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = PANEL_BG
		style.set_corner_radius_all(6)
		style.set_content_margin_all(6)
		line.add_theme_stylebox_override("panel", style)
		var text := Label.new()
		if record.is_limit_note:
			text.text = "Chain stopped: %s" % record.effect_text
		else:
			text.text = "%s: %s" % [record.card_name, record.effect_text]
		text.add_theme_color_override("font_color", ACCENT.lightened(0.35))
		text.add_theme_font_size_override("font_size", 14)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(text)
		_feed.add_child(line)
		var t := line.create_tween()
		t.tween_interval(3.0)
		t.tween_property(line, "modulate:a", 0.0, 0.8)
		t.tween_callback(line.queue_free)
		_flash_card(record.card_id)
	while _feed.get_child_count() > 6:
		var oldest := _feed.get_child(0)
		_feed.remove_child(oldest)
		oldest.queue_free()


## Outlines the card the player has picked to move (-1 = none).
func set_selected_card(index: int) -> void:
	var panels := _cards_row.get_children()
	for i in panels.size():
		var panel := panels[i] as PanelContainer
		var style := panel.get_theme_stylebox("panel") as StyleBoxFlat
		if style:
			style.border_color = Color.WHITE if i == index else ACCENT.darkened(0.3)
			style.set_border_width_all(4 if i == index else 2)


## Shows the decision window: the active cards (greyed out with the reason
## when they can't be played), the safer route at hazards, and Continue.
func show_window(window: DecisionWindow, runner: EncounterRunner) -> void:
	for child in _decision_box.get_children():
		child.queue_free()
	var title := _label(_decision_box, window.title().to_upper(), 16, ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var info := "Play one active card, " if not window.acted else "Done. "
	if not window.acted and window.allows_safer_route():
		info += "take the safer route, "
	info += "or continue." if not window.acted else "Continue when ready."
	_label(_decision_box, info, 13, Color(0.9, 0.9, 0.9)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_decision_box.add_child(row)
	const KEYS := ["Q", "W", "E"]
	for i in runner.active_cards.size():
		var card := runner.active_cards[i]
		var why := runner.why_not_playable(card)
		var button := Button.new()
		button.text = "[%s] %s\n%s\nCost: %s" % [KEYS[i], card.display_name, card.description, card.cost_text()]
		button.custom_minimum_size = Vector2(170, 0)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", 13)
		button.disabled = why != ""
		button.tooltip_text = why if why != "" else card.description
		button.pressed.connect(func() -> void: active_card_pressed.emit(i))
		row.add_child(button)
	if window.kind == DecisionWindow.Kind.HAZARD:
		var safer := Button.new()
		safer.text = "[S] Safer route\nNo hazard damage, half points, no Momentum, combo kept"
		safer.custom_minimum_size = Vector2(170, 0)
		safer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		safer.add_theme_font_size_override("font_size", 13)
		safer.disabled = not window.allows_safer_route()
		safer.pressed.connect(func() -> void: safer_route_pressed.emit())
		row.add_child(safer)
	var go := Button.new()
	go.text = "[Enter] Continue"
	go.custom_minimum_size = Vector2(160, 36)
	go.pressed.connect(func() -> void: continue_pressed.emit())
	var go_row := HBoxContainer.new()
	go_row.alignment = BoxContainer.ALIGNMENT_CENTER
	go_row.add_child(go)
	_decision_box.add_child(go_row)
	_decision.visible = true


func hide_window() -> void:
	_decision.visible = false


func show_outcome(r: BeatResolution) -> void:
	match r.outcome:
		BeatResolution.Outcome.PERFECT:
			banner("PERFECT  +%d" % r.points_awarded, GOOD)
		BeatResolution.Outcome.SUCCESS:
			banner("+%d" % r.points_awarded, Color.WHITE)
		BeatResolution.Outcome.SLIP:
			banner("SLIP! %s" % r.beat.hazard_name, BAD)
		BeatResolution.Outcome.FALL:
			banner("FALLEN", BAD)
		BeatResolution.Outcome.REST:
			banner("Resting", Color(0.7, 0.85, 1.0))
		BeatResolution.Outcome.SAFE:
			banner("Safer route  +%d" % r.points_awarded, Color(0.7, 0.85, 1.0))


func show_result(result: EncounterResult) -> void:
	if result.completed:
		banner("SECTION COMPLETE  +%s" % _thousands(result.score_gained), GOOD, 4.0)
	else:
		banner("EXPEDITION OVER", BAD, 4.0)


func set_hint(text: String) -> void:
	_hint.text = text


func banner(text: String, color: Color, hold: float = 1.0) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	if _banner_tween and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner.modulate.a = 1.0
	_banner_tween = _banner.create_tween()
	_banner_tween.tween_interval(hold)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.5)


# ---- Layout ---------------------------------------------------------------

func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top-left: section info and resource bars.
	var top := _panel(root, Control.PRESET_TOP_LEFT, Vector2(16, 16))
	var top_box := VBoxContainer.new()
	top.add_child(top_box)
	_section_label = _label(top_box, "", 22, ACCENT)
	_sub_label = _label(top_box, "", 13, Color(0.85, 0.85, 0.85))
	var bars := HBoxContainer.new()
	bars.add_theme_constant_override("separation", 18)
	top_box.add_child(bars)
	var grip := _stat(bars, "GRIP", Color(0.95, 0.55, 0.2))
	_grip_bar = grip[0]
	_grip_value = grip[1]
	var stamina := _stat(bars, "STAMINA", Color(0.35, 0.7, 0.95))
	_stamina_bar = stamina[0]
	_stamina_value = stamina[1]
	var mom := VBoxContainer.new()
	bars.add_child(mom)
	_label(mom, "MOMENTUM", 12, Color(0.8, 0.8, 0.8))
	_momentum_value = _label(mom, "0", 22, Color.WHITE)

	# Top-right: combo and score.
	var combo := _panel(root, Control.PRESET_TOP_RIGHT, Vector2(-16, 16))
	var combo_box := VBoxContainer.new()
	combo_box.alignment = BoxContainer.ALIGNMENT_END
	combo.add_child(combo_box)
	_label(combo_box, "CURRENT COMBO", 12, Color(0.8, 0.8, 0.8)).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo_label = _label(combo_box, "x1.0", 40, ACCENT)
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label(combo_box, "CLIMBING SCORE", 12, Color(0.8, 0.8, 0.8)).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score_label = _label(combo_box, "0", 30, Color.WHITE)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# Right: trigger feed under the combo panel.
	_feed = VBoxContainer.new()
	_feed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_feed.position = Vector2(-356, 190)
	_feed.custom_minimum_size = Vector2(340, 0)
	_feed.size = Vector2(340, 0)
	_feed.add_theme_constant_override("separation", 4)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_feed)

	# Left middle: upcoming movement.
	var up := _panel(root, Control.PRESET_CENTER_LEFT, Vector2(16, -40))
	var up_box := VBoxContainer.new()
	up_box.custom_minimum_size = Vector2(300, 0)
	up.add_child(up_box)
	_upcoming_title = _label(up_box, "Upcoming movement", 16, ACCENT)
	_upcoming_body = _label(up_box, "", 14, Color(0.9, 0.9, 0.9))
	_upcoming_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# Bottom: active build cards.
	var bottom := _panel(root, Control.PRESET_CENTER_BOTTOM, Vector2(0, -16))
	var bottom_box := VBoxContainer.new()
	bottom.add_child(bottom_box)
	_label(bottom_box, "BUILD: cards resolve left to right. Press a card's number, then ← → to move it.", 12, Color(0.8, 0.8, 0.8))
	_cards_row = HBoxContainer.new()
	_cards_row.add_theme_constant_override("separation", 10)
	bottom_box.add_child(_cards_row)

	# Decision window panel (hidden until a window opens).
	_decision = _panel(root, Control.PRESET_CENTER, Vector2(0, 110))
	_decision.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_decision.grow_vertical = Control.GROW_DIRECTION_BOTH
	_decision.mouse_filter = Control.MOUSE_FILTER_STOP
	_decision_box = VBoxContainer.new()
	_decision_box.add_theme_constant_override("separation", 8)
	_decision.add_child(_decision_box)
	_decision.visible = false

	# Centre banner.
	_banner = Label.new()
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", 44)
	_banner.add_theme_color_override("font_outline_color", Color.BLACK)
	_banner.add_theme_constant_override("outline_size", 10)
	_banner.custom_minimum_size = Vector2(900, 60)
	_banner.position = Vector2(-450, -180)
	_banner.modulate.a = 0.0
	root.add_child(_banner)

	# Bottom-left: controls hint.
	_hint = Label.new()
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.position = Vector2(16, -30)
	_hint.add_theme_font_size_override("font_size", 13)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.add_theme_constant_override("outline_size", 4)
	root.add_child(_hint)


func _panel(parent: Control, preset: int, offset: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.set_corner_radius_all(8)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	panel.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	# Grow towards the inside of the screen from the chosen corner.
	match preset:
		Control.PRESET_TOP_RIGHT:
			panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		Control.PRESET_CENTER_BOTTOM:
			panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
			panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		Control.PRESET_CENTER_LEFT:
			panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.position += offset
	return panel


func _label(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _stat(parent: Node, title: String, color: Color) -> Array:
	var box := VBoxContainer.new()
	parent.add_child(box)
	_label(box, title, 12, Color(0.8, 0.8, 0.8))
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(170, 14)
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(4)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.12)
	bg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", bg)
	box.add_child(bar)
	var value := _label(box, "", 18, Color.WHITE)
	return [bar, value]


func _card_panel(card: CardDefinition, position: int) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.12, 0.09, 0.95)
	style.border_color = ACCENT.darkened(0.3)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(170, 64)
	panel.tooltip_text = card.description
	var box := VBoxContainer.new()
	panel.add_child(box)
	_label(box, "%d. %s" % [position, card.display_name.to_upper()], 13, ACCENT.lightened(0.2))
	var desc := _label(box, card.description, 11, Color(0.85, 0.85, 0.85))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(160, 0)
	return panel


func _flash_card(card_id: StringName) -> void:
	var panel: PanelContainer = _card_panels.get(card_id)
	if panel == null:
		return
	var t := panel.create_tween()
	panel.modulate = Color(1.8, 1.5, 1.0)
	t.tween_property(panel, "modulate", Color.WHITE, 0.6)


static func _thousands(value: int) -> String:
	var s := str(absi(value))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if value < 0 else "") + s + out
