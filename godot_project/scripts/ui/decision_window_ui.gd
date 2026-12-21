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
## selects it; clicking it again, its key again, Enter, or the Confirm
## plaque plays it. Esc clears the selection. Enter with nothing selected
## continues. Every preview comes from EncounterForecast, so it is exact.

signal confirmed(option: Dictionary)
signal preview_changed(state: Dictionary)
signal message(text: String)

const KEYS := ["Q", "W", "E"]
const IDS := ["q", "w", "e"]
const C := EncounterForecast.Choice

var runner: EncounterRunner
## Returns the climber's screen position (for the card-play animation).
var climber_screen_pos: Callable = func() -> Vector2: return size * 0.5

var _options: Array = []        # Dictionaries: id, choice, card, index, key, view
var _forecasts: Dictionary = {} # id -> EncounterForecast
var _hovered: String = ""
var _selected: String = ""
var _header: String = ""
var _header_sub: String = ""
var _header_color: Color = UIStyle.BURNT
var _ahead: HazardPanel
var _preview: OutcomePreview
var _confirm: PlaqueButton
var _hand: Control
var _is_open: bool = false
var _busy: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ahead = HazardPanel.new()
	add_child(_ahead)
	_preview = OutcomePreview.new()
	add_child(_preview)
	_confirm = PlaqueButton.new()
	_confirm.pressed.connect(func() -> void: _confirm_option(_selected))
	add_child(_confirm)
	_confirm.visible = false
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
	_hovered = ""
	_selected = ""
	_build_options()
	_refresh_all()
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
	_refresh_all()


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
func key_enter() -> void:
	if not _is_open or _busy:
		return
	_confirm_option(_selected if _selected != "" else "continue")


func key_cancel() -> void:
	if _is_open:
		_select("")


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
		view.setup_active(card, i, KEYS[i])
		_hand.add_child(view)
		_options.append({"id": IDS[i], "choice": C.ACTIVE_CARD, "card": card, "index": i, "key": KEYS[i], "view": view})
	if runner.window.kind == DecisionWindow.Kind.HAZARD:
		var post := SignpostView.new()
		post.key_text = "S"
		_hand.add_child(post)
		_options.append({"id": "s", "choice": C.SAFER_ROUTE, "card": null, "index": -1, "key": "S", "view": post})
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
				if w.acted:
					why = "One choice per window"
				(view as ChoiceTile).set_state(why == "", why)
			C.CONTINUE:
				var seal := view as ContinueSeal
				seal.label_text = "CLIMB ON" if w.acted else "CONTINUE"
				seal.sub_text = "to the next move" if w.acted else "without a card"
		view.set("selected", opt.id == _selected)
	_set_header()
	_update_ahead()
	_update_preview()
	queue_redraw()


func _short_reason(card: CardDefinition) -> String:
	var w := runner.window
	if runner.is_active_used(card):
		return "Used this section"
	if w.acted:
		return "One card per window"
	if (card.play_windows & w.kind) == 0:
		match w.kind:
			DecisionWindow.Kind.BEFORE_CLIMB:
				return "Not before the climb"
			DecisionWindow.Kind.HAZARD:
				return "Not at a hazard"
		return "Not on a ledge"
	var why := runner.why_not_playable(card)
	return why.trim_suffix(".").replace("(you have", "(have")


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
	if w.acted:
		_header_sub = "Choice made. Continue when ready."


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
	confirmed.emit(opt)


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
		on_land.call())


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
	_ahead.show_window(runner, _options, _forecasts)


func _update_preview() -> void:
	if runner == null or not _is_open:
		return
	var id := _focus()
	var base: EncounterForecast = _forecasts.get("continue")
	_confirm.visible = false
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
		_confirm.visible = true
	if f != null and f.is_possible():
		preview_changed.emit(f.after_next().duplicate())
	else:
		preview_changed.emit({})
	_layout()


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
	# Hand: cards, then the signpost and the seal, bottom-aligned.
	var total := 0.0
	var gap := 16.0
	for opt in _options:
		total += (opt.view as Control).size.x
	total += gap * maxf(_options.size() - 1, 0)
	var x := w * 0.5 - total * 0.5
	for opt in _options:
		var v: Control = opt.view
		v.set("home", Vector2(x, h - v.size.y - 14))
		x += v.size.x + gap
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
	# Hint under the hand.
	var hint := "Hover to preview  ·  click or key to select  ·  again or Enter to confirm  ·  Esc to cancel"
	var hf := UIStyle.body_bold()
	var hwid := hf.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string_outline(hf, Vector2(w * 0.5 - hwid * 0.5, h - 2), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.8))
	draw_string(hf, Vector2(w * 0.5 - hwid * 0.5, h - 2), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.CREAM_DIM)
