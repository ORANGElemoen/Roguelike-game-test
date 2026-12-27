class_name PitchPileView
extends Control
## The cards in the draw pile and the discard, opened during a pitch by
## clicking either pile or with D (Orange's playtest, 27 Dec 2026: the piles
## only listed names). Every card is shown as itself, picture and text;
## hover one to bring it forward, click or right-click it to read what
## every word on it means. The draw pile is sorted by kind and name, never
## in draw order, so looking doesn't give away the next hand, and the
## screen says so.
##
## Tab (or the two plaques) swaps piles, ← → steps through the cards, Enter
## reads one, D or Esc or a click beside the cards closes it.

signal closed

const GAP := 14.0
const TOP := 132.0
const BOTTOM := 84.0
const SIDE := 56.0

var runner: PitchRunner
## The pile on show: the draw pile, or the discard.
var showing_draw: bool = true
var views: Array[PitchCardView] = []
## The card picked with the keyboard or a controller (-1 = none).
var focus: int = -1
var _open: bool = false
var _seen: Array = []
var _draw_btn: FeelButton
var _discard_btn: FeelButton
var _close_btn: FeelButton


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_draw_btn = FeelButton.make("", FeelButton.Tone.SECONDARY, "", Vector2(250, 48))
	_draw_btn.pressed.connect(show_pile.bind(true))
	add_child(_draw_btn)
	_discard_btn = FeelButton.make("", FeelButton.Tone.SECONDARY, "", Vector2(250, 48))
	_discard_btn.pressed.connect(show_pile.bind(false))
	add_child(_discard_btn)
	_close_btn = FeelButton.make("Back to the climb", FeelButton.Tone.PRIMARY, "Esc", Vector2(290, 48))
	_close_btn.pressed.connect(close)
	add_child(_close_btn)
	resized.connect(func() -> void:
		if _open:
			_build(false))


func is_open() -> bool:
	return _open


func open(p_runner: PitchRunner, is_draw: bool) -> void:
	runner = p_runner
	_open = true
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.12)
	show_pile(is_draw)


func show_pile(is_draw: bool) -> void:
	showing_draw = is_draw
	focus = -1
	PitchAudio.sfx("card_shuffle", 1.0 if is_draw else 0.9, -8.0)
	_build(true)


func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	_clear()
	PitchAudio.sfx("card_pickup", 0.9, -10.0)
	closed.emit()


## The pile changed while it was open (a card that was still being counted
## landed, or the turn ended): show it as it is now.
func sync() -> void:
	if _open and _pile() != _seen:
		focus = -1
		_build(false)


func _pile() -> Array:
	return (runner.draw_pile if showing_draw else runner.discard).duplicate()


## The cards of a pile in a fixed order that says nothing about when
## they'll be drawn: moves, skills, powers, dead cards, each by name.
static func sorted(cards: Array) -> Array:
	var out := cards.duplicate()
	out.sort_custom(func(a: PitchCard, b: PitchCard) -> bool:
		if a.kind != b.kind:
			return a.kind < b.kind
		return a.display_title() < b.display_title())
	return out


func _clear() -> void:
	for v in views:
		remove_child(v)
		v.queue_free()
	views.clear()


## The biggest card size at which [param n] cards fit in [param area], and
## how many go in a row.
static func fit(n: int, area: Vector2) -> Array:
	var sc := 1.0
	while sc > 0.3:
		var cw := PitchCardView.SIZE.x * sc + GAP
		var ch := PitchCardView.SIZE.y * sc + GAP
		var per_row := maxi(1, int((area.x + GAP) / cw))
		if ceili(n / float(per_row)) * ch - GAP <= area.y:
			# Even rows: 8 cards read better as 4 and 4 than as 6 and 2.
			var rows := ceili(n / float(per_row))
			return [sc, ceili(n / float(rows)) if rows > 0 else per_row]
		sc -= 0.04
	return [sc, maxi(1, int((area.x + GAP) / (PitchCardView.SIZE.x * sc + GAP)))]


func _build(deal: bool) -> void:
	_clear()
	_seen = _pile()
	var cards := sorted(_seen)
	var n := cards.size()
	var area := Vector2(size.x - SIDE * 2.0, size.y - TOP - BOTTOM)
	var how := fit(n, area)
	var sc: float = how[0]
	var per_row: int = how[1]
	var cs := PitchCardView.SIZE * sc
	var rows := ceili(n / float(per_row))
	var y0 := TOP + (area.y - (rows * (cs.y + GAP) - GAP)) * 0.5
	for i in n:
		var row := i / per_row
		var in_row := mini(per_row, n - row * per_row)
		var x0 := (size.x - (in_row * (cs.x + GAP) - GAP)) * 0.5
		var v := PitchCardView.new().setup(cards[i]).with_chalk()
		v.base_scale = sc
		v.pivot_offset = PitchCardView.SIZE * 0.5
		v.scale = Vector2(sc, sc)
		# Brought forward to a bit over full size, whatever size it lies at.
		v.zoom = 1.12 / sc - 1.0
		v.home = Vector2(x0 + (i % per_row) * (cs.x + GAP), y0 + row * (cs.y + GAP)) + cs * 0.5 - v.pivot_offset
		v.position = v.home
		v.pressed.connect(func(cv: PitchCardView) -> void: CardInspector.open(cv.card))
		v.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		add_child(v)
		views.append(v)
		if deal:
			v.slide_from(v.home + Vector2(0, 40), minf(0.012 * i, 0.2), 0.2)
	_draw_btn.text = "Draw pile  ·  %d" % runner.draw_pile.size()
	_discard_btn.text = "Discard pile  ·  %d" % runner.discard.size()
	_draw_btn.tone = FeelButton.Tone.PRIMARY if showing_draw else FeelButton.Tone.SECONDARY
	_discard_btn.tone = FeelButton.Tone.SECONDARY if showing_draw else FeelButton.Tone.PRIMARY
	_draw_btn.position = Vector2(size.x * 0.5 - 258, 22)
	_discard_btn.position = Vector2(size.x * 0.5 + 8, 22)
	_close_btn.key_text = "Esc" if not InputMode.using_pad() else "B"
	_close_btn.position = Vector2((size.x - _close_btn.size.x) * 0.5, size.y - 64)
	queue_redraw()


func _set_focus(i: int) -> void:
	if views.is_empty():
		return
	focus = posmod(i, views.size())
	for k in views.size():
		views[k].selected = k == focus
		views[k].set_lift(1.0 if k == focus else 0.0)
		views[k].queue_redraw()
	PitchAudio.sfx("card_hover", 1.0, -8.0)


func _unhandled_input(ev: InputEvent) -> void:
	if not _open or not (ev is InputEventKey):
		return
	# Nothing behind it hears a key while it's open.
	get_viewport().set_input_as_handled()
	if not ev.pressed or ev.echo:
		return
	match ev.keycode:
		KEY_TAB:
			show_pile(not showing_draw)
		KEY_LEFT:
			_set_focus(focus - 1 if focus >= 0 else views.size() - 1)
		KEY_RIGHT:
			_set_focus(focus + 1)
		KEY_UP, KEY_DOWN:
			var per_row: int = fit(views.size(), Vector2(size.x - SIDE * 2.0, size.y - TOP - BOTTOM))[1]
			var to := focus + (per_row if ev.keycode == KEY_DOWN else -per_row)
			if focus < 0:
				_set_focus(0)
			elif to >= 0 and to < views.size():
				_set_focus(to)
		KEY_ENTER, KEY_KP_ENTER:
			if focus >= 0 and focus < views.size():
				CardInspector.open(views[focus].card)
		KEY_D, KEY_ESCAPE:
			close()


func _gui_input(e: InputEvent) -> void:
	# A click beside the cards goes back to the climb.
	if _open and e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		accept_event()
		close()


## The line under the plaques: what this pile is and what it isn't.
func note() -> String:
	if showing_draw:
		if runner.draw_pile.is_empty():
			return "The draw pile is empty. The discard is shuffled back in when you next draw."
		return "The cards still to come. Sorted by kind, not in the order you'll draw them."
	if runner.discard.is_empty():
		return "Nothing discarded yet. Cards you play, and the ones left at End turn, land here."
	return "Played and left over. They're shuffled back in when the draw pile runs out."


func _draw() -> void:
	if not _open or runner == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.05, 0.93))
	UIStyle.draw_text_centered(self, UIStyle.body_bold(), Vector2(size.x * 0.5, 94), note(), 16, UIStyle.CREAM)
	if not views.is_empty():
		var hint := "← → pick a card  ·  A read it  ·  RB the other pile" if InputMode.using_pad() else "Click or right-click a card to read it in full  ·  Tab the other pile"
		UIStyle.draw_text_centered(self, UIStyle.body_heavy(), Vector2(size.x * 0.5, 116), hint, 13, UIStyle.CREAM_DIM)
	else:
		var r := Rect2(Vector2(size.x * 0.5, TOP + (size.y - TOP - BOTTOM) * 0.5) - PitchCardView.SIZE * 0.5, PitchCardView.SIZE)
		draw_style_box(UIStyle.box(Color(UIStyle.CHARCOAL, 0.45), 12, Color(UIStyle.CREAM_DIM, 0.35), 2), r)
		UIStyle.draw_text_centered(self, UIStyle.body_heavy(), r.get_center(), "Empty", 18, UIStyle.CREAM_DIM)
