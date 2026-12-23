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
var _changes: RichTextLabel
## The card a hovered or picked choice would give (shown over the picture).
var _card: CardView
var _hovered: int = -1
var _status: Label
var _hint: Label
var _choose: PlaqueButton
var _next: PlaqueButton
var _selected: int = -1
var _frame: Rect2
var _open: bool = false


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
	_build()
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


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
	greeting = LoreText.event_greeting(LoreText.event_character(visit.event.id), visit.seed) if visit.event != null else ""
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
	_changes = RichTextLabel.new()
	_changes.bbcode_enabled = true
	_changes.fit_content = true
	_changes.scroll_active = false
	_changes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_changes.custom_minimum_size = Vector2(right_w, 0)
	_changes.size = Vector2(right_w, 0)
	_changes.add_theme_font_override("normal_font", UIStyle.body_heavy())
	_changes.add_theme_font_size_override("normal_font_size", 17)
	_changes.visible = false
	add_child(_changes)
	_card = CardView.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.visible = false
	add_child(_card)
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
	var fh := _content_height()
	_frame = Rect2(Vector2((w - fw) * 0.5, maxf((h - fh) * 0.5 - 10, 8)), Vector2(fw, fh))
	var o := _frame.position
	_art.position = o + Vector2(30, 40)
	_art.size = ART
	portrait.position = _art.position + Vector2(-16, ART.y - LorePortrait.SIZE.y + 20)
	_kicker.position = o + Vector2(RIGHT_X, 30)
	_title.position = o + Vector2(RIGHT_X, 50)
	_story.position = o + Vector2(RIGHT_X, 98)
	var y := o.y + 98 + UIStyle.text_height(_story.text, UIStyle.body_bold(), 17, _story.size.x) + 18
	for row in _rows:
		row.visible = not is_done()
		row.home = Vector2(o.x + RIGHT_X, y)
		y += row.size.y + ROW_GAP
	var ry := o.y + 98 + UIStyle.text_height(_story.text, UIStyle.body_bold(), 17, _story.size.x) + 22
	_result.position = Vector2(o.x + RIGHT_X, ry)
	_changes.position = Vector2(o.x + RIGHT_X, ry + UIStyle.text_height(_result.text, UIStyle.body_bold(), 19, _result.size.x) + 16)
	if _card.visible:
		_card.home = _art.position + (ART - CardView.FULL_SIZE) * 0.5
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
	if is_done():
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


func _refresh_card() -> void:
	if _card == null:
		return
	var card: CardDefinition = null
	if is_done():
		card = _card_for(visit.chosen, true)
	else:
		card = _card_for(_hovered if _hovered >= 0 else _selected)
	_card.visible = card != null
	_art.modulate = Color(0.45, 0.45, 0.5) if card != null else Color.WHITE
	if card != null:
		_card.setup(card, CardView.Layout.FULL, 0)
		_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card.home = _art.position + (ART - CardView.FULL_SIZE) * 0.5


func _refresh() -> void:
	var done := is_done()
	for row in _rows:
		var why := visit.why_not(row.index, expedition)
		row.set_state(why == "", why)
		row.selected = row.index == _selected
	_result.visible = done
	_changes.visible = done
	_next.visible = done
	_choose.visible = not done and _selected >= 0 and visit.why_not(_selected, expedition) == ""
	if done:
		var c: MapEventChoice = visit.event.choices[visit.chosen]
		_result.text = visit.result_text
		var parts: PackedStringArray = []
		for line in visit.changes:
			parts.append("[color=#%s]%s[/color]" % [EventChoiceRow.line_color(line).to_html(false), line])
		_changes.text = "\n".join(parts) if not parts.is_empty() else "[color=#%s]Nothing changes.[/color]" % UIStyle.CREAM_DIM.to_html(false)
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
	_rows[i].flash()
	_selected = -1
	_refresh()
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
## chance and both sides.
class EventChoiceRow:
	extends ChoiceTile

	var index: int = 0
	var width: float = 600.0
	var label_text: String = ""
	var win_lines: PackedStringArray = []
	var fail_lines: PackedStringArray = []
	var chance_pct: int = 100

	func _ready() -> void:
		super._ready()
		lift_height = 0.0
		size = Vector2(width, _height())
		custom_minimum_size = size
		pivot_offset = Vector2.ZERO

	func _apply_lift() -> void:
		position = home + Vector2(lift * 8.0, 0)

	func _height() -> float:
		var h := 58.0
		if not fail_lines.is_empty():
			h += 22.0
		if not playable and reason != "":
			h += 20.0
		return h

	func set_state(p_playable: bool, p_reason: String) -> void:
		super.set_state(p_playable, p_reason)
		size = Vector2(width, _height())
		custom_minimum_size = size

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var glow := _selection_pulse() if selected else (0.6 if _hovered else 0.0)
		draw_style_box(UIStyle.box(UIStyle.CHARCOAL.lightened(0.06 + 0.04 * lift), 8, Color(UIStyle.GOLD, 0.35 + 0.5 * glow) if glow > 0.0 else Color(UIStyle.EDGE, 0.9), 2 if glow > 0.0 else 1), r)
		if flash_amount > 0.0:
			draw_style_box(UIStyle.box(Color(1, 0.95, 0.8, 0.25 * flash_amount), 8), r)
		var kw := UIStyle.keycap_width(key_text)
		UIStyle.draw_keycap(self, Rect2(Vector2(14, 14), Vector2(kw, 22)), key_text)
		var x := 24.0 + kw
		draw_string(UIStyle.display_font(800), Vector2(x, 31), label_text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, width - x - 14, 16, UIStyle.CREAM)
		var y := 52.0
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
