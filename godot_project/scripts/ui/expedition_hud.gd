class_name ExpeditionHUD
extends CanvasLayer
## The climbing screen's interface, in clear sections:
## - top: TopHud (EncounterHeader, Grip and Stamina ResourceBars,
##   MomentumDisplay, ComboDisplay)
## - centre: the 3D climb stays clear; FeedbackLayer shows movement feedback
##   right next to the climber; a NextMovePlate (left) and the
##   TriggerTicker (right) stay small and to the sides
## - bottom: the PassiveCardRow in true resolution order
## - DecisionWindowUI when the climb pauses for a decision
##
## It only shows values handed to it and the forecasts DecisionWindowUI
## asks the simulation for; it never changes the simulation.

## A big moment the encounter can freeze on for a split second (HitStop).
signal big_moment(seconds: float)
signal option_confirmed(option: Dictionary)
## A hand card is to be dropped for Stamina (Stage 4).
signal option_dropped(option: Dictionary)
## The stakes are to be raised (Stage 5).
signal stakes_requested
signal reorder_requested(from: int, to: int)
signal passive_clicked(index: int)
## The result panel's Next plaque was pressed.
signal next_pressed
## A card in the chain was shown (Stage 6): its place in the build, its id
## and the score chips it lifted (empty for a card that only flashed).
signal card_nudged(index: int, card_id: StringName, chips: Array)
## SMASHED (twice the target, Stage 6): the camera gives a short shake
## (the camera itself honours the Screen shake setting).
signal shake_requested(amount: float)

## The climb's playback speed (set by the encounter before each move's
## feedback). At NUDGE_SKIP_SPEED and above (skipping with F) the build
## row's chips and hops are left out; cards only flash.
var playback_speed: float = 1.0
const NUDGE_SKIP_SPEED := 8.0

## The run-ending miss warning was shown this section (polish item 6).
var _miss_warned := false
## The goal panel opened by itself at the start of a climb (it fades on the
## first move; one the player opens with P stays).
var _goal_auto := false
## The ON FIRE! word while it is up (SMASHED replaces it), and the SMASHED
## banner while it is up (TOPPED OUT! gives way to it).
var _fire_popup: Label = null
var _smash_banner: Control = null
## The flame colours of the on-fire moment.
const FIRE := Color("ff7a2a")
## Callable() -> Vector2: the climber's screen position.
var climber_screen_pos: Callable = func() -> Vector2: return Vector2(640, 360)
## Callable() -> Vector2: where to mark the upcoming hazard (x < 0 = none).
var hazard_screen_pos: Callable = func() -> Vector2: return Vector2(-1, -1)

var root: Control
var top: TopHud
var next_plate: NextMovePlate
## A major challenge's special rules (hidden on other sections).
var rules_plate: CruxRulesPlate
var ticker: TriggerTicker
var row: PassiveCardRow
var decision: DecisionWindowUI
var feedback: FeedbackLayer
var result_panel: InfoPanel
## What the points target means (opened from the TARGET chip or P).
var target_panel: InfoPanel
## On the result panel: leaves the section (expedition) or climbs again.
var next_button: PlaqueButton

var _hint: Label
var _toast: Label
var _toast_tween: Tween
var _hazard_marker: HudIcon
var _hazard_next: bool = false
var _time: float = 0.0
var _last_state: Dictionary = {}


func _ready() -> void:
	layer = 10
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_hazard_marker = HudIcon.new()
	_hazard_marker.kind = HudIcon.Kind.HAZARD
	_hazard_marker.color = UIStyle.GOLD
	_hazard_marker.size = Vector2(30, 30)
	_hazard_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hazard_marker.visible = false
	root.add_child(_hazard_marker)

	top = TopHud.new()
	root.add_child(top)
	next_plate = NextMovePlate.new()
	root.add_child(next_plate)
	rules_plate = CruxRulesPlate.new()
	root.add_child(rules_plate)
	ticker = TriggerTicker.new()
	root.add_child(ticker)
	row = PassiveCardRow.new()
	row.reorder_requested.connect(func(from: int, to: int) -> void: reorder_requested.emit(from, to))
	row.card_clicked.connect(func(i: int) -> void: passive_clicked.emit(i))
	root.add_child(row)
	result_panel = InfoPanel.new()
	result_panel.visible = false
	root.add_child(result_panel)
	next_button = PlaqueButton.new()
	next_button.key_text = "Enter"
	next_button.visible = false
	next_button.pressed.connect(func() -> void: next_pressed.emit())
	result_panel.add_child(next_button)
	target_panel = InfoPanel.new()
	target_panel.visible = false
	root.add_child(target_panel)
	target_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	target_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	target_panel.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			toggle_target_details()
			target_panel.accept_event())
	top.target_pressed.connect(toggle_target_details)
	top.target_crossed.connect(_on_target_crossed)
	decision = DecisionWindowUI.new()
	decision.climber_screen_pos = func() -> Vector2: return climber_screen_pos.call()
	decision.confirmed.connect(func(opt: Dictionary) -> void: option_confirmed.emit(opt))
	decision.dropped.connect(func(opt: Dictionary) -> void: option_dropped.emit(opt))
	decision.stakes_requested.connect(func() -> void: stakes_requested.emit())
	decision.preview_changed.connect(func(s: Dictionary) -> void: top.set_preview(s))
	decision.message.connect(func(t: String) -> void: toast(t, Color("ff9a7a")))
	root.add_child(decision)
	feedback = FeedbackLayer.new()
	root.add_child(feedback)

	_hint = UIStyle.label(root, "", UIStyle.hint_size(), UIStyle.CREAM_DIM, UIStyle.body_bold(), 4)
	_toast = UIStyle.label(root, "", 18, UIStyle.CREAM, UIStyle.body_heavy(), 6)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate.a = 0.0
	root.resized.connect(_layout)
	_layout()


func _layout() -> void:
	var w := root.size.x
	var h := root.size.y
	top.position = Vector2.ZERO
	top.size = Vector2(w, TopHud.BAND_H + 30)
	next_plate.position = Vector2(16, 104)
	rules_plate.position = Vector2(16, 104 + next_plate.size.y + 10)
	ticker.position = Vector2(w - 336, 104)
	ticker.size.x = 320
	row.place_at(Vector2(w * 0.5 - row.size.x * 0.5, h - row.size.y + 4))
	result_panel.position = Vector2(16, 104)
	if target_panel != null:
		target_panel.position = Vector2(w - InfoPanel.W - 16, TopHud.BAND_H + 46)
	_hint.position = Vector2(16, h - 24)
	_toast.size = Vector2(w, 30)
	_toast.position = Vector2(0, h * 0.5 + 30)


func setup(route: RouteDefinition, cards: Array[CardDefinition], state: Dictionary, max_grip: int, max_stamina: int, act_text: String, section_text: String) -> void:
	top.setup(route, act_text, section_text, max_grip, max_stamina)
	rules_plate.setup(route)
	top.show_state(state, false)
	top.set_preview({})
	row.setup(cards)
	ticker.clear()
	hide_result()
	_last_state = state
	set_progress(0)
	_layout()


func set_progress(done: int) -> void:
	top.header.set_progress(done)


func show_state(s: Dictionary, animate: bool = true) -> void:
	top.show_state(s, animate)
	_last_state = s
	# Once a section, when a missed target would end the run: say so before
	# the top, not after (polish item 6).
	if top.miss_would_fall() and not _miss_warned and int(s.get("grip", 0)) > 0:
		_miss_warned = true
		toast("Careful: missing the points target now costs %d Grip, and you have %d. That would be a fall." % [top.slip_grip, int(s.get("grip", 0))], Color("ff9a7a"), 3.2)
	elif not top.miss_would_fall():
		_miss_warned = false
	if target_panel != null and target_panel.visible:
		_fill_target_details()


## [param hazard_bonus]: extra Grip hazards cost now (a major challenge rule).
func show_upcoming(beat: BeatDefinition, hazard_bonus: int = 0) -> void:
	next_plate.show_beat(beat, hazard_bonus)
	rules_plate.set_hazard_bonus(hazard_bonus)
	rules_plate.visible = rules_plate.has_rules() and next_plate.visible
	_hazard_next = beat != null and beat.has_hazard()


func set_build_locked(locked: bool, text: String) -> void:
	row.set_locked(locked, text)


func set_selected_card(index: int) -> void:
	row.set_selected(index)


func set_hint(text: String) -> void:
	_hint.text = text


## A short message in the middle of the screen (e.g. why a card can't be played).
## A new toast restarts the hold: the last one's fade would otherwise cut
## it short (pressing Enter again on the same card seemed to do nothing).
func toast(text: String, color: Color = UIStyle.CREAM, hold: float = 1.6) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", color)
	_toast.modulate.a = 1.0
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = _toast.create_tween()
	_toast_tween.tween_interval(hold)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.4)


# ---- Decision windows -------------------------------------------------------------

func open_window(runner: EncounterRunner) -> void:
	next_plate.visible = false
	rules_plate.visible = false
	ticker.visible = false
	row.collapse(true)
	feedback.fade_popups()  # the last move's words never sit on the pause's banner
	decision.open(runner)


func refresh_window() -> void:
	decision.refresh()


func close_window() -> void:
	if decision.is_open():
		decision.close()
	top.set_preview({})
	ticker.visible = true
	row.collapse(false)


func window_open() -> bool:
	return decision.is_open()


## Card or signpost flies to the climber, then the effect lands.
func play_option(opt: Dictionary, on_land: Callable) -> void:
	decision.animate_play(opt, on_land)


## Feedback when an active card or the safer route takes effect.
func option_landed(opt: Dictionary, state_after: Dictionary) -> void:
	var p: Vector2 = climber_screen_pos.call()
	var color := UIStyle.card_accent((opt.card as CardDefinition).family_id()) if opt.card != null else UIStyle.card_accent(&"safer_route")
	feedback.ring(p, color.lightened(0.3), 90.0)
	feedback.burst(p, color.lightened(0.2), 24)
	var text := "SAFER ROUTE" if opt.card == null else (opt.card as CardDefinition).display_name.to_upper()
	feedback.popup(text, color.lightened(0.65), p + Vector2(0, -90), 26)
	var dm := int(state_after.momentum) - int(_last_state.get("momentum", 0))
	if dm > 0:
		feedback.orb(p, top.momentum.anchor(), UIStyle.MOMENTUM, 0.5)
		feedback.popup("+%d Momentum" % dm, UIStyle.MOMENTUM, p + Vector2(0, -50), 20, 40.0, 0.6, 0.15)
	show_state(state_after)


## Feedback when a hand card is dropped for Stamina.
func option_dropped_landed(gained: int, state_after: Dictionary) -> void:
	var p: Vector2 = climber_screen_pos.call()
	feedback.popup("+%d Stamina" % gained, UIStyle.STAMINA.lightened(0.3), p + Vector2(0, -70), 24)
	feedback.orb(p, top.stamina_bar.global_position + top.stamina_bar.size * 0.5, UIStyle.STAMINA, 0.5)
	show_state(state_after)


# ---- Beat feedback --------------------------------------------------------------------

## Movement feedback right next to the climber, then the card chain in order.
func show_beat(r: BeatResolution) -> void:
	var p: Vector2 = climber_screen_pos.call()
	var before := _last_state
	hide_goal()
	match r.outcome:
		BeatResolution.Outcome.PERFECT:
			feedback.popup("PERFECT", UIStyle.GOLD, p + Vector2(0, -100), 36, 46.0, 0.6, 0.0, ColourMarks.Mark.STAR)
			big_moment.emit(0.045)
			feedback.burst(p + Vector2(0, -30), UIStyle.GOLD, 22)
			feedback.popup("+%d" % r.points_awarded, UIStyle.CREAM, p + Vector2(0, -60), 26, 46.0, 0.6, 0.12)
			_show_breakdown(r, p + Vector2(0, -32), 0.2)
		BeatResolution.Outcome.SUCCESS:
			feedback.popup("+%d" % r.points_awarded, UIStyle.CREAM, p + Vector2(0, -70), 28)
			_show_breakdown(r, p + Vector2(0, -42), 0.1)
		BeatResolution.Outcome.SLIP:
			feedback.popup("SLIP!", UIStyle.BAD, p + Vector2(0, -100), 38, 46.0, 0.6, 0.0, ColourMarks.Mark.DOWN)
			feedback.popup("%d Grip" % r.grip_delta, Color("ff9a7a"), p + Vector2(0, -60), 22, 40.0, 0.7, 0.12)
			feedback.burst(p, Color("a07a5a"), 14, 160.0, 5.0)
		BeatResolution.Outcome.FALL:
			feedback.popup("FALL!", UIStyle.BAD, p + Vector2(0, -100), 44, 30.0, 1.2, 0.0, ColourMarks.Mark.CROSS)
		BeatResolution.Outcome.REST:
			feedback.popup("+%d Stamina" % r.stamina_delta, UIStyle.STAMINA.lightened(0.3), p + Vector2(0, -90), 24)
			if r.grip_delta > 0:
				feedback.popup("+%d Grip" % r.grip_delta, UIStyle.GRIP.lightened(0.3), p + Vector2(0, -60), 20, 40.0, 0.6, 0.15)
		BeatResolution.Outcome.SAFE:
			feedback.popup("SAFER ROUTE  +%d" % r.points_awarded, UIStyle.COOL, p + Vector2(0, -80), 24, 46.0, 0.6, 0.0, ColourMarks.Mark.DIAMOND)
	if r.hazard_avoided and r.outcome != BeatResolution.Outcome.SAFE:
		feedback.ring(p, UIStyle.card_accent(&"calculated_risk").lightened(0.3), 110.0, 0.7)
		feedback.popup("HAZARD BLOCKED", UIStyle.COOL, p + Vector2(0, -135), 24, 40.0, 0.7, 0.1, ColourMarks.Mark.TICK)
	var after := r.state_after
	if int(after.momentum) > int(before.get("momentum", 0)):
		feedback.orb(p, top.momentum.anchor(), UIStyle.MOMENTUM, 0.55, func() -> void: feedback.burst(top.momentum.anchor(), UIStyle.MOMENTUM, 10, 120.0, 3.0))
	if float(after.multiplier) > float(before.get("multiplier", 1.0)) + 0.001:
		_later(0.35, func() -> void: feedback.burst(top.combo.multiplier_anchor(), UIStyle.BURNT.lightened(0.3), 16, 150.0))
	show_state(after)
	set_progress(r.beat_index + 1)
	show_triggers(r.triggers)


## Under a move's points: what the cards built times the multiplier, so the
## player sees the multiplier doing the work (only when it does any).
func _show_breakdown(r: BeatResolution, at: Vector2, delay: float) -> void:
	if r.multiplier_used <= 1.001 or r.pending_points <= 0:
		return
	feedback.popup("%d  x%s" % [r.pending_points, UIStyle.mult_text(r.multiplier_used)], UIStyle.BURNT.lightened(0.35), at, 17, 30.0, 0.7, delay)


## The counted-up score crossed the target (1) or beat it by a quarter (2).
func _on_target_crossed(level: int) -> void:
	var bar := top.target_rect()
	var at := bar.get_center() + Vector2(0, 8)
	if level == 1:
		feedback.popup("TARGET MET", UIStyle.GOLD, at + Vector2(-60, 46), 26, 34.0, 0.9, 0.0, ColourMarks.Mark.TICK)
		feedback.burst(at, UIStyle.GOLD, 20, 200.0, 4.0)
		feedback.ring(at, UIStyle.GOLD, 60.0, 0.5)
	elif level == 3:
		_smashed(at)
	else:
		var c: Vector2 = climber_screen_pos.call()
		var screen := feedback.get_viewport_rect().size
		_fire_popup = feedback.popup("ON FIRE!", FIRE.lightened(0.25), banner_at(c + Vector2(0, -150), screen), 52, 50.0, 1.1, 0.0, ColourMarks.Mark.STAR)
		feedback.edge_flash(FIRE, 0.4, 0.9)
		feedback.burst(at, FIRE, 34, 280.0, 5.0)
		feedback.burst(at, UIStyle.GOLD, 20, 180.0, 3.0)
		feedback.ring(at, FIRE.lightened(0.2), 90.0, 0.6)
		big_moment.emit(0.09)


## Twice the target (Stage 6): SMASHED IT on a chalk plaque, a gold glow
## round the edges (softer with Reduce flashes), sparks off the tally bar, a
## short freeze and a small camera shake (each skipped where the settings
## or the speed say so). Once a climb (TopHud).
func _smashed(at: Vector2) -> void:
	var c: Vector2 = climber_screen_pos.call()
	var screen := feedback.get_viewport_rect().size
	# ON FIRE! may still be up when one count-up passes both: SMASHED takes its place.
	feedback.fade_out(_fire_popup)
	_smash_banner = feedback.smash_banner("SMASHED IT", "DOUBLE THE TARGET", banner_at(c + Vector2(0, -160), screen))
	feedback.edge_flash(UIStyle.GOLD, 0.4, 0.9)
	feedback.burst(at, UIStyle.GOLD, 40, 320.0, 5.0)
	feedback.burst(at, FIRE, 24, 220.0, 4.0)
	feedback.ring(at, UIStyle.GOLD.lightened(0.2), 110.0, 0.6)
	big_moment.emit(0.12)
	shake_requested.emit(0.22)


## Card triggers in resolution order: the card flashes, an orb carries
## its effect to the climber, and the ticker lists the chain. A card that
## changed the move's score also hops and lifts a chip ("+30", "x2 mult")
## off itself (Stage 6), in the same left-to-right order.
func show_triggers(records: Array[TriggerRecord]) -> void:
	if records.is_empty():
		return
	var gap := nudge_gap(playback_speed)
	var chips_on := playback_speed < NUDGE_SKIP_SPEED
	# A chain of four or more cards: a banner and a gold glow (polish item 8).
	var real := records.filter(func(r: TriggerRecord) -> bool: return not r.is_limit_note).size()
	if real >= 4:
		_later(gap * real, func() -> void:
			var c: Vector2 = climber_screen_pos.call()
			feedback.popup("%d-CARD COMBO!" % real, UIStyle.GOLD, c + Vector2(0, -170), 34, 50.0, 0.9)
			feedback.edge_flash(UIStyle.GOLD, 0.3, 0.7)
			feedback.burst(c + Vector2(0, -140), UIStyle.GOLD, 30, 260.0))
	ticker.clear()
	ticker.add_records(records)
	var p: Vector2 = climber_screen_pos.call()
	for step in nudge_plan(records, gap):
		var rec: TriggerRecord = step.record
		var n: int = step.order
		var chips: Array = step.chips if chips_on else []
		_later(float(step.delay), func() -> void:
			var from: Vector2
			if chips.is_empty():
				from = row.flash(rec.card_id)
			else:
				var top_at := row.nudge(rec.card_index, rec.card_id)
				for k in chips.size():
					var c: Dictionary = chips[k]
					feedback.chip(String(c.text), nudge_color(c), top_at + Vector2(0, -54 - 24 * k), 0.05 * k)
				from = top_at + Vector2(0, CardView.COMPACT_SIZE.y * 0.5) if top_at.x >= 0.0 else Vector2(-1, -1)
			var col := UIStyle.card_accent(rec.card_id)
			var text := _short_effect(rec.effect_text)
			if from.x >= 0.0:
				feedback.orb(from, p + Vector2(0, -20), col.lightened(0.2), 0.4, func() -> void:
					feedback.popup(text, col.lightened(0.45), p + Vector2(205, 18 + 28 * n), 17, 8.0, 1.0))
			else:
				feedback.popup(text, col.lightened(0.45), p + Vector2(205, 18 + 28 * n), 17, 8.0, 1.0)
			card_nudged.emit(rec.card_index, rec.card_id, chips))


## Seconds between one card's nudge and the next: 0.2 at x1, shorter at x2
## and x4 so the chain keeps up with the climb.
static func nudge_gap(speed: float) -> float:
	return 0.2 / clampf(speed, 1.0, 4.0)


## The chain as it will be shown: one step per card that fired (limit notes
## left out), in firing order (strict left to right, then follow-ups), each
## {record, order, delay, chips}, chips being that card's ScoreNudge
## dictionaries.
static func nudge_plan(records: Array[TriggerRecord], gap: float = 0.2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in records:
		if r.is_limit_note:
			continue
		var n := out.size()
		out.append({"record": r, "order": n, "delay": gap * n, "chips": r.nudges.duplicate()})
	return out


## Points chips in cream gold, multiplier chips in the flame plaque's orange.
static func nudge_color(n: Dictionary) -> Color:
	return UIStyle.BURNT.lightened(0.35) if StringName(n.get("kind", &"")) == &"mult" else UIStyle.GOLD.lightened(0.2)


static func _short_effect(effect_text: String) -> String:
	var re := RegEx.new()
	re.compile(" \\([^)]*\\)")
	return re.sub(effect_text, "", true)


## [param footer_text] replaces the default footer (the expedition flow
## uses it to say where Enter goes).
## Points target rule: the section's points target (0 = none) for the top HUD.
func set_target(points: int, start_score: int, slip_grip: int = 0) -> void:
	_miss_warned = false
	top.set_target(points, start_score, slip_grip)
	if target_panel != null:
		target_panel.visible = false


## The Supplies crate in the top band (-1 hides it).
func set_supplies(amount: int) -> void:
	top.set_supplies(amount)


## Opens or closes the points target's details (the TARGET chip, or P).
func toggle_target_details() -> void:
	if top.target <= 0:
		target_panel.visible = false
		return
	if _goal_auto and target_panel.visible:
		# The goal is already up: opening it keeps it, past the first move.
		_goal_auto = false
		_fill_target_details()
		return
	_goal_auto = false
	target_panel.modulate.a = 1.0
	target_panel.visible = not target_panel.visible
	if target_panel.visible:
		_fill_target_details()
		target_panel.move_to_front()


## The goal at the start of a climb: the target panel opens by itself and
## fades on the first move (playtest, 24 Dec 2026: the goal wasn't clear).
func show_goal() -> void:
	if top.target <= 0 or target_panel == null:
		return
	_goal_auto = true
	_fill_target_details()
	target_panel.visible = true
	target_panel.modulate.a = 1.0
	target_panel.move_to_front()


func hide_goal() -> void:
	if not _goal_auto:
		return
	_goal_auto = false
	if target_panel == null or not target_panel.visible:
		return
	var tw := target_panel.create_tween()
	tw.tween_property(target_panel, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func() -> void:
		if not _goal_auto:
			target_panel.visible = false
		target_panel.modulate.a = 1.0)


## The streak this climb starts on (shown beside the tally bar).
func set_streak(p_streak: int) -> void:
	top.set_streak(p_streak, ExpeditionState.streak_multiplier_for(p_streak))


## The goal shown by itself at the start doesn't count: Esc and the keys
## go on to the climb as usual.
func target_details_open() -> bool:
	return target_panel != null and target_panel.visible and not _goal_auto


## Points so far against the target, what meeting or beating it earns, and
## what a miss costs.
func _fill_target_details() -> void:
	var t := top.target
	var got := maxi(top.section_points, 0)
	var best := ceili(t * RewardGenerator.OUTSTANDING_TARGET_RATIO)
	target_panel.kicker = "YOUR GOAL" if got == 0 else "THIS CLIMB"
	target_panel.title = "REACH THE TOP" if got == 0 else "POINTS TARGET"
	target_panel.title_color = UIStyle.GOLD
	target_panel.accent = UIStyle.GOLD
	target_panel.art_id = &""
	if got == 0:
		target_panel.sentence = "Reach the top, and score %s points on the way to meet the target." % UIStyle.thousands(t)
	elif got >= best:
		target_panel.sentence = "You've beaten it by a quarter: the best rewards are yours if you reach the top."
	elif got >= t:
		target_panel.sentence = "Met. %s more points for the best rewards." % UIStyle.thousands(best - got)
	else:
		target_panel.sentence = "%s more points to meet it. Reaching the top passes the climb either way." % UIStyle.thousands(t - got)
	target_panel.section_title = "WHAT IT TAKES"
	var rows: Array = [
		[HudIcon.Kind.SCORE, "Points so far", UIStyle.thousands(got), UIStyle.CREAM],
		[HudIcon.Kind.FLAG, "Meet it: +%d Grip, Strong rewards" % EncounterRunner.TARGET_MET_GRIP, UIStyle.thousands(t), UIStyle.GOLD if got >= t else UIStyle.CREAM],
		[HudIcon.Kind.FLAG, "Beat it by a quarter: on fire, +%d Grip" % EncounterRunner.TARGET_BEATEN_GRIP, UIStyle.thousands(best), UIStyle.GOLD if got >= best else UIStyle.CREAM],
	]
	if top.slip_grip > 0:
		var near := EncounterRunner.slip_for(t, t - 1, top.slip_grip)
		var far := EncounterRunner.slip_for(t, 0, top.slip_grip)
		rows.append([HudIcon.Kind.GRIP, "Miss it: slip, more for a bigger miss", "-%d to -%d" % [near, far], Color("ff9a7a")])
	else:
		rows.append([HudIcon.Kind.GRIP, "Miss it: Steady rewards", "", UIStyle.CREAM_DIM])
	var next_mult := ExpeditionState.streak_multiplier_for(top.streak + 1)
	if top.streak > 0:
		rows.append([HudIcon.Kind.MULTIPLIER, "Streak %d: you start at x%s" % [top.streak, UIStyle.mult_text(top.streak_multiplier)], "next x%s" % UIStyle.mult_text(next_mult), UIStyle.BURNT.lightened(0.3)])
	else:
		rows.append([HudIcon.Kind.MULTIPLIER, "Meet it with no slip: the next climb starts at", "x%s" % UIStyle.mult_text(next_mult), UIStyle.BURNT.lightened(0.3)])
	target_panel.rows = rows
	if InputMode.using_pad():
		target_panel.footer = "Press %s or %s to close." % [InputMode.pad_name("rs"), InputMode.pad_name("back")]
	else:
		target_panel.footer = "Closes on your first move. P opens it again." if _goal_auto else "Click here or the tally bar to close (P or Esc on the keyboard)."
	target_panel.refresh()


## [param next_text] non-empty shows a plaque (and Enter) on the panel.
func show_result(result: EncounterResult, footer_text: String = "", next_text: String = "") -> void:
	next_plate.visible = false
	rules_plate.visible = false
	result_panel.kicker = "SECTION RESULT"
	result_panel.art_id = &""
	result_panel.sentence = ""
	if result.completed:
		result_panel.title = "SECTION COMPLETE"
		result_panel.title_color = UIStyle.GOLD
		result_panel.accent = UIStyle.GOLD
	else:
		result_panel.title = "YOU FELL"
		result_panel.title_color = UIStyle.BAD
		result_panel.accent = UIStyle.BAD
		result_panel.sentence = result.failure_reason
		if next_text == "HANG ON":
			# Fingertips (Stage 4): the first fall of a run is caught.
			result_panel.title = "FINGERTIPS!"
			result_panel.title_color = UIStyle.STAMINA.lightened(0.2)
			result_panel.accent = UIStyle.STAMINA
	result_panel.section_title = "THIS CLIMB"
	result_panel.rows = [
		[HudIcon.Kind.SCORE, "Score gained", "+%s" % UIStyle.thousands(result.score_gained), UIStyle.GOLD],
		[HudIcon.Kind.FLAG, "Completion bonus", "+%d" % result.completion_points_awarded, UIStyle.CREAM],
		[HudIcon.Kind.MULTIPLIER, "Peak combo", "x%.1f" % result.peak_multiplier, UIStyle.BURNT.lightened(0.3)],
		[HudIcon.Kind.MOVE, "Card triggers", str(result.trigger_count), UIStyle.CREAM],
	]
	if result.target_points > 0:
		var met := result.target_met
		result_panel.rows.insert(0, [HudIcon.Kind.FLAG, "Points target", "%s / %s" % [UIStyle.thousands(result.target_score), UIStyle.thousands(result.target_points)], UIStyle.GOLD if met else Color("ff9a7a")])
		if not met:
			result_panel.rows.insert(1, [HudIcon.Kind.GRIP, "Missed by %s: slipped near the top" % UIStyle.thousands(result.target_points - result.target_score), "-%d Grip" % result.slip_grip_lost, UIStyle.BAD.lightened(0.25)])
		elif result.smashed:
			result_panel.rows.insert(1, [HudIcon.Kind.SCORE, "Smashed it: double the target", "+%d Grip" % result.target_grip_back, UIStyle.GOLD])
		elif result.target_ratio() >= RewardGenerator.OUTSTANDING_TARGET_RATIO:
			result_panel.rows.insert(1, [HudIcon.Kind.SCORE, "On fire: beat it by a quarter", "+%d Grip" % result.target_grip_back, UIStyle.GOLD])
		else:
			result_panel.rows.insert(1, [HudIcon.Kind.GRIP, "Target met: Grip back", "+%d Grip" % result.target_grip_back, UIStyle.GRIP.lightened(0.3)])
		if result.completed:
			if result.is_clean():
				result_panel.rows.insert(2, [HudIcon.Kind.MULTIPLIER, "Clean climb: the next one starts at", "x%s" % UIStyle.mult_text(ExpeditionState.streak_multiplier_for(top.streak + 1)), UIStyle.BURNT.lightened(0.3)])
			elif top.streak > 0:
				result_panel.rows.insert(2, [HudIcon.Kind.MULTIPLIER, "Streak of %d lost: back to" % top.streak, "x1", UIStyle.BAD.lightened(0.25)])
	result_panel.footer = footer_text if footer_text != "" else "Your build is unlocked: drag cards (or press 1-4, then ← →) to try another order. Enter climbs again."
	result_panel.footer_color = UIStyle.CREAM_DIM
	next_button.visible = next_text != ""
	result_panel.bottom_space = 46.0 if next_button.visible else 0.0
	if next_button.visible:
		next_button.text = next_text
		next_button.color = UIStyle.BURNT if result.completed else UIStyle.EARTH
	result_panel.refresh()
	if next_button.visible:
		next_button.position = Vector2((InfoPanel.W - next_button.size.x) * 0.5, result_panel.size.y - 52)
	result_panel.visible = true
	result_panel.modulate.a = 0.0
	result_panel.create_tween().tween_property(result_panel, "modulate:a", 1.0, 0.3)
	var p: Vector2 = climber_screen_pos.call()
	if result.completed and not result.target_met:
		feedback.popup("MISSED BY %s  -%d GRIP" % [UIStyle.thousands(result.target_points - result.target_score), result.slip_grip_lost], Color("ff9a7a"), banner_at(p + Vector2(0, -110), feedback.get_viewport_rect().size), 34, 40.0, 1.6)
	elif result.completed:
		# SMASHED IT stands in for the word when it is up, or about to come
		# with the completion bonus's count-up (two banners in one place).
		var smash_up := _smash_banner != null and is_instance_valid(_smash_banner) and not _smash_banner.has_meta(&"fading")
		if not smash_up and not (result.smashed and not top.smashed_shown()):
			feedback.popup("TOPPED OUT!", UIStyle.GOLD, banner_at(p + Vector2(0, -110), feedback.get_viewport_rect().size), 44, 40.0, 1.4)
		feedback.burst(p + Vector2(0, -40), UIStyle.GOLD, 36, 280.0, 5.0)


## Where a big end-of-climb banner goes: above the climber, but kept below
## the top bar (it rises 40 px as it fades) and inside the screen, so it never
## covers Grip and Stamina at the moment they change (full playtest, 23 Dec
## 2026: the climber tops out near the top of the screen).
static func banner_at(want: Vector2, screen: Vector2) -> Vector2:
	return Vector2(clampf(want.x, 300.0, maxf(300.0, screen.x - 300.0)), clampf(want.y, BANNER_MIN_Y, maxf(BANNER_MIN_Y, screen.y - 220.0)))


## Lowest a banner's centre may start: the top bar, the route strip and
## the target chip end near 100 px, plus the banner's rise and half its height.
const BANNER_MIN_Y := 170.0


func hide_result() -> void:
	result_panel.visible = false
	next_button.visible = false


# ---- Per frame ---------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	# Subtle hazard cue: a pulsing marker over the hazard while climbing toward it.
	var show_marker := _hazard_next and not decision.is_open()
	var hp: Vector2 = hazard_screen_pos.call() if show_marker else Vector2(-1, -1)
	_hazard_marker.visible = show_marker and hp.x >= 0.0
	if _hazard_marker.visible:
		var pulse := 0.5 + 0.5 * sin(_time * 4.0)
		_hazard_marker.position = hp - _hazard_marker.size * 0.5 + Vector2(0, -6 * pulse)
		_hazard_marker.modulate = Color(1, 1, 1, 0.55 + 0.45 * pulse)


func _later(seconds: float, fn: Callable) -> void:
	if seconds <= 0.0:
		fn.call()
		return
	get_tree().create_timer(seconds, false).timeout.connect(fn)
