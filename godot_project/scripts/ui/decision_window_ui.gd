class_name DecisionWindowUI
extends Control
## The decision window UI (the simulation's window is the DecisionWindow
## class): the climb pauses and the player picks one action.
##
## Layout keeps the climber in the clear centre:
## - header ribbon under the top HUD ("Hazard ahead: Loose Rock")
## - left: what's ahead and what happens if you do nothing
## - right: outcome preview for the hovered or selected option, with the
##   cost and a Confirm plaque
## - bottom: the hand of active cards, the safer-route signpost (hazards
##   only) and the Continue seal
##
## Interaction: hover lifts a card and previews it; click or its key
## (Q W E R T Y) selects it; clicking it again, its key again, Enter, or the
## Confirm plaque plays it. Or drag a card out of the hand and drop it on
## the climb to play it at once. Esc clears the selection. Enter with
## nothing selected continues. Up to DecisionWindow.MAX_PLAYS cards per
## window. Every preview comes from EncounterForecast, so it is exact.
##
## Stage 4: once per pause, the selected card can be dropped for Stamina
## (EncounterRunner.drop_card): the Drop plaque under the preview, its key
## (C) or the controller's X. It works on cards that can't be played here,
## which is the point: a dead card still buys Stamina for the next one.

signal confirmed(option: Dictionary)
signal preview_changed(state: Dictionary)
signal message(text: String)
## The selected hand card is to be dropped for Stamina.
signal dropped(option: Dictionary)
## The player raised the stakes before the climb (Stage 5).
signal stakes_requested

const KEYS := ["Q", "W", "E", "R", "T", "Y"]
const IDS := ["q", "w", "e", "r", "t", "y"]
## Gap between hand cards; it shrinks (cards overlap) when the hand is wide.
const HAND_GAP := 16.0
const C := EncounterForecast.Choice

var runner: EncounterRunner
## 0 to 2: the act of the climb (set by the climbing scene), for the pictures.
var act_index: int = 0
## Returns the climber's screen position (for the card-play animation).
var climber_screen_pos: Callable = func() -> Vector2: return size * 0.5

var _options: Array = []        # Dictionaries: id, choice, card, index, key, view
var _forecasts: Dictionary = {} # id -> EncounterForecast
var _hovered: String = ""
var _selected: String = ""
## Continue was pressed once while it leads straight into a fall: the next
## press goes through (quality of life: a confirm on a risky choice).
var _continue_armed: bool = false
## The keyboard or controller is on Continue (highlighted, nothing selected).
var _continue_focused: bool = false
var _header: String = ""
var _header_sub: String = ""
var _header_color: Color = UIStyle.BURNT
var _ahead: HazardPanel
var _preview: OutcomePreview
var _confirm: PlaqueButton
var _drop: PlaqueButton
var _stakes: PlaqueButton
var _hand: Control
var _is_open: bool = false
var _busy: bool = false
## The card Enter was pressed on while a played or dropped card was still
## flying: once it lands, that card says why it can't be played now, so
## the key is never lost without a word (and never climbs on by itself).
var _enter_pending: String = ""
var _drop_zone: DropZone
## The option being dragged ("" when none), and where it was dropped.
var _dragging: String = ""
var _drop_at: Vector2 = Vector2(-1, -1)
var _hand_top: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drop_zone = DropZone.new()
	_drop_zone.ui = self
	add_child(_drop_zone)
	_ahead = HazardPanel.new()
	add_child(_ahead)
	_ahead.collapse_key = "ahead"
	_ahead.collapse_toggled.connect(func(_c: bool) -> void: _layout())
	_preview = OutcomePreview.new()
	add_child(_preview)
	_preview.collapse_key = "preview"
	_preview.collapse_toggled.connect(func(_c: bool) -> void: _update_preview())
	# A card's keyword tooltip never covers the two panels (CardTips).
	_ahead.add_to_group(&"card_tip_avoid")
	_preview.add_to_group(&"card_tip_avoid")
	_confirm = PlaqueButton.new()
	_confirm.pressed.connect(func() -> void: _confirm_option(_selected))
	add_child(_confirm)
	_confirm.visible = false
	_drop = PlaqueButton.new()
	_drop.pressed.connect(func() -> void: key_drop())
	add_child(_drop)
	_drop.visible = false
	_stakes = PlaqueButton.new()
	_stakes.pressed.connect(func() -> void: key_stakes())
	add_child(_stakes)
	_stakes.visible = false
	_hand = Control.new()
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hand)
	visible = false
	resized.connect(_layout)


func is_open() -> bool:
	return _is_open


func open(p_runner: EncounterRunner) -> void:
	runner = p_runner
	_is_open = true
	_busy = false
	_enter_pending = ""
	_hovered = ""
	_selected = ""
	_continue_armed = false
	_continue_focused = false
	_build_options()
	_refresh_all()
	# On a controller something always shows focus: start on Continue, which
	# is what A did anyway.
	if InputMode.using_pad() and not _options.is_empty():
		_continue_focused = true
		_options[_options.size() - 1].view.set("selected", true)
	_layout()
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	# Deal the hand up from below the screen.
	for i in _options.size():
		var view: Control = _options[i].view
		var final: Vector2 = view.get("home")
		view.set("home", final + Vector2(0, 320))
		var t := create_tween()
		t.tween_interval(0.04 * i)
		t.tween_property(view, "home", final, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Call after the window's state changed (a card was played).
func refresh() -> void:
	if not _is_open:
		return
	_selected = ""
	_continue_armed = false
	_continue_focused = false
	_refresh_all()
	if InputMode.using_pad() and not _options.is_empty():
		_continue_focused = true
		_options[_options.size() - 1].view.set("selected", true)


func close() -> void:
	_is_open = false
	preview_changed.emit({})
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.15)
	t.tween_callback(func() -> void:
		if not _is_open:
			visible = false)


# ---- Keyboard ---------------------------------------------------------------

## Q/W/E/S: select that option, or confirm it if it is already selected.
func key_option(id: String) -> void:
	if not _is_open or _busy or _option(id).is_empty():
		return
	if _selected == id:
		_confirm_option(id)
	else:
		_select(id)


## Enter: confirm the selection, or continue when nothing is selected.
## A card that can't be played says why and shakes (as a second click
## does). While a card is still flying, Enter waits for it to land.
func key_enter() -> void:
	if not _is_open:
		return
	if _busy:
		_enter_pending = _selected
		return
	_confirm_option(_selected if _selected != "" else "continue")


## C (the controller's X in a pause): drop the selected card for Stamina.
func key_drop() -> void:
	if not _is_open or _busy:
		return
	var opt := _option(_selected)
	if opt.is_empty() or int(opt.choice) != C.ACTIVE_CARD:
		message.emit("Pick a card first, then drop it for %d Stamina." % EncounterRunner.DROP_STAMINA)
		return
	var why := runner.why_not_drop(opt.card)
	if why != "":
		message.emit(why)
		_shake(opt.view)
		return
	dropped.emit(opt)


## B (the controller's RB before a climb): raise the stakes.
func key_stakes() -> void:
	if not _is_open or _busy:
		return
	var why := runner.why_not_raise_stakes()
	if why != "":
		message.emit(why)
		return
	stakes_requested.emit()


## True when the stakes plaque is showing (tests).
func stakes_offered() -> bool:
	return _stakes.visible


## True when the selected card can be dropped now (for tests and hints).
func can_drop_selected() -> bool:
	var opt := _option(_selected)
	return not opt.is_empty() and int(opt.choice) == C.ACTIVE_CARD and runner.why_not_drop(opt.card) == ""


## The dropped card falls out of the hand; [param on_land] runs after.
func animate_drop(opt: Dictionary, on_land: Callable) -> void:
	_busy = true
	var view: Control = opt.view
	var ghost := CardView.new()
	ghost.setup(opt.card, CardView.Layout.FULL, opt.index, opt.key)
	add_child(ghost)
	ghost.global_position = view.global_position
	ghost.pivot_offset = ghost.size * 0.5
	ghost.z_index = 60
	var t := create_tween()
	t.tween_property(ghost, "position:y", ghost.position.y + 220, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(ghost, "rotation", 0.5, 0.36)
	t.parallel().tween_property(ghost, "modulate:a", 0.0, 0.36)
	t.tween_callback(func() -> void:
		ghost.queue_free()
		_busy = false
		on_land.call()
		_run_pending_enter())


## The Enter that waited for a flying card (see [member _enter_pending]).
func _run_pending_enter() -> void:
	var id := _enter_pending
	_enter_pending = ""
	var opt := _option(id)
	if id == "continue" or opt.is_empty() or not _is_open or _busy:
		return
	# Only ever an answer: a card that could be played now waits for a fresh press.
	if not opt.view.get("playable"):
		_confirm_option(id)


func key_cancel() -> void:
	if _is_open:
		_continue_focused = false
		_select("")


## ← → (or the controller's D-pad / stick): move along the hand, the safer
## route and Continue, selecting each in turn; Enter then plays it.
## Continue gets the highlight but leaves nothing selected, as before.
func key_cycle(dir: int) -> void:
	if not _is_open or _busy or _options.is_empty():
		return
	var i := -1
	if _selected != "":
		for k in _options.size():
			if _options[k].id == _selected:
				i = k
	elif _continue_focused:
		i = _options.size() - 1
	if i < 0:
		i = 0 if dir > 0 else _options.size() - 1
	else:
		i = posmod(i + dir, _options.size())
	var id: String = _options[i].id
	if id == "continue":
		_select("")
		_continue_focused = true
		_options[i].view.set("selected", true)
	else:
		_continue_focused = false
		_select(id)


## H (the controller's left stick click): minimise both side panels, or
## open them again if both are already minimised.
func toggle_panels() -> void:
	if not _is_open:
		return
	var fold := not (_ahead.collapsed and _preview.collapsed)
	_ahead.set_collapsed(fold)
	_preview.set_collapsed(fold)


## The side panels, for tests: [what's ahead, outcome preview].
func side_panels() -> Array:
	return [_ahead, _preview]


## The option the keyboard or controller is on ("continue" for the seal).
func focused_id() -> String:
	if _selected != "":
		return _selected
	return "continue" if _continue_focused else ""


func selected_id() -> String:
	return _selected


## For preview captures: hover an option as if the mouse were over it.
func debug_hover(id: String) -> void:
	var opt := _option(id)
	if not opt.is_empty():
		opt.view.force_hover(true)


# ---- Options ------------------------------------------------------------------

func _build_options() -> void:
	for child in _hand.get_children():
		child.queue_free()
	_options.clear()
	for i in runner.active_cards.size():
		var card := runner.active_cards[i]
		var view := ActiveCard.new()
		view.setup_active(card, i, KeyBindings.label(KeyBindings.CARD_KEYS[i]))
		view.option_id = IDS[i]
		view.play_drag_enabled = true
		view.play_drag_started.connect(_on_drag_started)
		view.play_drag_ended.connect(_on_drag_ended)
		_hand.add_child(view)
		_options.append({"id": IDS[i], "choice": C.ACTIVE_CARD, "card": card, "index": i, "key": KeyBindings.label(KeyBindings.CARD_KEYS[i]), "view": view})
	if runner.window.kind == DecisionWindow.Kind.HAZARD:
		var post := SignpostView.new()
		post.key_text = KeyBindings.label(KEY_S)
		_hand.add_child(post)
		_options.append({"id": "s", "choice": C.SAFER_ROUTE, "card": null, "index": -1, "key": KeyBindings.label(KEY_S), "view": post})
	var seal := ContinueSeal.new()
	seal.key_text = "Enter"
	_hand.add_child(seal)
	_options.append({"id": "continue", "choice": C.CONTINUE, "card": null, "index": -1, "key": "Enter", "view": seal})
	for opt in _options:
		var view: Control = opt.view
		var id: String = opt.id
		view.connect("hover_changed", func(_v: Variant, on: bool) -> void: _on_hover(id, on))
		view.connect("pressed", func(_v: Variant) -> void: _on_click(id))


func _option(id: String) -> Dictionary:
	for opt in _options:
		if opt.id == id:
			return opt
	return {}


func _refresh_all() -> void:
	_forecasts.clear()
	for opt in _options:
		_forecasts[opt.id] = EncounterForecast.make(runner, opt.choice, opt.card)
	var w := runner.window
	for opt in _options:
		var view: Control = opt.view
		match int(opt.choice):
			C.ACTIVE_CARD:
				var card: CardDefinition = opt.card
				var why := _short_reason(card)
				(view as CardView).set_state(why == "", why, runner.is_active_used(card))
			C.SAFER_ROUTE:
				var why := ""
				if runner.safer_route_blocked():
					why = "No way round"
				elif w.acted:
					why = "Window used"
				(view as ChoiceTile).set_state(why == "", why)
			C.CONTINUE:
				var seal := view as ContinueSeal
				seal.label_text = "CLIMB ON" if w.acted else "CONTINUE"
				seal.sub_text = "to the next move" if w.plays > 0 or w.acted else "without a card"
		view.set("selected", opt.id == _selected)
	_set_header()
	_update_ahead()
	_update_preview()
	queue_redraw()


func _short_reason(card: CardDefinition) -> String:
	var w := runner.window
	if runner.is_active_used(card):
		return _used_reason(card)
	if w.acted:
		return "Window used" if w.safer_route_chosen else "%d cards per window" % DecisionWindow.MAX_PLAYS
	if (card.play_windows & w.kind) == 0:
		match w.kind:
			DecisionWindow.Kind.BEFORE_CLIMB:
				return "Not before the climb"
			DecisionWindow.Kind.HAZARD:
				return "Not at a hazard"
		return "Not on a ledge"
	var why := runner.why_not_playable(card)
	return why.trim_suffix(".").replace("(you have", "(have")


## The reason shown on a used card: dropped ones say so.
func _used_reason(card: CardDefinition) -> String:
	return "Dropped for Stamina" if runner.was_dropped(card) else "Used this section"


func _set_header() -> void:
	var w := runner.window
	var next: BeatDefinition = runner.route.beats[w.next_beat_index] if w.next_beat_index < runner.route.beats.size() else null
	match w.kind:
		DecisionWindow.Kind.HAZARD:
			_header = "HAZARD AHEAD"
			_header_sub = next.hazard_name if next else ""
			_header_color = UIStyle.BAD.darkened(0.25)
		DecisionWindow.Kind.REST:
			_header = "RESTING LEDGE"
			_header_sub = "Prepare for %s" % next.display_name if next else ""
			_header_color = UIStyle.STAMINA_DEEP
		_:
			_header = "BEFORE THE CLIMB"
			_header_sub = runner.route.display_name
			_header_color = UIStyle.EARTH
			if runner.route.is_major_challenge():
				_header = "MAJOR CHALLENGE"
				_header_sub = "%s  ·  %s" % [runner.route.display_name, CruxRule.names(runner.route.rules)]
				_header_color = UIStyle.BURNT_DEEP
	if w.acted:
		_header_sub = "Choice made. Continue when ready."
	elif w.plays > 0:
		_header_sub = "You can play %d more card here, or continue." % w.plays_left()


# ---- Hover / select / confirm -------------------------------------------------------

func _on_hover(id: String, on: bool) -> void:
	if on:
		_hovered = id
	elif _hovered == id:
		_hovered = ""
	_update_preview()


func _on_click(id: String) -> void:
	if _busy:
		return
	if id == "continue":
		_confirm_option(_selected if _selected != "" else "continue")
		return
	if _selected == id:
		_confirm_option(id)
	else:
		_select(id)


func _select(id: String) -> void:
	_selected = id
	for opt in _options:
		opt.view.set("selected", opt.id == id and id != "continue")
	_update_preview()


func _confirm_option(id: String) -> void:
	if id == "":
		id = "continue"
	var opt := _option(id)
	if opt.is_empty():
		return
	var f: EncounterForecast = _forecasts.get(id)
	if int(opt.choice) != C.CONTINUE and f != null and not f.is_possible():
		message.emit(f.why_not)
		_shake(opt.view)
		return
	if int(opt.choice) != C.CONTINUE and not opt.view.get("playable"):
		message.emit(opt.view.get("reason"))
		_shake(opt.view)
		return
	if int(opt.choice) == C.CONTINUE and not _continue_armed and continue_falls():
		_continue_armed = true
		message.emit("Continuing now falls on %s. A card or the safer route can stop it. Press again to continue anyway." % f.next_move.beat.display_name)
		_shake(opt.view)
		return
	confirmed.emit(opt)


## True when continuing falls on the very next move and some other choice
## in this window doesn't.
func continue_falls() -> bool:
	var base: EncounterForecast = _forecasts.get("continue")
	if base == null or base.next_move == null or base.next_move.outcome != BeatResolution.Outcome.FALL:
		return false
	for opt in _options:
		if int(opt.choice) == C.CONTINUE:
			continue
		var f: EncounterForecast = _forecasts.get(opt.id)
		if f != null and f.is_possible() and bool(opt.view.get("playable")) and f.next_move != null and f.next_move.outcome != BeatResolution.Outcome.FALL:
			return true
	return false


## The played card flies to the climber; [param on_land] runs when it hits.
func animate_play(opt: Dictionary, on_land: Callable) -> void:
	_busy = true
	var view: Control = opt.view
	var target: Vector2 = climber_screen_pos.call()
	var ghost: Control
	if opt.card != null:
		var cv := CardView.new()
		cv.setup(opt.card, CardView.Layout.FULL, opt.index, opt.key)
		ghost = cv
	else:
		ghost = SignpostView.new()
	add_child(ghost)
	ghost.global_position = view.global_position
	if _drop_at.x >= 0.0:
		# Dropped on the climb: fly on from where the card was let go.
		ghost.global_position = _drop_at - ghost.size * 0.5
		_drop_at = Vector2(-1, -1)
	ghost.pivot_offset = ghost.size * 0.5
	ghost.z_index = 60
	var t := create_tween()
	t.tween_property(ghost, "position:y", ghost.position.y - 50, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(ghost, "scale", Vector2(1.12, 1.12), 0.16)
	t.tween_property(ghost, "position", target - ghost.size * 0.5, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(ghost, "scale", Vector2(0.25, 0.25), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(ghost, "modulate:a", 0.15, 0.32).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		ghost.queue_free()
		_busy = false
		on_land.call()
		_run_pending_enter())


func _shake(view: Control) -> void:
	var home: Vector2 = view.get("home")
	var t := create_tween()
	for i in 4:
		t.tween_property(view, "home", home + Vector2(7 if i % 2 == 0 else -7, 0), 0.04)
	t.tween_property(view, "home", home, 0.04)


# ---- Panels ---------------------------------------------------------------------

func _focus() -> String:
	if _hovered != "":
		return _hovered
	return _selected


func _update_ahead() -> void:
	_ahead.act_index = act_index
	_ahead.show_window(runner, _options, _forecasts)


func _update_preview() -> void:
	if runner == null or not _is_open:
		return
	var id := _focus()
	var base: EncounterForecast = _forecasts.get("continue")
	_confirm.visible = false
	_update_drop()
	if id == "" or (id == "continue" and _selected == ""):
		_preview.show_summary(_options, _forecasts, runner.window.acted)
		preview_changed.emit({})
		_layout()
		return
	var opt := _option(id)
	var f: EncounterForecast = _forecasts.get(id)
	_preview.show_option(opt, f, base, _selected == id, runner.window.acted)
	if _preview.bottom_space > 0.0:
		_confirm.text = "CONFIRM"
		_confirm.key_text = "%s or Enter" % opt.key
		_confirm.color = _preview.accent.darkened(0.25)
		_confirm.visible = not _preview.collapsed
	if f != null and f.is_possible():
		preview_changed.emit(f.after_next().duplicate())
	else:
		preview_changed.emit({})
	_layout()


## The Drop plaque shows under the preview while a droppable card is selected.
func _update_drop() -> void:
	_stakes.visible = false
	if runner != null and _is_open and runner.why_not_raise_stakes() == "":
		_stakes.text = "RAISE THE STAKES: TARGET %s, +1 PICK" % UIStyle.thousands(runner.raised_target())
		_stakes.key_text = "RB" if InputMode.using_pad() else KeyBindings.label(KEY_B)
		_stakes.color = UIStyle.BURNT_DEEP
		_stakes.visible = true
	_drop.visible = false
	if runner == null or not _is_open:
		return
	var opt := _option(_selected)
	if opt.is_empty() or int(opt.choice) != C.ACTIVE_CARD or runner.why_not_drop(opt.card) != "":
		return
	_drop.text = "DROP IT  +%d STAMINA" % runner.drop_gain()
	_drop.key_text = "X" if InputMode.using_pad() else KeyBindings.label(KEY_C)
	_drop.color = UIStyle.STAMINA_DEEP
	_drop.visible = true


# ---- Layout and drawing --------------------------------------------------------------

func _layout() -> void:
	if _ahead == null:
		return
	var w := size.x
	var h := size.y
	_ahead.position = Vector2(16, 104)
	_preview.position = Vector2(w - InfoPanel.W - 16, 104)
	if _confirm.visible:
		_confirm.position = _preview.position + Vector2(InfoPanel.W * 0.5 - _confirm.size.x * 0.5, _preview.size.y - 52)
	# Hand: cards, then the signpost and the seal, bottom-aligned. A wide
	# hand overlaps its cards a little rather than leave the screen.
	var widths := 0.0
	for opt in _options:
		widths += (opt.view as Control).size.x
	var n := maxf(_options.size() - 1, 0)
	var gap := HAND_GAP
	if n > 0 and widths + gap * n > w - 24:
		gap = (w - 24 - widths) / n
	var total := widths + gap * n
	var x := w * 0.5 - total * 0.5
	_hand_top = h
	for opt in _options:
		var v: Control = opt.view
		v.set("home", Vector2(x, h - v.size.y - 14))
		_hand_top = minf(_hand_top, h - v.size.y - 14)
		x += v.size.x + gap
	# The stakes plaque sits under the pause's header ribbon.
	if _stakes.visible:
		_stakes.position = Vector2(w * 0.5 - _stakes.size.x * 0.5, 166)
	# The Drop plaque floats over the middle of the hand, above the cards.
	if _drop.visible:
		_drop.position = Vector2(w * 0.5 - _drop.size.x * 0.5, _hand_top - _drop.size.y - 40)
	_drop_zone.position = Vector2.ZERO
	_drop_zone.size = Vector2(w, maxf(_hand_top - 8, 0))
	queue_redraw()


func _draw() -> void:
	if not _is_open and modulate.a <= 0.0:
		return
	var w := size.x
	var h := size.y
	# Backdrop: darker at the bottom behind the hand, clear around the climber.
	UIStyle.draw_vgradient(self, Rect2(0, h * 0.55, w, h * 0.45), Color(0.05, 0.03, 0.02, 0.0), Color(0.05, 0.03, 0.02, 0.72))
	UIStyle.draw_vgradient(self, Rect2(0, 66, w, 120), Color(0.05, 0.03, 0.02, 0.35), Color(0.05, 0.03, 0.02, 0.0))
	# Header ribbon.
	var f := UIStyle.display_font(900)
	var hw := f.get_string_size(_header, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var sw := UIStyle.body_heavy().get_string_size(_header_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var rw := maxf(hw, sw) + 120
	var r := Rect2(w * 0.5 - rw * 0.5, 96, rw, 56)
	UIStyle.draw_ribbon(self, r.grow(2), UIStyle.INK, 18)
	UIStyle.draw_ribbon(self, r, _header_color, 16)
	UIStyle.draw_vgradient(self, Rect2(r.position + Vector2(20, 3), Vector2(r.size.x - 40, 18)), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0))
	var icon := HudIcon.Kind.HAZARD
	if runner and runner.window and runner.window.kind == DecisionWindow.Kind.REST:
		icon = HudIcon.Kind.REST
	elif runner and runner.window and runner.window.kind == DecisionWindow.Kind.BEFORE_CLIMB:
		icon = HudIcon.Kind.FLAG
	HudIcon.paint(self, icon, Vector2(r.position.x + 40, r.position.y + 28), 26, UIStyle.GOLD)
	UIStyle.draw_text_centered(self, f, Vector2(w * 0.5 + 8, r.position.y + 20), _header, 22, UIStyle.CREAM, 5)
	UIStyle.draw_text_centered(self, UIStyle.body_heavy(), Vector2(w * 0.5 + 8, r.position.y + 42), _header_sub, 15, Color(1, 0.93, 0.82), 4)
	if _dragging != "":
		_draw_drop_target()
	# Hint under the hand.
	var hint := "Drag a card onto the climb, or click it or press its key, then Enter  ·  Esc cancels"
	var hf := UIStyle.body_bold()
	var hs := UIStyle.hint_size()
	var hwid := hf.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x
	draw_string_outline(hf, Vector2(w * 0.5 - hwid * 0.5, h - 2), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hs, 4, Color(0, 0, 0, 0.8))
	draw_string(hf, Vector2(w * 0.5 - hwid * 0.5, h - 2), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hs, UIStyle.CREAM_DIM)


# ---- Drag to play -------------------------------------------------------------------

func _on_drag_started(view: ActiveCard) -> void:
	if not _is_open or _busy:
		return
	_dragging = view.option_id
	_select(view.option_id)  # the outcome preview follows the dragged card
	_drop_zone.mouse_filter = Control.MOUSE_FILTER_PASS
	queue_redraw()


func _on_drag_ended(_view: ActiveCard, _dropped: bool) -> void:
	_dragging = ""
	_drop_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


## A card was dropped on the climb at [param at] (global): play it.
func drop_play(id: String, at: Vector2) -> void:
	if not _is_open or _busy:
		return
	var opt := _option(id)
	if opt.is_empty():
		return
	_drop_at = at
	_selected = id
	_confirm_option(id)
	if _busy == false and _drop_at.x >= 0.0:
		_drop_at = Vector2(-1, -1)  # refused: nothing flew


## A ring around the climber and a line saying what letting go does.
func _draw_drop_target() -> void:
	var opt := _option(_dragging)
	if opt.is_empty():
		return
	var view: Control = opt.view
	var ok: bool = view.get("playable")
	var col := UIStyle.GOLD if ok else UIStyle.BAD
	var c: Vector2 = climber_screen_pos.call() - global_position
	var t := Time.get_ticks_msec() / 1000.0
	var r := 64.0 + 4.0 * sin(t * 6.0)
	draw_circle(c, r, Color(col, 0.10))
	var dashes := 28
	for i in dashes:
		if i % 2 == 0:
			var a0 := TAU * i / dashes + t * 0.8
			draw_arc(c, r, a0, a0 + TAU / dashes, 6, Color(col, 0.85), 3.0, true)
	var text := ("Release to play %s" % opt.card.display_name) if ok else String(view.get("reason"))
	UIStyle.draw_text_centered(self, UIStyle.display_font(800), c - Vector2(0, r + 22), text.to_upper() if ok else text, 16, UIStyle.CREAM if ok else Color("ffb4a0"), 5)
	# The line above which a drop plays the card.
	var y := _hand_top - 8
	draw_line(Vector2(40, y), Vector2(size.x - 40, y), Color(col, 0.35), 2.0)


func _process(_delta: float) -> void:
	if _dragging != "":
		queue_redraw()


## Full-width area above the hand that accepts a dragged hand card.
## It only catches the mouse while a card is being dragged.
class DropZone:
	extends Control
	var ui: DecisionWindowUI

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("play_option")

	func _drop_data(at: Vector2, data: Variant) -> void:
		ui.drop_play(String(data.play_option), get_global_transform() * at)
