class_name DeckEditor
extends Control
## The deck screen: choose which of your cards you take into the next
## section, and in what order the build resolves.
##
## - PASSIVE ROW: up to 3 techniques plus your equipment (one per Hands,
##   Feet and Pack slot), resolved strictly left to right. Drag to reorder,
##   or select a card and press ← →.
## - CLIMBING DECK: up to 10 active cards. Each section deals a hand of 6;
##   each card in it can be played once, up to 2 per decision window.
## - BENCH: cards you own but aren't taking.
## Select a card (click, or Tab to cycle) to see it full size on the right.
## Enter takes a benched card in (equipment swaps with what's in its slot)
## or benches a loadout card. D or Esc closes.
##
## HOOK FOR THE RUN FLOW: add to a CanvasLayer, call open(deck), await
## [signal closed]. Only open it between encounters; the deck must not change
## mid-climb. [signal closed] says whether anything changed.

signal closed(changed: bool)

const CARD_SCALE := 0.62
const SLOT := Vector2(CardView.COMPACT_SIZE.x * CARD_SCALE, CardView.COMPACT_SIZE.y * CARD_SCALE)
const STEP := 84.0
const SIDE_W := 300.0
const ROW_LABEL_H := 26.0

var deck: PlayerDeck

## One placed card: {"card", "list": "build" | "hand" | "bench", "index", "holder", "view"}
var _items: Array[Dictionary] = []
var _selected: CardDefinition = null
var _hovered: CardDefinition = null
var _changed: bool = false
var _detail: CardView
var _detail_title: Label
var _detail_info: Label
var _action: PlaqueButton
var _close: PlaqueButton
var _counts: Label
var _toast: Label
var _frame: Rect2
var _rows: Dictionary = {}  # list name -> Rect2 of its area
var _bench_scroll: ScrollContainer
var _bench_box: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	resized.connect(_rebuild)


func is_open() -> bool:
	return visible


func open(p_deck: PlayerDeck) -> void:
	deck = p_deck
	_changed = false
	_selected = null
	_hovered = null
	visible = true
	_rebuild()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit(_changed)


## Debug / captures: select a card by id.
func debug_select(id: StringName) -> void:
	for it in _items:
		if it.card.id == id:
			_select(it.card)
			return


# ---- Build ------------------------------------------------------------------

func _rebuild() -> void:
	if deck == null or not visible:
		return
	for child in get_children():
		child.queue_free()
	_items.clear()
	var w := size.x
	var h := size.y
	_frame = Rect2(Vector2(14, 14), Vector2(w - 28, h - 28))
	var left := _frame.position.x + 20
	var left_w := _frame.size.x - SIDE_W - 40

	var title := UIStyle.label(self, "YOUR DECK", 26, UIStyle.CREAM, UIStyle.display_font(900), 5)
	title.position = Vector2(left, _frame.position.y + 12)
	_counts = UIStyle.label(self, _count_text(), 15, UIStyle.CREAM_DIM, UIStyle.body_bold(), 3)
	_counts.position = Vector2(left + 190, _frame.position.y + 22)

	var y := _frame.position.y + 62
	# Build row.
	_rows["build"] = Rect2(Vector2(left, y), Vector2(left_w, ROW_LABEL_H + SLOT.y + 8))
	_row_label("PASSIVE ROW", "always on  ·  resolves left to right  ·  drag or ← → to reorder", Vector2(left, y))
	var x := left
	for i in deck.build.size():
		_place(deck.build[i], "build", i, Vector2(x, y + ROW_LABEL_H + 8))
		x += STEP
	var free_t := PlayerDeck.MAX_TECHNIQUES - deck.technique_count()
	for i in free_t:
		_empty_socket(Vector2(x, y + ROW_LABEL_H + 8), "technique")
		x += STEP
	y += ROW_LABEL_H + SLOT.y + 18

	# Equipment slots.
	var sx := left
	for slot in PlayerDeck.SLOTS:
		var item := deck.equipped(slot)
		var plate := SlotPlate.new()
		plate.slot_name = CardDefinition.equipment_slot_name(slot).to_upper()
		plate.item_name = item.display_name if item else "empty"
		plate.filled = item != null
		plate.position = Vector2(sx, y)
		add_child(plate)
		sx += SlotPlate.SIZE.x + 10
	y += SlotPlate.SIZE.y + 16

	# Hand row.
	_rows["hand"] = Rect2(Vector2(left, y), Vector2(left_w, ROW_LABEL_H + SLOT.y + 8))
	_row_label("CLIMBING DECK", "active cards you play  ·  each section deals a hand of %d  ·  up to %d per decision window" % [PlayerDeck.HAND_SIZE, DecisionWindow.MAX_PLAYS], Vector2(left, y))
	x = left
	for i in deck.actives.size():
		_place(deck.actives[i], "hand", i, Vector2(x, y + ROW_LABEL_H + 8))
		x += STEP
	for i in PlayerDeck.MAX_ACTIVES - deck.actives.size():
		_empty_socket(Vector2(x, y + ROW_LABEL_H + 8), "active")
		x += STEP
	y += ROW_LABEL_H + SLOT.y + 18

	# Bench, scrolling when it outgrows the screen.
	var bench := deck.bench()
	_row_label("BENCH", "%d card%s you own but aren't taking" % [bench.size(), "" if bench.size() == 1 else "s"], Vector2(left, y))
	y += ROW_LABEL_H + 8
	var bench_h := _frame.end.y - y - 14
	_rows["bench"] = Rect2(Vector2(left, y), Vector2(left_w, bench_h))
	_bench_scroll = ScrollContainer.new()
	_bench_scroll.position = Vector2(left - 4, y - 6)
	_bench_scroll.size = Vector2(left_w + 8, bench_h + 6)
	_bench_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_bench_scroll)
	_bench_box = Control.new()
	_bench_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_bench_scroll.add_child(_bench_box)
	var per_row := maxi(int((left_w + STEP - SLOT.x) / STEP), 1)
	for i in bench.size():
		var p := Vector2(4 + (i % per_row) * STEP, 12 + (i / per_row) * (SLOT.y + 10))
		_place(bench[i], "bench", i, p, _bench_box)
	_bench_box.custom_minimum_size = Vector2(left_w, 12 + ceili(bench.size() / float(per_row)) * (SLOT.y + 10) + 8)
	if bench.is_empty():
		var none := UIStyle.label(self, "Nothing on the bench. Cards you win go here when your loadout is full.", 14, UIStyle.CREAM_DIM, UIStyle.body_bold())
		none.position = Vector2(left, y + 12)

	# Right-hand detail panel.
	var side := Rect2(Vector2(_frame.end.x - SIDE_W - 14, _frame.position.y + 14), Vector2(SIDE_W, _frame.size.y - 28))
	_rows["side"] = side
	_detail = CardView.new()
	_detail.show_chalk = true
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_detail)
	_detail.visible = false
	_detail_title = UIStyle.label(self, "", 13, UIStyle.SANDSTONE_LIGHT, UIStyle.display_font(800), 3, SIDE_W - 32)
	_detail_title.position = side.position + Vector2(16, 14)
	_detail_info = UIStyle.label(self, "", 14, UIStyle.CREAM, UIStyle.body_bold(), 0, SIDE_W - 32)
	_detail_info.position = side.position + Vector2(16, 300)
	_detail_info.size = Vector2(SIDE_W - 32, 110)
	_action = PlaqueButton.new()
	_action.key_text = "Enter"
	_action.visible = false
	_action.pressed.connect(_do_action)
	add_child(_action)
	_close = PlaqueButton.new()
	_close.text = "DONE"
	_close.key_text = "D"
	_close.color = UIStyle.EARTH
	_close.pressed.connect(close)
	add_child(_close)
	_close.position = Vector2(side.end.x - _close.size.x - 12, side.end.y - _close.size.y - 12)
	_toast = UIStyle.label(self, "", 14, UIStyle.BAD.lightened(0.3), UIStyle.body_heavy(), 3, SIDE_W - 32)
	_toast.position = side.position + Vector2(16, side.size.y - 110)
	_toast.size = Vector2(SIDE_W - 32, 44)
	_refresh_detail()
	queue_redraw()


func _row_label(name: String, sub: String, at: Vector2) -> void:
	var l := UIStyle.label(self, name, 15, UIStyle.SANDSTONE_LIGHT, UIStyle.display_font(800), 3)
	l.position = at
	var s := UIStyle.label(self, sub, 13, UIStyle.CREAM_DIM, UIStyle.body_bold(), 2)
	s.position = at + Vector2(UIStyle.display_font(800).get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 14, 2)


func _place(card: CardDefinition, list: String, index: int, at: Vector2, parent: Control = null) -> void:
	var holder := Control.new()
	holder.position = at
	holder.size = CardView.COMPACT_SIZE
	holder.scale = Vector2.ONE * CARD_SCALE
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent != null else self).add_child(holder)
	var v := CardView.new()
	v.show_chalk = true
	v.setup(card, CardView.Layout.COMPACT, index)
	v.lift_height = 8.0
	v.hover_scale = 0.04
	v.reorder_enabled = list == "build"
	v.selected = card == _selected
	v.hover_changed.connect(func(_view: CardView, on: bool) -> void:
		_hovered = card if on else (null if _hovered == card else _hovered)
		_refresh_detail())
	v.pressed.connect(func(_view: CardView) -> void:
		if _selected == card:
			_do_action()
		else:
			_select(card))
	if list == "build":
		v.reorder_requested.connect(func(from: int, to: int) -> void:
			deck.move_in_build(from, to)
			_changed = true
			_rebuild())
	holder.add_child(v)
	_items.append({"card": card, "list": list, "index": index, "holder": holder, "view": v})


func _empty_socket(at: Vector2, kind: String) -> void:
	var s := EmptySocket.new()
	s.kind = kind
	s.position = at
	s.size = SLOT
	add_child(s)


func _count_text() -> String:
	var eq := deck.equipment_count()
	return "Passive: techniques %d/%d, equipment %d/3    Climbing deck %d/%d    Supplies %d" % [
		deck.technique_count(), PlayerDeck.MAX_TECHNIQUES, eq, deck.actives.size(), PlayerDeck.MAX_ACTIVES, deck.supplies]


# ---- Selection and actions -------------------------------------------------------

func _select(card: CardDefinition) -> void:
	_selected = card
	_toast.text = ""
	for it in _items:
		(it.view as CardView).selected = it.card == card
	_refresh_detail()


func _refresh_detail() -> void:
	if _detail == null:
		return
	var card := _hovered if _hovered != null else _selected
	var side: Rect2 = _rows.get("side", Rect2())
	if card == null:
		_detail.visible = false
		_detail_title.text = "SELECT A CARD"
		_detail_info.text = "Click a card to see it here.\nTab cycles through your cards."
		_action.visible = false
		return
	_detail.setup(card, CardView.Layout.FULL, 0)
	_detail.visible = true
	_detail.home = side.position + Vector2((SIDE_W - CardView.FULL_SIZE.x) * 0.5, 40)
	var place := deck.place_of(card)
	var where := ""
	match place:
		PlayerDeck.Place.BUILD:
			where = "In your build, position %d of %d." % [deck.build.find(card) + 1, deck.build.size()]
		PlayerDeck.Place.HAND:
			where = "In your climbing deck, card %d of %d. Each section deals %d of them into your hand." % [deck.actives.find(card) + 1, deck.actives.size(), mini(PlayerDeck.HAND_SIZE, deck.actives.size())]
		PlayerDeck.Place.BENCH:
			where = "On the bench. " + deck.take_preview(card)
	_detail_title.text = "%s  ·  %s" % [card.rarity_name().to_upper(), _kind_text(card)]
	_detail_info.text = where
	# The action applies to the selected card, not the hovered one.
	_action.visible = _selected != null
	if _selected != null:
		var sp := deck.place_of(_selected)
		if sp == PlayerDeck.Place.BENCH:
			var cur := deck.equipped(_selected.equipment_slot) if _selected.is_equipment() else null
			_action.text = ("SWAP IN" if cur != null else "TAKE IT")
		else:
			_action.text = "BENCH IT"
		_action.position = Vector2(side.position.x + (SIDE_W - _action.size.x) * 0.5, side.position.y + 420)


func _kind_text(card: CardDefinition) -> String:
	if card.is_active():
		return "ACTIVE"
	if card.is_equipment():
		return "EQUIPMENT, " + card.slot_name().to_upper()
	return "TECHNIQUE"


func _do_action() -> void:
	if _selected == null:
		return
	var card := _selected
	if deck.place_of(card) == PlayerDeck.Place.BENCH:
		var why := deck.take(card)
		if why != "":
			_toast.text = why
			return
	else:
		deck.bench_card(card)
	_changed = true
	_rebuild()
	_select(card)


func _move_selected(step: int) -> void:
	if _selected == null:
		return
	match deck.place_of(_selected):
		PlayerDeck.Place.BUILD:
			var i := deck.build.find(_selected)
			deck.move_in_build(i, clampi(i + step, 0, deck.build.size() - 1))
		PlayerDeck.Place.HAND:
			var i := deck.actives.find(_selected)
			deck.move_in_hand(i, clampi(i + step, 0, deck.actives.size() - 1))
		_:
			return
	_changed = true
	var card := _selected
	_rebuild()
	_select(card)


func _cycle(step: int) -> void:
	if _items.is_empty():
		return
	var i := -1
	for k in _items.size():
		if _items[k].card == _selected:
			i = k
	i = posmod(i + step, _items.size())
	_select(_items[i].card)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_D, KEY_ESCAPE:
				if not event.echo:
					close()
			KEY_ENTER, KEY_KP_ENTER:
				if not event.echo:
					_do_action()
			KEY_LEFT:
				_move_selected(-1)
			KEY_RIGHT:
				_move_selected(1)
			KEY_TAB:
				_cycle(-1 if event.shift_pressed else 1)
		get_viewport().set_input_as_handled()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.03, 0.03, 0.8))
	if _frame.size == Vector2.ZERO:
		return
	UIStyle.draw_panel(self, _frame, 14, UIStyle.CHARCOAL)
	var side: Rect2 = _rows.get("side", Rect2())
	if side.size != Vector2.ZERO:
		UIStyle.draw_panel(self, side, 10, UIStyle.CHARCOAL_2, false)
	for key in ["build", "hand"]:
		if _rows.has(key):
			var r: Rect2 = _rows[key]
			draw_line(Vector2(r.position.x, r.position.y + ROW_LABEL_H), Vector2(r.end.x, r.position.y + ROW_LABEL_H), Color(UIStyle.EDGE, 0.6), 1.0)
	if _rows.has("build"):
		# Order arrow under the build row.
		var r: Rect2 = _rows["build"]
		var n := deck.build.size()
		if n > 1:
			var ay := r.position.y + ROW_LABEL_H + 8 + SLOT.y + 6
			draw_line(Vector2(r.position.x + 10, ay), Vector2(r.position.x + (n - 1) * STEP + SLOT.x - 10, ay), Color(UIStyle.SANDSTONE, 0.5), 2.0)
			var tip := Vector2(r.position.x + (n - 1) * STEP + SLOT.x - 10, ay)
			draw_colored_polygon(PackedVector2Array([tip + Vector2(6, 0), tip + Vector2(-2, -5), tip + Vector2(-2, 5)]), Color(UIStyle.SANDSTONE, 0.7))


## A dashed empty slot in the build or hand.
class EmptySocket:
	extends Control
	var kind: String = "technique"

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(UIStyle.box(Color(0, 0, 0, 0.25), 8), r)
		var col := Color(UIStyle.CREAM_DIM, 0.35)
		var dash := 6.0
		var x := 4.0
		while x < r.size.x - 4:
			draw_line(Vector2(x, 2), Vector2(minf(x + dash, r.size.x - 4), 2), col, 1.5)
			draw_line(Vector2(x, r.size.y - 2), Vector2(minf(x + dash, r.size.x - 4), r.size.y - 2), col, 1.5)
			x += dash * 2
		var y := 4.0
		while y < r.size.y - 4:
			draw_line(Vector2(2, y), Vector2(2, minf(y + dash, r.size.y - 4)), col, 1.5)
			draw_line(Vector2(r.size.x - 2, y), Vector2(r.size.x - 2, minf(y + dash, r.size.y - 4)), col, 1.5)
			y += dash * 2
		UIStyle.draw_text_centered(self, UIStyle.display_font(800), r.get_center() + Vector2(0, -6), "+", 22, col)
		UIStyle.draw_text_centered(self, UIStyle.body_bold(), r.get_center() + Vector2(0, 16), kind, 11, col)


## One equipment slot: name, and what's in it.
class SlotPlate:
	extends Control
	const SIZE := Vector2(210, 34)
	var slot_name: String = ""
	var item_name: String = ""
	var filled: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = SIZE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, SIZE)
		draw_style_box(UIStyle.box(UIStyle.CHARCOAL_3, 6, UIStyle.EDGE, 1), r)
		var tag := Rect2(Vector2(4, 4), Vector2(62, SIZE.y - 8))
		draw_style_box(UIStyle.box(UIStyle.BURNT_DEEP if filled else UIStyle.CHARCOAL_2, 4), tag)
		UIStyle.draw_text_centered(self, UIStyle.display_font(800), tag.get_center() + Vector2(0, -1), slot_name, 11, UIStyle.CREAM)
		draw_string(UIStyle.body_bold(), Vector2(76, 22), item_name, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 84, 14, UIStyle.CREAM if filled else UIStyle.CREAM_DIM)
