class_name RewardScreen
extends Control
## The reward after a section (decision 31): pick one of three cards, or
## take Supplies instead. The section's score sets the tier (decision 17),
## shown on the banner.
##
## HOOK FOR THE RUN FLOW (map → encounter → reward → map):
##   var screen := RewardScreen.new()
##   some_canvas_layer.add_child(screen)
##   screen.show_rewards(deck, encounter_result, seed)
##   var choice: Dictionary = await screen.finished
## The screen applies the choice to the deck itself, then emits
## [signal finished] with {"card": CardDefinition or null, "supplies": int,
## "place": PlayerDeck.Place, "text": String} and hides. A failed section
## (or nothing to offer) emits finished at once with card null and 0
## supplies. [signal deck_requested] asks the owner to open the DeckEditor.
##
## Controls: 1 2 3 pick a card, 4 the Supplies, or ← → (D-pad on a
## controller) step through them; the same key again, Enter or
## the Next plaque takes it and moves on; Esc clears; D asks for the deck
## editor. Everything also works by mouse (click to pick, click again or
## Next to take). Next with nothing picked asks you to pick first.

signal finished(choice: Dictionary)
signal deck_requested

const CARD_GAP := 26.0
const NOTE_H := 46.0

var deck: PlayerDeck
var offer: RewardOffer
var pool: CardPool

var _views: Array[CardView] = []
var _notes: Array[Label] = []
var _cache: SupplyCache
var _cache_note: Label
var _confirm: PlaqueButton
var _title: Label
var _sub: Label
var _hint: Label
var _taking: Label
## The result the offer came from (for the target line), if known.
var _result: EncounterResult
var _selected: int = -1  # 0..2 cards, 3 supplies
var _done: bool = false
var _frame: Rect2
## Merge or keep both, when the picked card is one you already have.
var _choice: DuplicateChoice
## The big title and the line under it ("" = the usual words). Set before
## show_rewards (Stage 5: a technical climb's rare pick, a won bet).
var heading: String = ""
var subheading: String = ""


func _ready() -> void:
	add_to_group(&"input_device_listeners")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	resized.connect(_layout)


## Shows the offer for [param result]. [param p_pool] defaults to every card
## in the game.
func show_rewards(p_deck: PlayerDeck, result: EncounterResult, seed: int, p_pool: CardPool = null, pity: int = 0, rare_pick: bool = false) -> void:
	deck = p_deck
	pool = p_pool if p_pool != null else CardPool.load_all()
	_result = result
	show_offer(RewardGenerator.make_offer(deck, result, pool, seed, pity, rare_pick))


## Shows a ready-made offer (tests, shops later).
func show_offer(p_offer: RewardOffer) -> void:
	offer = p_offer
	_done = false
	_selected = -1
	if offer.is_empty():
		_finish({"card": null, "supplies": 0, "place": PlayerDeck.Place.NOT_OWNED, "text": ""})
		return
	_build()
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	for i in _views.size():
		var v := _views[i]
		var target := v.home
		v.home = target + Vector2(0, 60)
		v.modulate.a = 0.0
		var t := create_tween().set_parallel()
		t.tween_property(v, "home", target, 0.4).set_delay(0.08 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(v, "modulate:a", 1.0, 0.25).set_delay(0.08 * i)


func is_open() -> bool:
	return visible and not _done


## Updates the "where it goes" line under each card (after the deck changed).
func refresh_notes() -> void:
	for i in _notes.size():
		_notes[i].text = deck.add_preview(offer.cards[i]) if deck else ""


## Which option is selected: 0-2 cards, 3 supplies, -1 none (captures).
func selected_index() -> int:
	return _selected


# ---- Build ------------------------------------------------------------------

func _build() -> void:
	for child in get_children():
		child.queue_free()
	_views.clear()
	_notes.clear()
	_title = UIStyle.label(self, heading if heading != "" else "SECTION COMPLETE", 30, UIStyle.CREAM, UIStyle.display_font(900), 6)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub = UIStyle.label(self, "", 17, UIStyle.CREAM_DIM, UIStyle.body_bold(), 4)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.text = subheading if subheading != "" else "Choose one card for your deck, or take Supplies to spend at a trader."
	for i in offer.cards.size():
		var v := CardView.new()
		v.show_chalk = true
		v.setup(offer.cards[i], CardView.Layout.FULL, i, str(i + 1))
		v.lift_height = 18.0
		v.hover_changed.connect(func(_view: CardView, _on: bool) -> void: queue_redraw())
		v.pressed.connect(func(_view: CardView) -> void: _click(i))
		add_child(v)
		_views.append(v)
		var note := UIStyle.label(self, deck.add_preview(offer.cards[i]) if deck else "", 13, UIStyle.CREAM, UIStyle.body_bold(), 0, CardView.FULL_SIZE.x + 16)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_notes.append(note)
	_cache = SupplyCache.new()
	_cache.amount = offer.supplies
	_cache.key_text = str(offer.cards.size() + 1)
	_cache.pressed.connect(func(_t: ChoiceTile) -> void: _click(3))
	_cache.hover_changed.connect(func(_t: ChoiceTile, _on: bool) -> void: queue_redraw())
	add_child(_cache)
	# Where Supplies go: traders on the map.
	_cache_note = UIStyle.label(self, "Spend them at a trader on the mountain.", 13, UIStyle.CREAM_DIM, UIStyle.body_bold(), 0, SupplyCache.SIZE.x + 30)
	_cache_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cache_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cache_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confirm = PlaqueButton.new()
	_confirm.text = "NEXT"
	_confirm.key_text = "Enter"
	_taking = UIStyle.label(self, "Pick a card or the Supplies, then Next.", 14, UIStyle.CREAM_DIM, UIStyle.body_heavy(), 3)
	_taking.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_taking.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confirm.pressed.connect(_confirm_selected)
	add_child(_confirm)
	_hint = UIStyle.label(self, _hint_text(), UIStyle.hint_size(), UIStyle.CREAM_DIM, UIStyle.body_bold(), 4)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_choice = DuplicateChoice.new()
	add_child(_choice)
	_layout()


func _layout() -> void:
	if _title == null:
		return
	var w := size.x
	var h := size.y
	var n := offer.cards.size()
	var row_w := n * CardView.FULL_SIZE.x + n * CARD_GAP + SupplyCache.SIZE.x
	var frame_w := maxf(row_w + 80, 760)
	var frame_h := 566.0
	_frame = Rect2(Vector2((w - frame_w) * 0.5, (h - frame_h) * 0.5 - 10), Vector2(frame_w, frame_h))
	_title.size = Vector2(frame_w, 40)
	_title.position = _frame.position + Vector2(0, 40)
	_sub.size = Vector2(frame_w, 24)
	_sub.position = _frame.position + Vector2(0, 80)
	var x := _frame.position.x + (frame_w - row_w) * 0.5
	var y := _frame.position.y + 152
	for i in n:
		_views[i].home = Vector2(x, y)
		_notes[i].size = Vector2(CardView.FULL_SIZE.x + 16, NOTE_H)
		_notes[i].position = Vector2(x - 8, y + CardView.FULL_SIZE.y + 10)
		x += CardView.FULL_SIZE.x + CARD_GAP
	_cache.home = Vector2(x, y + (CardView.FULL_SIZE.y - SupplyCache.SIZE.y) * 0.5)
	_cache_note.size = Vector2(SupplyCache.SIZE.x + 30, NOTE_H)
	_cache_note.position = Vector2(x - 15, y + CardView.FULL_SIZE.y + 10)
	_confirm.position = Vector2(_frame.get_center().x - _confirm.size.x * 0.5, _frame.end.y - 58)
	_taking.size = Vector2(frame_w, 20)
	_taking.position = Vector2(_frame.position.x, _frame.end.y - 84)
	_hint.size = Vector2(frame_w, 20)
	_hint.position = Vector2(_frame.position.x, _frame.end.y + 12)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.03, 0.03, 0.72))
	if _frame.size == Vector2.ZERO:
		return
	UIStyle.draw_panel(self, _frame, 14, UIStyle.CHARCOAL)
	# Tier banner across the top edge.
	var banner := Rect2(Vector2(_frame.get_center().x - 190, _frame.position.y - 16), Vector2(380, 40))
	var col := UIStyle.BURNT
	match offer.tier:
		RewardOffer.Tier.STRONG:
			col = UIStyle.SANDSTONE.darkened(0.1)
		RewardOffer.Tier.OUTSTANDING:
			col = UIStyle.GOLD.darkened(0.25)
	UIStyle.draw_ribbon(self, banner.grow(2), UIStyle.INK, 14)
	UIStyle.draw_ribbon(self, banner, col, 13)
	var text := "%s  ·  %s points" % [offer.tier_name().to_upper(), UIStyle.thousands(offer.score_gained)]
	if _result != null and _result.target_points > 0:
		var how := "TARGET BEATEN" if _result.target_ratio() >= RewardGenerator.OUTSTANDING_TARGET_RATIO else ("TARGET MET" if _result.target_met else "TARGET MISSED")
		text = "%s  ·  %s / %s" % [how, UIStyle.thousands(_result.target_score), UIStyle.thousands(_result.target_points)]
	UIStyle.draw_text_centered(self, UIStyle.display_font(800), banner.get_center() + Vector2(0, -1), text, 15, UIStyle.CREAM, 4)
	# Tier pips: the better the climb, the rarer the cards.
	for i in 3:
		var p := banner.get_center() + Vector2(-24 + i * 24, 30)
		UIStyle.draw_diamond(self, p, 6.0, UIStyle.INK)
		UIStyle.draw_diamond(self, p, 4.5, UIStyle.GOLD if i <= offer.tier else UIStyle.CHARCOAL_3)
	# Divider above the cards.
	var dy := _frame.position.y + 118
	draw_line(Vector2(_frame.position.x + 60, dy), Vector2(_frame.end.x - 60, dy), Color(UIStyle.EDGE, 0.8), 1.0)
	# "or" between the last card and the cache.
	if not _views.is_empty():
		var last := _views[_views.size() - 1]
		var ox := (last.home.x + CardView.FULL_SIZE.x + _cache.home.x) * 0.5
		UIStyle.draw_text_centered(self, UIStyle.display_font(700), Vector2(ox, _cache.home.y + SupplyCache.SIZE.y * 0.5 - 6), "or", 16, UIStyle.CREAM_DIM, 3)


# ---- Choosing -------------------------------------------------------------------

func _click(i: int) -> void:
	if _done:
		return
	if _selected == i:
		_confirm_selected()
	else:
		_select(i)


func _select(i: int) -> void:
	_selected = i
	for k in _views.size():
		_views[k].selected = k == i
	_cache.selected = i == 3
	if i < 0:
		_taking.text = "Pick a card or the Supplies, then Next."
		_taking.add_theme_color_override("font_color", UIStyle.CREAM_DIM)
	else:
		_taking.text = "You take: %s" % ("%d Supplies" % offer.supplies if i == 3 else offer.cards[i].display_name)
		_taking.add_theme_color_override("font_color", UIStyle.GOLD)
	queue_redraw()


func _confirm_selected() -> void:
	if _done or (_choice != null and _choice.is_open()):
		return
	if _selected < 0:
		_taking.text = "Pick a card or the Supplies first (click it, or press 1-%d)." % (offer.cards.size() + 1)
		_taking.add_theme_color_override("font_color", Color("ff9a7a"))
		return
	var card: CardDefinition = null if _selected == 3 else offer.cards[_selected]
	var merge := false
	if card != null and deck != null and deck.can_merge(card):
		_choice.ask(deck, card)
		var answer: int = await _choice.answered
		if answer == DuplicateChoice.BACK or _done:
			return
		merge = answer == DuplicateChoice.MERGE
	_done = true
	var merged_into := CardUpgrades.upgraded(deck.merge_target(card)).display_name if merge else ""
	var place := RewardGenerator.apply_choice(deck, offer, card, merge) if deck != null else PlayerDeck.Place.NOT_OWNED
	var text := ""
	if card == null:
		text = "+%d Supplies (%d in your pack)." % [offer.supplies, deck.supplies if deck else offer.supplies]
	elif merge:
		text = "Merged into %s." % merged_into
	else:
		match place:
			PlayerDeck.Place.BUILD:
				text = "%s joined your build." % card.display_name
			PlayerDeck.Place.HAND:
				text = "%s is in your hand." % card.display_name
			_:
				text = "%s is on your bench. Press D to swap it in." % card.display_name
	# The pick rises and fades; the others drop away.
	var t := create_tween().set_parallel()
	for k in _views.size():
		var v := _views[k]
		if k == _selected:
			v.flash()
			t.tween_property(v, "home", v.home + Vector2(0, -40), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		else:
			t.tween_property(v, "modulate:a", 0.0, 0.25)
	if _selected == 3:
		_cache.flash()
	t.chain().tween_property(self, "modulate:a", 0.0, 0.25)
	await t.finished
	_finish({"card": card, "supplies": offer.supplies if card == null else 0, "place": place, "text": text})


func _finish(choice: Dictionary) -> void:
	_done = true
	visible = false
	finished.emit(choice)


func _input(event: InputEvent) -> void:
	if not is_open() or (_choice != null and _choice.is_open()):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var n := offer.cards.size()
		var k: int = event.keycode
		if k >= KEY_1 and k <= KEY_4:
			var i: int = k - KEY_1
			if i < n:
				_click(i)
			elif i == n:
				_click(3)
		elif k == KEY_LEFT or k == KEY_RIGHT:
			_cycle(-1 if k == KEY_LEFT else 1)
		elif k == KEY_ENTER or k == KEY_KP_ENTER:
			_confirm_selected()
		elif k == KEY_ESCAPE:
			if _selected < 0:
				return  # nothing to clear: Esc opens the pause menu
			_select(-1)
		elif k == KEY_D:
			deck_requested.emit()
		get_viewport().set_input_as_handled()


## ← →: step through the cards and the Supplies (3), selecting each.
func _cycle(step: int) -> void:
	if _done:
		return
	var order: Array[int] = []
	for i in offer.cards.size():
		order.append(i)
	order.append(3)
	var at := order.find(_selected)
	at = (0 if step > 0 else order.size() - 1) if at < 0 else posmod(at + step, order.size())
	_select(order[at])
	MenuSounds.play(&"hover")


func _hint_text() -> String:
	if InputMode.using_pad():
		return "← → choose  ·  %s take it  ·  %s view your deck" % [InputMode.pad_name("accept"), InputMode.pad_name("y")]
	return "1-%d or ← → choose  ·  Enter next  ·  D view your deck" % (offer.cards.size() + 1)


func on_input_device_changed() -> void:
	if _hint != null and offer != null:
		_hint.text = _hint_text()


## True while the merge-or-keep-both choice is up (tests, the pause menu).
func choice_open() -> bool:
	return _choice != null and _choice.is_open()


## The merge-or-keep-both panel (tests and captures answer it by key).
func duplicate_choice() -> DuplicateChoice:
	return _choice


## Debug / captures: select an option as if clicked once.
func debug_select(i: int) -> void:
	_select(i)


## The Supplies option: a stack of crates on a stone plinth.
class SupplyCache:
	extends ChoiceTile

	const SIZE := Vector2(150, 200)
	var amount: int = 0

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
		# Crates.
		_crate(Rect2(c + Vector2(-34, 2), Vector2(34, 26)))
		_crate(Rect2(c + Vector2(2, 2), Vector2(34, 26)))
		_crate(Rect2(c + Vector2(-17, -26), Vector2(34, 26)))
		# Rope loop on top.
		draw_arc(c + Vector2(0, -32), 9, PI, TAU, 12, UIStyle.GOLD.darkened(0.2), 3.0, true)
		if flash_amount > 0.0:
			draw_circle(c, 54, Color(1, 0.95, 0.8, 0.35 * flash_amount))
		var f := UIStyle.display_font(900)
		UIStyle.draw_text_centered(self, f, Vector2(SIZE.x * 0.5, 150), "%d" % amount, 24, UIStyle.GOLD, 5)
		UIStyle.draw_text_centered(self, UIStyle.display_font(800), Vector2(SIZE.x * 0.5, 172), "SUPPLIES", 13, UIStyle.CREAM, 4)
		if key_text != "":
			var kw := UIStyle.keycap_width(key_text)
			UIStyle.draw_keycap(self, Rect2(Vector2(SIZE.x * 0.5 - kw * 0.5, SIZE.y - 18), Vector2(kw, 22)), key_text)

	func _crate(r: Rect2) -> void:
		draw_rect(r.grow(2), UIStyle.INK)
		draw_rect(r, UIStyle.SANDSTONE.darkened(0.2))
		draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, 5)), UIStyle.SANDSTONE_LIGHT.darkened(0.1))
		draw_line(r.position + Vector2(3, 3), r.end - Vector2(3, 3), UIStyle.EARTH_DEEP, 2.0)
		draw_line(Vector2(r.end.x - 3, r.position.y + 3), Vector2(r.position.x + 3, r.end.y - 3), UIStyle.EARTH_DEEP, 2.0)
