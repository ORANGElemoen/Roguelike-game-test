class_name PackPicker
extends Control
## Lighten your pack, at Prue's stall (Stage 3 of the builds plan, 24 Dec
## 2026): every card you own, laid out to pick one for Prue to take. A card
## that can't go (the climbing deck would drop below a full hand) is dimmed
## with the reason. The full card shows on the right.
##
##   picker.open(expedition, stock)
##   var card: CardDefinition = await picker.picked   # null = back
##
## Keys: ← → ↑ ↓ choose, Enter takes the chosen card, Esc back.
## Mouse: click a card to choose it, click again (or the plaque) to take it.
##
## The same picker sharpens a card (v0.2): open(expedition, stock,
## PackPicker.Mode.SHARPEN) lists every card, dims the ones already "+"
## with the reason, and shows the chosen card's "+" version on the right.

signal picked(card: CardDefinition)

enum Mode { REMOVE, SHARPEN }

const COLS := 7
const GAP := 10.0
const SIDE_W := 200.0

var expedition: ExpeditionState
var stock: TraderStock
var mode: Mode = Mode.REMOVE
var _cards: Array[CardDefinition] = []
var _views: Array[CardView] = []
var _focus: int = -1
var _open: bool = false
var _scale: float = 1.0
var _frame: Rect2
var _title: Label
var _sub: Label
var _status: Label
var _hint: Label
var _detail: CardView
var _take: PlaqueButton
var _back: PlaqueButton


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 50
	visible = false
	resized.connect(_layout)


func is_open() -> bool:
	return _open


## The cards on offer to remove, in pack order: the passive row, the
## climbing deck, then the bench.
static func cards_of(deck: PlayerDeck) -> Array[CardDefinition]:
	var out: Array[CardDefinition] = []
	for c in deck.build:
		out.append(c)
	for c in deck.actives:
		if not out.has(c):
			out.append(c)
	for c in deck.owned:
		if not out.has(c):
			out.append(c)
	return out


func open(p_expedition: ExpeditionState, p_stock: TraderStock, p_mode: Mode = Mode.REMOVE) -> void:
	expedition = p_expedition
	stock = p_stock
	mode = p_mode
	for child in get_children():
		child.queue_free()
	_views.clear()
	_cards = cards_of(expedition.deck)
	var sharpen := mode == Mode.SHARPEN
	_title = UIStyle.label(self, "SHARPEN A CARD" if sharpen else "LIGHTEN YOUR PACK", 28, UIStyle.CREAM, UIStyle.display_font(900), 6)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := "Prue takes one card off you for %d Supplies. A thinner deck draws its best cards more often." % TraderStock.remove_price(expedition)
	if sharpen:
		sub = "Prue turns one card into its + version for %d Supplies. It stays where it is in your pack." % TraderStock.SHARPEN_PRICE
	_sub = UIStyle.label(self, sub, 16, UIStyle.CREAM_DIM, UIStyle.body_bold(), 4)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in _cards.size():
		var v := CardView.new()
		v.show_chalk = true
		v.setup(_cards[i], CardView.Layout.COMPACT, i)
		v.lift_height = 8.0
		v.pressed.connect(func(_view: CardView) -> void: _click(i))
		v.hover_changed.connect(func(_view: CardView, on: bool) -> void:
			if on:
				_set_focus(i))
		var why := _why_for(_cards[i])
		if why != "":
			v.modulate = Color(0.6, 0.56, 0.52)
		add_child(v)
		_views.append(v)
	_detail = CardView.new()
	_detail.show_chalk = true
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.visible = false
	add_child(_detail)
	_status = UIStyle.label(self, "", 15, UIStyle.CREAM_DIM, UIStyle.body_heavy(), 3)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_take = PlaqueButton.new()
	_take.text = "SHARPEN" if sharpen else "REMOVE"
	_take.key_text = "Enter"
	_take.color = UIStyle.EARTH if sharpen else UIStyle.BAD.darkened(0.2)
	_take.pressed.connect(_confirm)
	add_child(_take)
	_back = PlaqueButton.new()
	_back.text = "BACK"
	_back.key_text = "Esc"
	_back.color = UIStyle.EARTH
	_back.pressed.connect(func() -> void: _finish(null))
	add_child(_back)
	_hint = UIStyle.label(self, "Arrow keys choose  ·  Enter %s  ·  Esc back" % ("sharpens it" if sharpen else "removes it"), UIStyle.hint_size(), UIStyle.CREAM_DIM, UIStyle.body_bold(), 4)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_open = true
	visible = true
	_focus = -1
	_refresh()
	_layout()


func _layout() -> void:
	if _title == null or not is_instance_valid(_title):
		return
	var rows := maxi(1, ceili(_cards.size() / float(COLS)))
	var cs := CardView.COMPACT_SIZE
	var grid_w := COLS * (cs.x + GAP) - GAP
	var grid_h := rows * (cs.y + GAP) - GAP
	var avail_h := size.y - 260.0
	_scale = clampf(avail_h / grid_h, 0.55, 1.0)
	var frame_w := minf(grid_w * _scale + SIDE_W + 80, size.x - 24)
	var frame_h := minf(grid_h * _scale + 230, size.y - 24)
	_frame = Rect2(Vector2((size.x - frame_w) * 0.5, (size.y - frame_h) * 0.5), Vector2(frame_w, frame_h))
	_title.size = Vector2(frame_w, 36)
	_title.position = _frame.position + Vector2(0, 20)
	_sub.size = Vector2(frame_w - 40, 22)
	_sub.position = _frame.position + Vector2(20, 58)
	var x0 := _frame.position.x + 30
	var y0 := _frame.position.y + 100
	for i in _views.size():
		var col := i % COLS
		var row := i / COLS
		_views[i].scale = Vector2(_scale, _scale)
		_views[i].home = Vector2(x0 + col * (cs.x + GAP) * _scale, y0 + row * (cs.y + GAP) * _scale)
	_detail.home = Vector2(_frame.end.x - SIDE_W - 10 + (SIDE_W - CardView.FULL_SIZE.x) * 0.5, y0)
	_status.size = Vector2(frame_w, 20)
	_status.position = Vector2(_frame.position.x, _frame.end.y - 84)
	var total := _take.size.x + 16 + _back.size.x
	_take.position = Vector2(_frame.get_center().x - total * 0.5, _frame.end.y - 56)
	_back.position = Vector2(_take.position.x + _take.size.x + 16, _frame.end.y - 56)
	_hint.size = Vector2(frame_w, 20)
	_hint.position = Vector2(_frame.position.x, _frame.end.y + 10)
	queue_redraw()


func _refresh() -> void:
	for i in _views.size():
		_views[i].selected = i == _focus
	_detail.visible = _focus >= 0
	var why := _why()
	if _focus >= 0:
		# Sharpening: show what the card becomes.
		var shown := _cards[_focus]
		if mode == Mode.SHARPEN and why == "":
			shown = CardUpgrades.upgraded(shown)
		_detail.setup(shown, CardView.Layout.FULL, 0)
		_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_take.visible = _focus >= 0 and why == ""
	if _focus < 0:
		_set_status("Pick a card for Prue to sharpen, or Back." if mode == Mode.SHARPEN else "Pick a card for Prue to take, or Back.", UIStyle.CREAM_DIM)
	elif why != "":
		_set_status(why, Color("ff9a7a"))
	elif mode == Mode.SHARPEN:
		var up := CardUpgrades.upgraded(_cards[_focus]).display_name
		_take.text = "SHARPEN %s" % _cards[_focus].display_name.to_upper()
		_set_status("Sharpen %s into %s for %d Supplies? (shown on the right)" % [_cards[_focus].display_name, up, TraderStock.SHARPEN_PRICE], UIStyle.GOLD)
	else:
		_take.text = "REMOVE %s" % _cards[_focus].display_name.to_upper()
		_set_status("Remove %s for %d Supplies? It's gone for the rest of this run." % [_cards[_focus].display_name, TraderStock.remove_price(expedition)], UIStyle.GOLD)
	_layout()


func _why() -> String:
	if _focus < 0:
		return ""
	return _why_for(_cards[_focus])


## Why [param card] can't be picked in this mode, or "".
func _why_for(card: CardDefinition) -> String:
	if mode == Mode.SHARPEN:
		return stock.why_not_sharpen_card(expedition, card)
	return stock.why_not_remove_card(expedition, card)


func _set_status(text: String, col: Color) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", col)


func _set_focus(i: int) -> void:
	if i == _focus:
		return
	_focus = i
	_refresh()


func _click(i: int) -> void:
	if _focus == i:
		_confirm()
	else:
		_set_focus(i)


func _confirm() -> void:
	if _focus < 0 or _why() != "":
		return
	_finish(_cards[_focus])


func _finish(card: CardDefinition) -> void:
	if not _open:
		return
	_open = false
	visible = false
	picked.emit(card)


## Tests and captures: choose card [param i] as if hovered.
func debug_focus(i: int) -> void:
	_set_focus(i)


func handle_key(keycode: Key) -> void:
	if _cards.is_empty():
		if keycode == KEY_ESCAPE:
			_finish(null)
		return
	match keycode:
		KEY_LEFT, KEY_RIGHT:
			var step := -1 if keycode == KEY_LEFT else 1
			_set_focus(0 if _focus < 0 else posmod(_focus + step, _cards.size()))
			MenuSounds.play(&"hover")
		KEY_UP, KEY_DOWN:
			var step := -COLS if keycode == KEY_UP else COLS
			_set_focus(0 if _focus < 0 else clampi(_focus + step, 0, _cards.size() - 1))
			MenuSounds.play(&"hover")
		KEY_ENTER, KEY_KP_ENTER:
			_confirm()
		KEY_ESCAPE:
			_finish(null)


func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if not _open:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.03, 0.75))
	UIStyle.draw_panel(self, _frame, 14, UIStyle.CHARCOAL)
	var side := Rect2(Vector2(_frame.end.x - SIDE_W - 10, _frame.position.y + 92), Vector2(SIDE_W, CardView.FULL_SIZE.y + 16))
	draw_style_box(UIStyle.box(Color(0, 0, 0, 0.18), 8, Color(UIStyle.EDGE, 0.5), 1), side)
	if _detail == null or not _detail.visible:
		UIStyle.draw_text_centered(self, UIStyle.body_bold(), side.get_center(), "Hover a card to see it", 13, UIStyle.CREAM_DIM, 0)
