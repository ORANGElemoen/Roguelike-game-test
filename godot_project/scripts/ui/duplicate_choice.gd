class_name DuplicateChoice
extends Control
## Taking a card you already have (from a reward or a trader): merge the
## two into the "+" version, or keep both as separate cards (see "Card
## upgrades" in DESIGN_DECISIONS.md). Shows both results side by side.
##
##   choice.ask(deck, card)
##   var answer: int = await choice.answered   # MERGE, KEEP_BOTH or BACK
##
## Keys: 1 merge, 2 keep both, ← → and Enter, Esc back. Mouse: click a card
## or its plaque.

signal answered(answer: int)

const BACK := 0
const MERGE := 1
const KEEP_BOTH := 2
const GAP := 90.0

var _open: bool = false
var _focus: int = MERGE
var _views: Array[CardView] = []
var _plaques: Array[PlaqueButton] = []
var _notes: Array[Label] = []
var _title: Label
var _sub: Label
var _hint: Label
var _frame: Rect2


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 50  # above lifted cards on the screen below (they use 20)
	visible = false
	resized.connect(_layout)


func is_open() -> bool:
	return _open


## Opens the choice for gaining [param card] when [param deck] already has
## one it can merge with.
func ask(deck: PlayerDeck, card: CardDefinition) -> void:
	for child in get_children():
		child.queue_free()
	_views.clear()
	_plaques.clear()
	_notes.clear()
	var target := deck.merge_target(card)
	var have := target if target != null else card
	var up := CardUpgrades.upgraded(have)
	_title = UIStyle.label(self, "YOU ALREADY HAVE %s" % have.display_name.to_upper(), 26, UIStyle.CREAM, UIStyle.display_font(900), 6)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub = UIStyle.label(self, "Merge the two into a stronger card, or keep both.", 16, UIStyle.CREAM_DIM, UIStyle.body_bold(), 4)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var specs := [
		[up, "MERGE", "1", "One %s, stronger." % up.display_name, MERGE],
		[card, "KEEP BOTH", "2", "Two %s cards, each played on its own." % card.display_name, KEEP_BOTH],
	]
	for spec in specs:
		var answer: int = spec[4]
		var v := CardView.new()
		v.setup(spec[0], CardView.Layout.FULL, answer, spec[2])
		v.lift_height = 14.0
		v.pressed.connect(func(_view: CardView) -> void: _answer(answer))
		v.hover_changed.connect(func(_view: CardView, on: bool) -> void:
			if on:
				_set_focus(answer))
		add_child(v)
		_views.append(v)
		var p := PlaqueButton.new()
		p.text = spec[1]
		p.key_text = spec[2]
		p.pressed.connect(func() -> void: _answer(answer))
		add_child(p)
		_plaques.append(p)
		var note := UIStyle.label(self, spec[3], 14, UIStyle.CREAM, UIStyle.body_bold(), 0, CardView.FULL_SIZE.x + 60)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_notes.append(note)
	_hint = UIStyle.label(self, "1 merge  ·  2 keep both  ·  ← → and Enter  ·  Esc back", UIStyle.hint_size(), UIStyle.CREAM_DIM, UIStyle.body_bold(), 4)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_open = true
	visible = true
	_set_focus(MERGE)
	_layout()


func _layout() -> void:
	if _title == null or _views.size() < 2:
		return
	var frame_w := CardView.FULL_SIZE.x * 2 + GAP + 200
	var frame_h := 520.0
	_frame = Rect2(Vector2((size.x - frame_w) * 0.5, (size.y - frame_h) * 0.5), Vector2(frame_w, frame_h))
	_title.size = Vector2(frame_w, 36)
	_title.position = _frame.position + Vector2(0, 30)
	_sub.size = Vector2(frame_w, 22)
	_sub.position = _frame.position + Vector2(0, 70)
	var x := _frame.get_center().x - CardView.FULL_SIZE.x - GAP * 0.5
	var y := _frame.position.y + 120
	for i in 2:
		_views[i].home = Vector2(x, y)
		var p := _plaques[i]
		p.position = Vector2(x + (CardView.FULL_SIZE.x - p.size.x) * 0.5, y + CardView.FULL_SIZE.y + 14)
		_notes[i].size = Vector2(CardView.FULL_SIZE.x + 60, 40)
		_notes[i].position = Vector2(x - 30, y + CardView.FULL_SIZE.y + 66)
		x += CardView.FULL_SIZE.x + GAP
	_hint.size = Vector2(frame_w, 20)
	_hint.position = Vector2(_frame.position.x, _frame.end.y - 30)
	queue_redraw()


func _draw() -> void:
	if not _open:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.03, 0.7))
	UIStyle.draw_panel(self, _frame, 14, UIStyle.CHARCOAL)
	if _views.size() == 2:
		var a := _views[0].home + CardView.FULL_SIZE * Vector2(1.0, 0.5)
		var b := _views[1].home + Vector2(0, CardView.FULL_SIZE.y * 0.5)
		UIStyle.draw_text_centered(self, UIStyle.display_font(700), (a + b) * 0.5 + Vector2(0, -6), "or", 18, UIStyle.CREAM_DIM, 3)


## The focused answer's plaque is the bright one (Enter takes it).
func _set_focus(answer: int) -> void:
	_focus = answer
	for i in _plaques.size():
		_plaques[i].color = UIStyle.BURNT if i + 1 == answer else UIStyle.EARTH


func _answer(answer: int) -> void:
	if not _open:
		return
	_open = false
	visible = false
	answered.emit(answer)


func handle_key(keycode: Key) -> void:
	match keycode:
		KEY_1:
			_answer(MERGE)
		KEY_2:
			_answer(KEEP_BOTH)
		KEY_LEFT, KEY_RIGHT:
			_set_focus(KEEP_BOTH if _focus == MERGE else MERGE)
		KEY_ENTER, KEY_KP_ENTER:
			_answer(_focus)
		KEY_ESCAPE:
			_answer(BACK)


func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()
