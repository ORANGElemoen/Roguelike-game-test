class_name TraderScreen
extends Control
## The travelling trader's stall (see "Traders" in DESIGN_DECISIONS.md):
## six cards (techniques, equipment and active cards), one of them on sale,
## and a hot meal, for Supplies. Buy as much as you can pay for, then Next
## goes back to the mountain. Hover or pick a card to see it full size.
##
##   var screen := TraderScreen.new()
##   some_canvas_layer.add_child(screen)
##   screen.open(expedition, expedition.trader_stock(node, pool))
##   await screen.finished
##
## Controls: 1-6 pick a card, 7 the meal; the same key again or the Buy
## plaque buys it; Enter or the Next plaque leaves; Esc clears; D asks for
## the deck editor. ← → (D-pad on a controller) step through the stall,
## and then Enter (A) buys what they're on; Enter with nothing picked leaves.
## Mouse: click to pick, click
## again to buy. R (or the Lighten pack plaque) opens the PackPicker: Prue
## takes one card off you per visit (Stage 3 of the builds plan).
## S (the controller's LT, or the Sharpen plaque) opens it to sharpen a card
## instead: Prue upgrades one card to its "+" version per visit (v0.2).

## Prue said line [param index] of [param moment] (LoreText.PRUE_LINES).
signal prue_spoke(moment: StringName, index: int, line: String)
signal finished
signal deck_requested

const CARD_GAP := 14.0
const NOTE_H := 34.0
## Space between two cards' notes.
const NOTE_GAP := 12.0
const SIDE_W := 196.0
## The meal's index in the selection (after the cards).
const MEAL := 99

var expedition: ExpeditionState
var stock: TraderStock

var _views: Array[CardView] = []
var _prices: Array[Label] = []
var _sale_tags: Array[Label] = []
## Full-size view of the hovered or picked card.
var _detail: CardView
var _hovered: int = -1
## What Prue last said (polish item 7): a greeting picked per visit, then
## a word on each sale, purchase, meal or empty purse.
var prue_line: String = ""
## Picks lines so the same stall says the same things.
var _talk: int = 0
var _sale_said := false
var _notes: Array[Label] = []
var _meal: MealTile
## Prue, by the title.
var portrait: LorePortrait
var _meal_note: Label
var _buy: PlaqueButton
var _next: PlaqueButton
var _title: Label
var _sub: Label
var _status: Label
var _hint: Label
var _selected: int = -1  # 0..5 cards, MEAL the meal
## The pick came from ← → (so Enter buys it rather than leaving).
var _stepped: bool = false
## Merge or keep both, when buying a card you already have.
var _choice: DuplicateChoice
## Lighten your pack: the plaque and the card picker.
var _pack: PlaqueButton
## Sharpen a card: Prue upgrades one card to its "+" version.
var _sharpen: PlaqueButton
var _picker: PackPicker
var _frame: Rect2
var _open: bool = false


func _ready() -> void:
	add_to_group(&"input_device_listeners")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	resized.connect(_layout)


func open(p_expedition: ExpeditionState, p_stock: TraderStock) -> void:
	expedition = p_expedition
	stock = p_stock
	_selected = -1
	_open = true
	_talk = absi(hash([expedition.seed, expedition.current_id]))
	_sale_said = false
	say(&"greet")
	_build()
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


func is_open() -> bool:
	return _open


## Leaves the stall (Next).
func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	finished.emit()


## Debug / tests: pick an item as if clicked once.
func debug_select(i: int) -> void:
	_select(i)


## Updates the "where it goes" lines after the deck changed.
func refresh_notes() -> void:
	_refresh()


# ---- Build ------------------------------------------------------------------

func _build() -> void:
	for child in get_children():
		child.queue_free()
	_views.clear()
	_prices.clear()
	_sale_tags.clear()
	_notes.clear()
	_hovered = -1
	portrait = LorePortrait.new()
	portrait.character = &"prue"
	add_child(portrait)
	_title = UIStyle.label(self, LoreText.TRADER_TITLE, 30, UIStyle.CREAM, UIStyle.display_font(900), 6)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub = UIStyle.label(self, "", 17, UIStyle.CREAM_DIM, UIStyle.body_bold(), 4)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in stock.cards.size():
		var v := CardView.new()
		v.show_chalk = true
		v.setup(stock.cards[i], CardView.Layout.COMPACT, i, str(i + 1))
		v.lift_height = 10.0
		v.pressed.connect(func(_view: CardView) -> void: _click(i))
		v.hover_changed.connect(func(_view: CardView, on: bool) -> void:
			_hovered = i if on else (-1 if _hovered == i else _hovered)
			_refresh_detail())
		add_child(v)
		_views.append(v)
		var price := UIStyle.label(self, "", 15, UIStyle.GOLD, UIStyle.display_font(900), 4)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_prices.append(price)
		var tag := UIStyle.label(self, "", 13, UIStyle.CREAM, UIStyle.display_font(900), 4)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.visible = stock.is_on_sale(i)
		tag.text = "SALE  -%d%%" % stock.sale_percent
		_sale_tags.append(tag)
		var note := UIStyle.label(self, "", 12, UIStyle.CREAM, UIStyle.body_bold(), 0, CardView.COMPACT_SIZE.x + CARD_GAP - NOTE_GAP)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_notes.append(note)
	_detail = CardView.new()
	_detail.show_chalk = true
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.visible = false
	add_child(_detail)
	_meal = MealTile.new()
	_meal.key_text = str(stock.cards.size() + 1)
	_meal.pressed.connect(func(_t: ChoiceTile) -> void: _click(MEAL))
	add_child(_meal)
	_meal_note = UIStyle.label(self, "", 13, UIStyle.CREAM, UIStyle.body_bold(), 0, MealTile.SIZE.x + 30)
	_meal_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_meal_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status = UIStyle.label(self, "", 14, UIStyle.CREAM_DIM, UIStyle.body_heavy(), 3)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buy = PlaqueButton.new()
	_buy.text = "BUY"
	_buy.color = UIStyle.EARTH
	_buy.pressed.connect(_buy_selected)
	add_child(_buy)
	_next = PlaqueButton.new()
	_next.text = "NEXT"
	_next.key_text = "Enter"
	_next.pressed.connect(close)
	add_child(_next)
	_hint = UIStyle.label(self, _hint_text(), UIStyle.hint_size(), UIStyle.CREAM_DIM, UIStyle.body_bold(), 4)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pack = PlaqueButton.new()
	_pack.key_text = KeyBindings.label(KEY_R)
	_pack.color = UIStyle.EARTH
	_pack.pressed.connect(open_pack)
	add_child(_pack)
	_sharpen = PlaqueButton.new()
	_sharpen.key_text = KeyBindings.label(KEY_S)
	_sharpen.color = UIStyle.EARTH
	_sharpen.pressed.connect(open_sharpen)
	add_child(_sharpen)
	_choice = DuplicateChoice.new()
	add_child(_choice)
	_picker = PackPicker.new()
	add_child(_picker)
	_refresh()
	_layout()


func _layout() -> void:
	if _title == null or not is_instance_valid(_title):
		return
	var w := size.x
	var h := size.y
	var n := stock.cards.size()
	var row_w := n * CardView.COMPACT_SIZE.x + n * CARD_GAP + MealTile.SIZE.x
	var frame_w := minf(maxf(row_w + SIDE_W + 90, 760), w - 24)
	var frame_h := 560.0
	_frame = Rect2(Vector2((w - frame_w) * 0.5, (h - frame_h) * 0.5 - 10), Vector2(frame_w, frame_h))
	_title.size = Vector2(frame_w, 40)
	_title.position = _frame.position + Vector2(0, 24)
	portrait.position = _frame.position + Vector2(22, 8)
	_sub.size = Vector2(frame_w, 24)
	_sub.position = _frame.position + Vector2(0, 64)
	var x := _frame.position.x + 30
	var y := _frame.position.y + 150
	var cs := CardView.COMPACT_SIZE
	for i in n:
		_views[i].home = Vector2(x, y)
		_sale_tags[i].size = Vector2(cs.x, 20)
		_sale_tags[i].position = Vector2(x, y - 26)
		_prices[i].size = Vector2(cs.x, 22)
		_prices[i].position = Vector2(x, y + cs.y + 8)
		# A clear gap between neighbours' notes: side by side at full
		# width they ran together into one line.
		_notes[i].size = Vector2(cs.x + CARD_GAP - NOTE_GAP, NOTE_H)
		_notes[i].position = Vector2(x - (CARD_GAP - NOTE_GAP) * 0.5, y + cs.y + 32)
		x += cs.x + CARD_GAP
	_meal.home = Vector2(x + 4, y + (cs.y - MealTile.SIZE.y) * 0.5 + 10)
	_meal_note.size = Vector2(MealTile.SIZE.x + 20, NOTE_H + 16)
	_meal_note.position = Vector2(x - 6, y + cs.y + 32)
	_refresh_detail()
	_status.size = Vector2(frame_w, 20)
	_status.position = Vector2(_frame.position.x, _frame.end.y - 92)
	var gap := 16.0
	var total := _buy.size.x + gap + _next.size.x
	_buy.position = Vector2(_frame.get_center().x - total * 0.5, _frame.end.y - 62)
	_next.position = Vector2(_buy.position.x + _buy.size.x + gap, _frame.end.y - 62)
	_hint.size = Vector2(frame_w, 20)
	_hint.position = Vector2(_frame.position.x, _frame.end.y + 12)
	_pack.position = Vector2(_frame.position.x + 28, _frame.end.y - 62)
	_sharpen.position = Vector2(_frame.end.x - 28 - _sharpen.size.x, _frame.end.y - 62)
	queue_redraw()


func _refresh() -> void:
	_sub.text = "Prue: \"%s\" You have %d Supplies; buy what you like, then Next." % [prue_line, expedition.deck.supplies]
	for i in stock.cards.size():
		var card := stock.cards[i]
		var why := stock.why_not_card(expedition.deck, i)
		_views[i].modulate = Color(1, 1, 1, 0.35) if stock.sold[i] else (Color.WHITE if why == "" else Color(0.7, 0.66, 0.62))
		_views[i].selected = i == _selected
		_sale_tags[i].visible = stock.is_on_sale(i) and not stock.sold[i]
		if stock.sold[i]:
			_prices[i].text = "SOLD"
		elif stock.is_on_sale(i):
			_prices[i].text = "%d  (was %d)" % [stock.price_at(i), TraderStock.price_of(card)]
		else:
			_prices[i].text = "%d SUPPLIES" % stock.price_at(i)
		_prices[i].add_theme_color_override("font_color", UIStyle.CREAM_DIM if stock.sold[i] else (UIStyle.GOLD if why == "" else Color("ff9a7a")))
		_notes[i].text = "" if stock.sold[i] else expedition.deck.add_preview(card)
	var meal_why := stock.why_not_meal(expedition)
	_meal.price = TraderStock.MEAL_PRICE
	_meal.eaten = stock.meal_eaten
	_meal.selected = _selected == MEAL
	_meal.modulate = Color(1, 1, 1, 0.35) if stock.meal_eaten else (Color.WHITE if meal_why == "" else Color(0.7, 0.66, 0.62))
	_meal_note.text = "Eaten." if stock.meal_eaten else "+%d Grip, +%d Stamina (you have %d and %d)." % [TraderStock.MEAL_GRIP, TraderStock.MEAL_STAMINA, expedition.grip, expedition.stamina]
	_refresh_detail()
	queue_redraw()
	if stock.card_removed:
		_pack.text = "PACK LIGHTENED"
	else:
		_pack.text = "LIGHTEN PACK  %d" % TraderStock.remove_price(expedition)
	_pack.modulate = Color(1, 1, 1, 0.5) if stock.why_not_remove(expedition) != "" else Color.WHITE
	if stock.card_sharpened:
		_sharpen.text = "CARD SHARPENED"
	else:
		_sharpen.text = "SHARPEN A CARD  %d" % TraderStock.SHARPEN_PRICE
	_sharpen.modulate = Color(1, 1, 1, 0.5) if stock.why_not_sharpen(expedition) != "" else Color.WHITE
	var why := _why_selected()
	_buy.visible = _selected >= 0 and why == ""
	if _selected < 0:
		_set_status("Pick something to buy, or Next to move on.", UIStyle.CREAM_DIM)
	elif why != "":
		_set_status(why, Color("ff9a7a"))
	else:
		_set_status("Buy %s for %d Supplies?" % [_item_name(_selected), _item_price(_selected)], UIStyle.GOLD)
	_layout()


## The hovered card, else the picked one, full size on the right.
func _refresh_detail() -> void:
	if _detail == null:
		return
	var i := _hovered if _hovered >= 0 else (_selected if _selected >= 0 and _selected < stock.cards.size() else -1)
	# Nothing picked yet: show the card on sale, so the box is never empty.
	if i < 0 and stock.sale_index >= 0 and stock.sale_index < stock.cards.size() and not stock.sold[stock.sale_index]:
		i = stock.sale_index
	_detail.visible = i >= 0
	if i >= 0:
		_detail.setup(stock.cards[i], CardView.Layout.FULL, 0)
		_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_detail.home = Vector2(_frame.end.x - SIDE_W - 14 + (SIDE_W - CardView.FULL_SIZE.x) * 0.5, _frame.position.y + 124)


func _set_status(text: String, col: Color) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", col)


func _item_name(i: int) -> String:
	return "the hot meal" if i == MEAL else stock.cards[i].display_name


func _item_price(i: int) -> int:
	return TraderStock.MEAL_PRICE if i == MEAL else stock.price_at(i)


func _why_selected() -> String:
	if _selected == MEAL:
		return stock.why_not_meal(expedition)
	if _selected >= 0:
		return stock.why_not_card(expedition.deck, _selected)
	return ""


func _draw() -> void:
	# The act's painted backdrop behind the panel, when one is saved
	# (ScreenArt); otherwise the map shows through, dimmed.
	var backdrop := ScreenArt.act_backdrop(expedition.current_act()) if expedition != null else null
	if backdrop != null:
		ScreenArt.draw_backdrop(self, backdrop, Rect2(Vector2.ZERO, size), 1.0, 0.45)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.03, 0.03, 0.72))
	if _frame.size == Vector2.ZERO:
		return
	UIStyle.draw_panel(self, _frame, 14, UIStyle.CHARCOAL)
	_draw_stall_backdrop()
	var dy := _frame.position.y + 100
	draw_line(Vector2(_frame.position.x + 60, dy), Vector2(_frame.end.x - 60, dy), Color(UIStyle.EDGE, 0.8), 1.0)
	# Sale ribbon over the card that's on sale.
	for i in _sale_tags.size():
		if _sale_tags[i].visible:
			var r := Rect2(_sale_tags[i].position + Vector2(-6, -2), _sale_tags[i].size + Vector2(12, 4))
			UIStyle.draw_ribbon(self, r.grow(2), UIStyle.INK, 8)
			UIStyle.draw_ribbon(self, r, UIStyle.BAD, 8)
	# The full-size view's place on the right.
	var side := Rect2(Vector2(_frame.end.x - SIDE_W - 14, _frame.position.y + 112), Vector2(SIDE_W, 276))
	draw_style_box(UIStyle.box(Color(0, 0, 0, 0.18), 8, Color(UIStyle.EDGE, 0.5), 1), side)
	if _detail == null or not _detail.visible:
		UIStyle.draw_text_centered(self, UIStyle.body_bold(), side.get_center(), "Hover a card to see it", 13, UIStyle.CREAM_DIM, 0)


## The trader's stall, painted faintly behind everything so the screen has
## a place and a mood. Kept dim so card text and prices stay easy to read.
func _draw_stall_backdrop() -> void:
	var tex := CardArt.image_for(&"trader_stall")
	if tex == null:
		return
	var r := _frame.grow(-7)
	var ts := tex.get_size()
	var k := maxf(r.size.x / ts.x, r.size.y / ts.y)
	var src_size := r.size / k
	var src := Rect2(Vector2((ts.x - src_size.x) * 0.5, (ts.y - src_size.y) * 0.45), src_size)
	draw_texture_rect_region(tex, r, src, Color(1, 1, 1, 0.2))
	# Fade the edges back into the charcoal so the painting has no hard border.
	var fade := Color(UIStyle.CHARCOAL, 1.0)
	UIStyle.draw_vgradient(self, Rect2(r.position, Vector2(r.size.x, 40)), fade, Color(fade, 0.0))
	UIStyle.draw_vgradient(self, Rect2(Vector2(r.position.x, r.end.y - 40), Vector2(r.size.x, 40)), Color(fade, 0.0), fade)


# ---- Buying -------------------------------------------------------------------------

func _click(i: int) -> void:
	if _selected == i:
		_buy_selected()
	else:
		_select(i)


## Prue says a line for [param moment] (LoreText.PRUE_LINES); the
## VoiceDirector listens for [signal prue_spoke].
func say(moment: StringName) -> void:
	_talk += 1
	prue_line = LoreText.prue_line(moment, _talk)
	prue_spoke.emit(moment, posmod(_talk, (LoreText.PRUE_LINES.get(moment, [""]) as Array).size()), prue_line)


func _select(i: int) -> void:
	_selected = i
	_stepped = false
	if i >= 0 and i == stock.sale_index and not _sale_said and not stock.sold[i]:
		_sale_said = true
		say(&"sale")
	_refresh()


## ← →: step through the six cards and the meal, selecting each.
func _cycle(step: int) -> void:
	var order: Array[int] = []
	for i in stock.cards.size():
		order.append(i)
	order.append(MEAL)
	var at := order.find(_selected)
	at = (0 if step > 0 else order.size() - 1) if at < 0 else posmod(at + step, order.size())
	_select(order[at])
	_stepped = true
	MenuSounds.play(&"hover")


func _hint_text() -> String:
	if InputMode.using_pad():
		return "← → choose  ·  %s buy  ·  %s clear  ·  %s with nothing picked: next  ·  %s lighten your pack  ·  %s sharpen a card  ·  %s view your deck" % [InputMode.pad_name("accept"), InputMode.pad_name("back"), InputMode.pad_name("accept"), InputMode.pad_name("x"), InputMode.pad_name("lt"), InputMode.pad_name("y")]
	return "1-%d or ← → choose  ·  same key again buys  ·  %s lighten your pack  ·  %s sharpen a card  ·  Enter next  ·  %s view your deck" % [stock.cards.size() + 1, KeyBindings.label(KEY_R), KeyBindings.label(KEY_S), KeyBindings.label(KEY_D)]


func on_input_device_changed() -> void:
	if _hint != null and stock != null:
		_hint.text = _hint_text()


func _buy_selected() -> void:
	if _selected < 0 or choice_open():
		return
	var i := _selected
	var merge := false
	var merged_into := ""
	if i != MEAL and stock.why_not_card(expedition.deck, i) == "" and expedition.deck.can_merge(stock.cards[i]):
		_choice.ask(expedition.deck, stock.cards[i])
		var answer: int = await _choice.answered
		if answer == DuplicateChoice.BACK or not _open:
			return
		merge = answer == DuplicateChoice.MERGE
		if merge:
			merged_into = CardUpgrades.upgraded(expedition.deck.merge_target(stock.cards[i])).display_name
	var why := stock.buy_meal(expedition) if i == MEAL else stock.buy_card(expedition.deck, i, merge)
	if why != "":
		if "Supplies" in why:
			say(&"broke")
			_refresh()
		_set_status(why, Color("ff9a7a"))
		return
	say(&"meal" if i == MEAL else &"buy")
	if i == MEAL:
		_meal.flash()
	else:
		_views[i].flash()
	_selected = -1
	_refresh()
	if merge:
		_set_status("Merged into %s. %d Supplies left." % [merged_into, expedition.deck.supplies], UIStyle.GOLD)
	else:
		_set_status("Bought %s. %d Supplies left." % [_item_name(i) if i != MEAL else "a hot meal", expedition.deck.supplies], UIStyle.GOLD)


## True while the merge-or-keep-both choice or the pack picker is up.
func choice_open() -> bool:
	return (_choice != null and _choice.is_open()) or pack_open()


func pack_open() -> bool:
	return _picker != null and _picker.is_open()


## The pack picker (tests and captures drive it).
func pack_picker() -> PackPicker:
	return _picker


## Lighten your pack: pick a card for Prue to take (one per visit).
func open_pack() -> void:
	if not _open or choice_open():
		return
	var why := stock.why_not_remove(expedition)
	if why != "":
		if "Supplies" in why:
			say(&"broke")
			_refresh()
		_set_status(why, Color("ff9a7a"))
		return
	# The picker has its own key hint; the stall's hint would print under it.
	_hint.visible = false
	_picker.open(expedition, stock)
	var card: CardDefinition = await _picker.picked
	_hint.visible = true
	if card == null or not _open:
		return
	var err := stock.remove_card(expedition, card)
	if err != "":
		_set_status(err, Color("ff9a7a"))
		return
	say(&"buy")
	_selected = -1
	_refresh()
	_set_status("Prue took %s. %d Supplies left." % [card.display_name, expedition.deck.supplies], UIStyle.GOLD)


## Sharpen a card: pick one for Prue to turn into its "+" version (one per
## visit).
func open_sharpen() -> void:
	if not _open or choice_open():
		return
	var why := stock.why_not_sharpen(expedition)
	if why != "":
		if "Supplies" in why:
			say(&"broke")
			_refresh()
		_set_status(why, Color("ff9a7a"))
		return
	_hint.visible = false
	_picker.open(expedition, stock, PackPicker.Mode.SHARPEN)
	var card: CardDefinition = await _picker.picked
	_hint.visible = true
	if card == null or not _open:
		return
	var err := stock.sharpen_card(expedition, card)
	if err != "":
		_set_status(err, Color("ff9a7a"))
		return
	say(&"sharpen")
	_selected = -1
	_refresh()
	_set_status("Prue sharpened %s into %s. %d Supplies left." % [card.display_name, CardUpgrades.upgraded(card).display_name, expedition.deck.supplies], UIStyle.GOLD)


## The merge-or-keep-both panel (tests and captures answer it by key).
func duplicate_choice() -> DuplicateChoice:
	return _choice


func _input(event: InputEvent) -> void:
	if not _open or choice_open():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode
		if k >= KEY_1 and k <= KEY_9:
			var i: int = k - KEY_1
			if i < stock.cards.size():
				_click(i)
			elif i == stock.cards.size():
				_click(MEAL)
		elif k == KEY_LEFT or k == KEY_RIGHT:
			_cycle(-1 if k == KEY_LEFT else 1)
		elif k == KEY_ENTER or k == KEY_KP_ENTER:
			# After ← →, Enter buys what they stepped to; a pick made by
			# number or click keeps Enter as "leave", as before.
			if _selected >= 0 and _stepped:
				_buy_selected()
			else:
				close()
		elif k == KEY_ESCAPE:
			if _selected < 0:
				return  # nothing to clear: Esc opens the pause menu
			_select(-1)
		elif k == KEY_D:
			deck_requested.emit()
		elif k == KEY_R or k == KEY_SPACE:  # Space: the controller's X
			open_pack()
		elif k == KEY_S:  # S: the controller's LT too
			open_sharpen()
		get_viewport().set_input_as_handled()


## The hot meal: a steaming pot on a stone plinth.
class MealTile:
	extends ChoiceTile

	const SIZE := Vector2(150, 200)
	var price: int = 0:
		set(v):
			price = v
			queue_redraw()
	var eaten: bool = false:
		set(v):
			eaten = v
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = SIZE
		size = SIZE

	func _draw() -> void:
		var c := Vector2(SIZE.x * 0.5, 78)
		var glow := _selection_pulse() if selected else (0.6 if _hovered else 0.0)
		draw_circle(c + Vector2(0, 6), 60, Color(0, 0, 0, 0.4))
		draw_circle(c, 58, UIStyle.INK)
		draw_circle(c, 54, UIStyle.EARTH)
		draw_circle(c + Vector2(0, -3), 49, UIStyle.EARTH.lightened(0.08))
		if glow > 0.0:
			draw_arc(c, 64, 0, TAU, 48, Color(UIStyle.GOLD, 0.35 + 0.5 * glow), 3.0, true)
		# Pot and steam.
		draw_colored_polygon(PackedVector2Array([c + Vector2(-26, -6), c + Vector2(26, -6), c + Vector2(20, 22), c + Vector2(-20, 22)]), UIStyle.INK)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-23, -4), c + Vector2(23, -4), c + Vector2(18, 19), c + Vector2(-18, 19)]), UIStyle.CHARCOAL_3)
		draw_rect(Rect2(c + Vector2(-28, -10), Vector2(56, 6)), UIStyle.SANDSTONE.darkened(0.3))
		for k in 3:
			var x := -12.0 + k * 12.0
			draw_polyline(PackedVector2Array([c + Vector2(x, -14), c + Vector2(x + 4, -22), c + Vector2(x - 2, -30), c + Vector2(x + 3, -38)]), Color(UIStyle.CREAM, 0.7), 2.0, true)
		if flash_amount > 0.0:
			draw_circle(c, 54, Color(1, 0.95, 0.8, 0.35 * flash_amount))
		UIStyle.draw_text_centered(self, UIStyle.display_font(800), Vector2(SIZE.x * 0.5, 150), LoreText.MEAL_TITLE, 15, UIStyle.CREAM, 4)
		UIStyle.draw_text_centered(self, UIStyle.display_font(900), Vector2(SIZE.x * 0.5, 172), "EATEN" if eaten else "%d SUPPLIES" % price, 13, UIStyle.GOLD, 4)
		if key_text != "":
			var kw := UIStyle.keycap_width(key_text)
			UIStyle.draw_keycap(self, Rect2(Vector2(SIZE.x * 0.5 - kw * 0.5, SIZE.y - 18), Vector2(kw, 22)), key_text)
