class_name EventScreen
extends Control
## A map event (the "?" stop, see "Map events" in DESIGN_DECISIONS.md): a
## picture, a short story and two or three choices, each showing what it
## does (a gamble shows both sides and its chance). Pick one, confirm it,
## read what happened, then Next goes back to the mountain.
##
##   var screen := EventScreen.new()
##   some_canvas_layer.add_child(screen)
##   screen.open(expedition, expedition.event_visit(node, pool), act_definition)
##   await screen.finished
##
## Controls: 1-3 or ↑ ↓ (← → too; the D-pad on a controller) pick a
## choice, the same key again (or Enter / A, or the Choose plaque) takes it;
## Esc (B) clears the pick; Enter or Next leaves once chosen; D (Y) asks for
## the deck editor. Everything also works by mouse (click to pick, click
## again to take it).

signal finished
signal deck_requested
## A choice was taken (index, and the visit's result).
signal chosen(index: int, result: Dictionary)

const FRAME := Vector2(1000, 590)
const ART := Vector2(300, 300)
const RIGHT_X := 360.0
const ROW_GAP := 10.0

var expedition: ExpeditionState
var visit: MapEventVisit
var act: ActDefinition

var _rows: Array[EventChoiceRow] = []
var _art: EventArt
## Who this event is about (Dez, Hennie, Gerald, Kasia or June's crest).
var portrait: LorePortrait
var _kicker: Label
var _title: Label
## The met character's greeting under the story ("" if none).
var greeting: String = ""
var _story: Label
var _result: Label
## What changed, one line each; they stamp in one after another.
var _lines: Array[Label] = []
## The card a hovered or picked choice would give (shown over the picture),
## in a holder that flips it in when it changes.
var _card: CardView
## A v0.3 run's card (the pitch deck's own look), in the same holder.
var _pcard: PitchCardView
var _card_holder: Control
var _shown_card: StringName = &""
var _hovered: int = -1
var _status: Label
var _hint: Label
var _choose: PlaqueButton
var _next: PlaqueButton
var _selected: int = -1
var _frame: Rect2
var _open: bool = false
## Map and event screen feel pass (27 Dec 2026). The panel rises into place
## as the screen opens (0..1) ...
var _rise: float = 1.0:
	set(v):
		_rise = v
		_layout()
## ... the frame grows or shrinks smoothly to the result's height (-1 =
## its own height) ...
var _frame_h: float = -1.0:
	set(v):
		_frame_h = v
		_layout()
## ... and between taking a choice and the result, the picked row stays a
## beat while the others slide away.
var _taking: bool = false
## A gamble's "PAID OFF" / "WENT WRONG" stamp over the picture.
var _stamp: EventStamp
var _seq: Tween
var _fade_tw: Tween
const REVEAL_DELAY := 0.34
const LINE_GAP := 0.17


func _ready() -> void:
	add_to_group(&"input_device_listeners")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	resized.connect(_layout)


func open(p_expedition: ExpeditionState, p_visit: MapEventVisit, p_act: ActDefinition = null) -> void:
	expedition = p_expedition
	visit = p_visit
	act = p_act
	_selected = -1
	_open = true
	_taking = false
	_frame_h = -1.0
	_kill(_seq)
	_kill(_fade_tw)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	visible = true
	_play_open()


static func _kill(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		tw.kill()


## The screen fades up, the panel rises into place and the choices deal in
## one after another, like the pick screen's cards.
func _play_open() -> void:
	modulate.a = 0.0
	_fade_tw = create_tween()
	_fade_tw.tween_property(self, "modulate:a", 1.0, 0.22)
	_rise = 0.0
	_seq = create_tween()
	_seq.tween_property(self, "_rise", 1.0, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for k in _rows.size():
		var row := _rows[k]
		row.intro = 0.0
		var tw := row.create_tween()
		tw.tween_property(row, "intro", 1.0, 0.28).set_delay(0.16 + 0.07 * k).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_callback(func() -> void: PitchAudio.sfx("card_hover", 0.9 + 0.06 * k, -12.0)).set_delay(0.16 + 0.07 * k)


func is_open() -> bool:
	return _open


## True once a choice is taken (only Next is left).
func is_done() -> bool:
	return visit != null and visit.is_done()


## Leaves the event (Next). Only once a choice is taken.
func close() -> void:
	if not _open or not is_done():
		return
	_open = false
	_taking = false
	_kill(_seq)
	_kill(_fade_tw)
	if _next != null and is_instance_valid(_next) and _next.visible:
		_next.show_press()
	# A quick fade back to the map; the screen stops taking clicks at once.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_inside_tree():
		_fade_tw = create_tween()
		_fade_tw.tween_property(self, "modulate:a", 0.0, 0.16)
		_fade_tw.tween_callback(func() -> void:
			if not _open:
				visible = false)
	else:
		visible = false
	finished.emit()


## Debug / tests: pick a choice as if clicked once.
func debug_select(i: int) -> void:
	_select(i)


## Debug / tests: take a choice as if clicked twice.
func debug_take(i: int) -> void:
	_select(i)
	_take_selected()


func selected_index() -> int:
	return _selected


# ---- Build ------------------------------------------------------------------

func _build() -> void:
	for child in get_children():
		child.queue_free()
	_rows.clear()
	_lines.clear()
	_shown_card = &""
	_hovered = -1
	_art = EventArt.new()
	_art.art = visit.event.art if visit.event != null else &"storm"
	_art.event_id = visit.event.id if visit.event != null else &""
	if act != null:
		_art.sky_top = act.sky_top_color
		_art.sky_bottom = act.sky_horizon_color
		_art.rock = act.rock_color
		_art.rock_dark = act.rock_dark_color
	add_child(_art)
	portrait = LorePortrait.new()
	portrait.character = LoreText.event_character(visit.event.id) if visit.event != null else &""
	add_child(portrait)
	var where := "%s  ·  %s" % [expedition.act_label(expedition.current().act).to_upper(), expedition.section_label(expedition.current()).to_upper()] if expedition.current() != null else ""
	_kicker = UIStyle.label(self, "EVENT  ·  %s" % where, 14, UIStyle.SANDSTONE_LIGHT, UIStyle.body_heavy(), 3)
	_title = UIStyle.label(self, visit.event.title.to_upper() if visit.event != null else "EVENT", 30, UIStyle.CREAM, UIStyle.display_font(900), 6)
	var right_w := FRAME.x - RIGHT_X - 30
	var story := visit.event.story if visit.event != null else ""
	# The character you meet says hello (polish item 9; VoiceDirector speaks it).
	greeting = LoreText.event_line(visit.event.id, visit.seed) if visit.event != null else ""
	if greeting != "":
		story += "\n\n" + greeting
	_story = UIStyle.label(self, story, 17, UIStyle.CREAM, UIStyle.body_bold(), 0, right_w)
	for i in visit.choice_count():
		var row := EventChoiceRow.new()
		row.index = i
		row.width = right_w
		var c: MapEventChoice = visit.event.choices[i]
		row.label_text = c.label
		row.win_lines = visit.lines(i)
		row.fail_lines = visit.fail_lines(i)
		row.chance_pct = roundi(c.chance * 100.0) if c.is_gamble() else 100
		row.key_text = str(i + 1)
		row.pressed.connect(func(_t: ChoiceTile) -> void: _click(i))
		row.hover_changed.connect(func(_t: ChoiceTile, on: bool) -> void:
			_hovered = i if on else (-1 if _hovered == i else _hovered)
			_refresh_card())
		add_child(row)
		_rows.append(row)
	_result = UIStyle.label(self, "", 19, UIStyle.CREAM, UIStyle.body_bold(), 0, right_w)
	_result.visible = false
	_card_holder = Control.new()
	_card_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_holder.size = CardView.FULL_SIZE
	_card_holder.pivot_offset = CardView.FULL_SIZE * 0.5
	_card_holder.visible = false
	add_child(_card_holder)
	_card = CardView.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_holder.add_child(_card)
	_pcard = null
	_stamp = EventStamp.new()
	_stamp.visible = false
	add_child(_stamp)
	_status = UIStyle.label(self, "", 14, UIStyle.CREAM_DIM, UIStyle.body_heavy(), 3)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_choose = PlaqueButton.new()
	_choose.text = "CHOOSE"
	_choose.color = UIStyle.BURNT
	_choose.pressed.connect(_take_selected)
	add_child(_choose)
	_next = PlaqueButton.new()
	_next.text = "NEXT"
	_next.key_text = "Enter"
	_next.color = UIStyle.EARTH
	_next.pressed.connect(close)
	add_child(_next)
	_hint = UIStyle.label(self, "", UIStyle.hint_size(), UIStyle.CREAM_DIM, UIStyle.body_bold(), 4)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_refresh()


func _layout() -> void:
	if _title == null or not is_instance_valid(_title):
		return
	var w := size.x
	var h := size.y
	var fw := minf(FRAME.x, w - 24)
	var fh := _frame_h if _frame_h > 0.0 else _content_height()
	_frame = Rect2(Vector2((w - fw) * 0.5, maxf((h - fh) * 0.5 - 10, 8)), Vector2(fw, fh))
	# Rising into place as the screen opens.
	_frame.position.y += 36.0 * (1.0 - _rise)
	var o := _frame.position
	_art.position = o + Vector2(30 - 24.0 * (1.0 - clampf(_rise, 0.0, 1.0)), 40)
	_art.size = ART
	portrait.position = _art.position + Vector2(-16, ART.y - LorePortrait.SIZE.y + 20)
	_kicker.position = o + Vector2(RIGHT_X, 30)
	_title.position = o + Vector2(RIGHT_X, 50)
	_story.position = o + Vector2(RIGHT_X, 98)
	var y := o.y + 98 + UIStyle.text_height(_story.text, UIStyle.body_bold(), 17, _story.size.x) + 18
	for row in _rows:
		row.visible = not is_done() or _taking
		row.home = Vector2(o.x + RIGHT_X, y)
		y += row.size.y + ROW_GAP
	var ry := o.y + 98 + UIStyle.text_height(_story.text, UIStyle.body_bold(), 17, _story.size.x) + 22
	_result.position = Vector2(o.x + RIGHT_X, ry)
	var ly := ry + UIStyle.text_height(_result.text, UIStyle.body_bold(), 19, _result.size.x) + 16
	for k in _lines.size():
		_lines[k].position = Vector2(o.x + RIGHT_X, ly + 26.0 * k)
	_card_holder.position = _art.position + (ART - _card_holder.size) * 0.5
	# On the picture's top corner, clear of a card shown over the picture.
	_stamp.position = _art.position + Vector2(ART.x - EventStamp.SIZE.x + 26, -26)
	_status.size = Vector2(_frame.size.x, 20)
	_status.position = Vector2(o.x, _frame.end.y - 92)
	_choose.position = Vector2(_frame.get_center().x - _choose.size.x * 0.5, _frame.end.y - 62)
	_next.position = Vector2(_frame.get_center().x - _next.size.x * 0.5, _frame.end.y - 62)
	_hint.size = Vector2(_frame.size.x, 20)
	_hint.position = Vector2(o.x, _frame.end.y + 12)
	queue_redraw()


## The frame's height: the picture or the text, whichever is taller, plus
## room for the status line and the plaque.
func _content_height() -> float:
	var story_h := UIStyle.text_height(_story.text, UIStyle.body_bold(), 17, _story.size.x)
	var body := 98.0 + story_h + 18.0
	if is_done() and not _taking:
		body += UIStyle.text_height(_result.text, UIStyle.body_bold(), 19, _result.size.x) + 20.0 + 26.0 * maxf(visit.changes.size(), 1.0)
	else:
		for row in _rows:
			body += row.size.y + ROW_GAP
	return maxf(maxf(40.0 + ART.y + 30.0, body) + 110.0, 470.0)


## The card choice [param i] would give: a new card, the "+" version of an
## upgrade, or null.
func _card_for(i: int, after: bool = false) -> CardDefinition:
	if i < 0 or i >= visit.choice_count():
		return null
	var c: MapEventChoice = visit.event.choices[i]
	var success := visit.success if after else true
	var gain: CardDefinition = visit.gains[i] if success else visit.fail_gains[i]
	if gain != null:
		return gain
	var o: MapEventOutcome = c.outcome if success else c.fail_outcome
	if o != null and o.upgrade_card and visit.upgrade_target != null:
		return CardUpgrades.upgraded(visit.upgrade_target)
	return null


## The v0.3 card choice [param i] would give (a new card, or the "+" of
## the card it upgrades), as a pitch deck key, or "".
func pitch_card_for(i: int, after: bool = false) -> String:
	if visit == null or not visit.pitch or i < 0 or i >= visit.choice_count():
		return ""
	var c: MapEventChoice = visit.event.choices[i]
	var success := visit.success if after else true
	var arr: Array = visit.pitch_gains if success else visit.pitch_fail_gains
	if i < arr.size() and String(arr[i]) != "":
		return String(arr[i])
	var o: MapEventOutcome = c.outcome if success else c.fail_outcome
	if o != null and o.upgrade_card and visit.pitch_upgrade != "":
		return visit.pitch_upgrade + "+"
	return ""


func _refresh_card() -> void:
	if _card == null:
		return
	var i := visit.chosen if is_done() else (_hovered if _hovered >= 0 else _selected)
	var card: CardDefinition = _card_for(i, is_done())
	var pkey := pitch_card_for(i, is_done())
	var pcard: PitchCard = PitchCardLibrary.from_key(pkey) if pkey != "" else null
	var key: StringName = card.id if card != null else (StringName(pkey) if pcard != null else &"")
	var any := key != &""
	_card_holder.visible = any
	var dim := Color(0.45, 0.45, 0.5) if any else Color.WHITE
	if _art.modulate != dim and is_inside_tree():
		create_tween().tween_property(_art, "modulate", dim, 0.14)
	if not any:
		_shown_card = &""
		return
	if key == _shown_card:
		return
	_shown_card = key
	_card.visible = card != null
	if _pcard != null:
		_pcard.queue_free()
		_pcard = null
	if card != null:
		_card.setup(card, CardView.Layout.FULL, 0)
		_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card.home = Vector2.ZERO
		_card_holder.size = CardView.FULL_SIZE
	else:
		_pcard = PitchCardView.new().setup(pcard, "")
		_pcard.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card_holder.add_child(_pcard)
		_card_holder.size = PitchCardView.SIZE
	_card_holder.pivot_offset = _card_holder.size * 0.5
	_layout()
	# The card turns over onto the picture.
	if is_inside_tree():
		_card_holder.scale = Vector2(0.02, 1.0)
		var tw := _card_holder.create_tween()
		tw.tween_property(_card_holder, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		PitchAudio.sfx("card_hover", 1.05, -9.0)


func _refresh() -> void:
	var done := is_done()
	for row in _rows:
		var why := visit.why_not(row.index, expedition)
		row.set_state(why == "", why)
		row.selected = row.index == _selected
	_result.visible = done
	_next.visible = done
	_next.attention = done
	var choose_was := _choose.visible
	_choose.visible = not done and _selected >= 0 and visit.why_not(_selected, expedition) == ""
	_choose.attention = _choose.visible
	if _choose.visible and not choose_was:
		_choose.pop_in()
	if done:
		var c: MapEventChoice = visit.event.choices[visit.chosen]
		_result.text = visit.result_text
		if _lines.is_empty():
			_build_lines()
		if c.is_gamble():
			_stamp.paid_off = visit.success
			_stamp.visible = true
		if c.is_gamble():
			_set_status("%s  ·  %s" % [c.label, "it paid off" if visit.success else "it went wrong"], UIStyle.GOOD if visit.success else Color("ff9a7a"))
		else:
			_set_status(c.label, UIStyle.CREAM_DIM)
		_hint.text = _hint_text()
	else:
		if _selected < 0:
			_set_status("Pick a choice. You can't fall here: Grip never drops below 1 at an event.", UIStyle.CREAM_DIM)
		else:
			var why := visit.why_not(_selected, expedition)
			if why != "":
				_set_status(why, Color("ff9a7a"))
			else:
				_set_status("%s?" % visit.event.choices[_selected].label, UIStyle.GOLD)
		_hint.text = _hint_text()
	_refresh_card()
	_layout()


## One label per change, coloured like the choice rows' lines.
func _build_lines() -> void:
	var texts: PackedStringArray = visit.changes.duplicate()
	if texts.is_empty():
		texts.append("Nothing changes.")
	for t in texts:
		var col := EventChoiceRow.line_color(t) if not visit.changes.is_empty() else UIStyle.CREAM_DIM
		var l := UIStyle.label(self, t, 17, col, UIStyle.body_heavy(), 3)
		l.pivot_offset = Vector2(0, 12)
		_lines.append(l)


## The result: the frame eases to its new height, the story of what
## happened writes in, a gamble's stamp slams onto the picture, each change
## stamps in with a tick, and then Next pops up.
func _reveal() -> void:
	if not _open:
		return
	_taking = false
	var old_h := _frame.size.y
	_refresh()
	var new_h := _content_height()
	_frame_h = old_h
	_kill(_seq)
	_seq = create_tween()
	_seq.tween_property(self, "_frame_h", new_h, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_seq.tween_callback(func() -> void: _frame_h = -1.0)
	var write := clampf(_result.text.length() / 110.0, 0.25, 0.75)
	_result.visible_ratio = 0.0
	var tr := create_tween()
	tr.tween_property(_result, "visible_ratio", 1.0, write)
	if _stamp.visible:
		_stamp.slam(0.08)
	var t0 := 0.2 + write * 0.6
	for k in _lines.size():
		var l := _lines[k]
		var good := l.get_theme_color("font_color") == UIStyle.GOOD
		l.modulate.a = 0.0
		l.scale = Vector2.ONE * 1.35
		var tw := l.create_tween()
		tw.tween_interval(t0 + LINE_GAP * k)
		tw.tween_callback(func() -> void: PitchAudio.sfx("score_tick", (1.1 if good else 0.85) + 0.05 * k, -8.0))
		tw.tween_property(l, "modulate:a", 1.0, 0.08)
		tw.parallel().tween_property(l, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_next.modulate.a = 0.0
	var tn := create_tween()
	tn.tween_interval(t0 + LINE_GAP * _lines.size() + 0.05)
	tn.tween_callback(func() -> void:
		if _open and is_instance_valid(_next):
			_next.pop_in())


func _hint_text() -> String:
	var pad := InputMode.using_pad()
	if is_done():
		return "%s next  ·  %s view your deck" % [InputMode.pad_name("accept"), InputMode.pad_name("y")] if pad else "Enter next  ·  D view your deck"
	if pad:
		return "↑ ↓ choose  ·  %s take it  ·  %s clear  ·  %s view your deck" % [InputMode.pad_name("accept"), InputMode.pad_name("back"), InputMode.pad_name("y")]
	return "1-%d or ↑ ↓ choose  ·  same key again or Enter takes it  ·  D view your deck" % visit.choice_count()


func on_input_device_changed() -> void:
	if _hint != null and visit != null:
		_hint.text = _hint_text()


## ↑ ↓ (or ← →): step through the choices.
func _cycle(step: int) -> void:
	var n := visit.choice_count()
	if n == 0:
		return
	_select((0 if step > 0 else n - 1) if _selected < 0 else posmod(_selected + step, n))
	MenuSounds.play(&"hover")


func _set_status(text: String, col: Color) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", col)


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
	var art_r := Rect2(_frame.position + Vector2(30, 40), ART)
	draw_style_box(UIStyle.box(UIStyle.INK, 10), art_r.grow(6))
	draw_style_box(UIStyle.box(Color.TRANSPARENT, 10, Color(UIStyle.EDGE, 0.9), 2), art_r.grow(6))


# ---- Choosing -------------------------------------------------------------------------

func _click(i: int) -> void:
	if is_done():
		return
	if _selected == i:
		_take_selected()
	else:
		_select(i)


func _select(i: int) -> void:
	if is_done():
		return
	_selected = i
	_refresh()


func _take_selected() -> void:
	if _selected < 0 or is_done() or visit.why_not(_selected, expedition) != "":
		return
	var i := _selected
	var result := visit.choose(i, expedition)
	if result.is_empty():
		return
	# The picked row flashes and stays a beat; the others slide away.
	_taking = true
	_rows[i].flash()
	UIFeel.pop(_rows[i], 0.05, 0.25)
	for row in _rows:
		row.selected = false
		if row.index != i:
			row.create_tween().tween_property(row, "intro", 0.0, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_selected = -1
	_choose.show_press()
	_choose.attention = false
	var hide := create_tween()
	hide.tween_interval(0.12)
	hide.tween_callback(func() -> void:
		if is_instance_valid(_choose):
			_choose.visible = false)
	_set_status(visit.event.choices[i].label, UIStyle.GOLD)
	_kill(_seq)
	_seq = create_tween()
	_seq.tween_interval(REVEAL_DELAY)
	_seq.tween_callback(_reveal)
	chosen.emit(i, result)


func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode
		if k >= KEY_1 and k <= KEY_9 and not is_done():
			var i: int = k - KEY_1
			if i < visit.choice_count():
				_click(i)
		elif (k == KEY_UP or k == KEY_DOWN or k == KEY_LEFT or k == KEY_RIGHT) and not is_done():
			_cycle(-1 if k == KEY_UP or k == KEY_LEFT else 1)
		elif k == KEY_ENTER or k == KEY_KP_ENTER:
			if is_done():
				close()
			elif _selected >= 0:
				_take_selected()
		elif k == KEY_ESCAPE:
			if _selected < 0 or is_done():
				return  # nothing to clear: Esc opens the pause menu
			_select(-1)
		elif k == KEY_D:
			deck_requested.emit()
		else:
			return
		get_viewport().set_input_as_handled()


## One choice: its keycap, its label and what it does. A gamble shows its
## chance and both sides. Drawn as a carved slab in the plaques' look (map
## and event screen feel pass, 27 Dec 2026): it sits on a dark lip, leans in
## under the pointer with a shine sweeping across, presses down onto its
## lip when clicked, and breathes gold while it's the picked one.
class EventChoiceRow:
	extends ChoiceTile

	const LIP := 4.0

	var index: int = 0
	var width: float = 600.0
	var label_text: String = ""
	var win_lines: PackedStringArray = []
	var fail_lines: PackedStringArray = []
	var chance_pct: int = 100
	## Dealing in (0 = off to the right and clear, 1 = in place).
	var intro: float = 1.0:
		set(v):
			intro = v
			_apply_lift()
	var _shine: float = 0.0:
		set(v):
			_shine = v
			queue_redraw()
	var _down: float = 0.0:
		set(v):
			_down = v
			queue_redraw()
	var _shine_tw: Tween

	func _ready() -> void:
		super._ready()
		lift_height = 0.0
		size = Vector2(width, _height())
		custom_minimum_size = size
		pivot_offset = size * 0.5

	func _apply_lift() -> void:
		position = home + Vector2(lift * 8.0 + (1.0 - intro) * 56.0, 0)
		self_modulate.a = intro

	func _height() -> float:
		var h := 58.0 + LIP
		if not fail_lines.is_empty():
			h += 22.0
		if not playable and reason != "":
			h += 20.0
		return h

	func set_state(p_playable: bool, p_reason: String) -> void:
		super.set_state(p_playable, p_reason)
		size = Vector2(width, _height())
		custom_minimum_size = size
		pivot_offset = size * 0.5

	func _on_hover(on: bool) -> void:
		var was := _hovered
		super._on_hover(on)
		if on and not was and playable and is_inside_tree():
			if _shine_tw and _shine_tw.is_valid():
				_shine_tw.kill()
			_shine = 0.0
			_shine_tw = create_tween()
			_shine_tw.tween_property(self, "_shine", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and is_inside_tree():
			_down = 1.0
			create_tween().tween_property(self, "_down", 0.0, 0.18).set_delay(0.06)
		super._gui_input(event)

	func _draw() -> void:
		var glow := _selection_pulse() if selected else (0.6 if _hovered else 0.0)
		var face := Rect2(Vector2(0, (LIP - 1.0) * _down), Vector2(size.x, size.y - LIP))
		# Gold halo while picked or hovered.
		if glow > 0.0:
			draw_style_box(UIStyle.box(Color(UIStyle.GOLD, 0.16 * glow), 11), face.grow(4))
		# The lip it sits on, then the face.
		draw_style_box(UIStyle.box(UIStyle.INK, 9), Rect2(Vector2(0, LIP), face.size).grow(1))
		draw_style_box(UIStyle.box(UIStyle.CHARCOAL.darkened(0.45), 8), Rect2(Vector2(0, LIP), face.size))
		var fill := UIStyle.CHARCOAL.lightened(0.07 + 0.05 * lift + (0.05 if selected else 0.0)).darkened(0.06 * _down)
		var edge := Color(UIStyle.GOLD, 0.35 + 0.5 * glow) if glow > 0.0 else Color(UIStyle.EDGE, 0.9)
		draw_style_box(UIStyle.box(fill, 8, edge, 2 if glow > 0.0 else 1), face)
		var inner := face.grow(-3)
		# Gloss on the top half and a darker belly, like the plaques.
		draw_rect(Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.42)), Color(1, 1, 1, 0.035 + 0.03 * lift))
		draw_rect(Rect2(Vector2(inner.position.x, inner.end.y - 4), Vector2(inner.size.x, 4)), Color(0, 0, 0, 0.16))
		draw_texture_rect(UIStyle.grain(), inner, true, Color(1, 0.9, 0.75, 0.05))
		# A notch of colour down the left edge: gold when picked.
		var tab := UIStyle.GOLD if selected else (UIStyle.BURNT if fail_lines.is_empty() else UIStyle.COOL)
		draw_rect(Rect2(inner.position + Vector2(1, 4), Vector2(3, inner.size.y - 8)), Color(tab, 0.9 if (selected or _hovered) else 0.55))
		if playable:
			UIFeel.draw_shine(self, PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]), _shine, 0.12)
		if flash_amount > 0.0:
			draw_style_box(UIStyle.box(Color(1, 0.95, 0.8, 0.25 * flash_amount), 8), face)
		var oy := face.position.y
		var kw := UIStyle.keycap_width(key_text)
		UIStyle.draw_keycap(self, Rect2(Vector2(14, 14 + oy), Vector2(kw, 22)), key_text)
		var x := 24.0 + kw
		draw_string(UIStyle.display_font(800), Vector2(x, 31 + oy), label_text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, width - x - 14, 16, UIStyle.CREAM)
		var y := 52.0 + oy
		var prefix := "%d%%:  " % chance_pct if not fail_lines.is_empty() else ""
		_draw_lines(Vector2(x, y), prefix, win_lines)
		if not fail_lines.is_empty():
			y += 22.0
			_draw_lines(Vector2(x, y), "Else:  ", fail_lines)
		if not playable and reason != "":
			y += 20.0
			draw_string(UIStyle.body_heavy(), Vector2(x, y), reason, HORIZONTAL_ALIGNMENT_LEFT, width - x - 14, 13, Color("ff9a7a"))

	func _draw_lines(at: Vector2, prefix: String, lines: PackedStringArray) -> void:
		var f := UIStyle.body_heavy()
		var x := at.x
		if prefix != "":
			draw_string(f, Vector2(x, at.y), prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIStyle.SANDSTONE_LIGHT)
			x += f.get_string_size(prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		for i in lines.size():
			var t := lines[i] + ("   " if i < lines.size() - 1 else "")
			draw_string(f, Vector2(x, at.y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, EventChoiceRow.line_color(lines[i]))
			x += f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x

	static func line_color(t: String) -> Color:
		if t.begins_with("-") or t.begins_with("Give away") or t.begins_with("Gave away"):
			return Color("ff9a7a")
		if t.begins_with("+") or t.begins_with("Gain") or t.begins_with("Upgrade") or t.contains(" is now ") or t.contains(" upgraded to "):
			return UIStyle.GOOD
		return UIStyle.CREAM_DIM


## A gamble's outcome stamped over the picture's corner: PAID OFF in green
## or WENT WRONG in red, slammed down at an angle like an ink stamp.
class EventStamp:
	extends Control

	const SIZE := Vector2(178, 48)

	var paid_off: bool = true:
		set(v):
			paid_off = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = SIZE
		pivot_offset = SIZE * 0.5
		rotation = -0.12
		z_index = 30

	## Slams down after [param delay] seconds: big and clear, then down hard
	## with a small bounce and a thud.
	func slam(delay: float = 0.0) -> void:
		if not is_inside_tree():
			return
		modulate.a = 0.0
		scale = Vector2.ONE * 2.1
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_property(self, "modulate:a", 1.0, 0.06)
		tw.parallel().tween_property(self, "scale", Vector2.ONE * 0.94, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void: PitchAudio.sfx("sale_stamp", 1.0 if paid_off else 0.85, -5.0))
		tw.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var col := UIStyle.GOOD.lightened(0.1) if paid_off else Color("ff7a5c")
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(UIStyle.box(Color(UIStyle.INK, 0.82), 6, col, 3), r)
		draw_style_box(UIStyle.box(Color.TRANSPARENT, 4, Color(col, 0.55), 1), r.grow(-6))
		UIStyle.draw_text_centered(self, UIStyle.display_font(900), r.get_center() + Vector2(0, 1), "PAID OFF" if paid_off else "WENT WRONG", 22, col, 0)
