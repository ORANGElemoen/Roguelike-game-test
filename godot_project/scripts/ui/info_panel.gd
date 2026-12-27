class_name InfoPanel
extends Control
## A charcoal panel with a heading, an optional illustration and sentence,
## and rows of icon + text + value. Used in decision windows for "what's
## ahead / if you do nothing" (left) and the outcome preview (right).
##
## With a [member collapse_key] the panel can be minimised to its title bar:
## click the title bar (or its − button) to fold or unfold it. The choice is
## remembered in the settings (GameSettings.collapsed_panels).

signal collapse_toggled(collapsed: bool)

## One row: [HudIcon.Kind or -1, text, value text, value colour].
var rows: Array = []
var title: String = ""
var title_color: Color = UIStyle.SANDSTONE_LIGHT
var kicker: String = ""
var art_id: StringName = &""
## Keep a painted picture to the slim code-drawn height (a panel that is
## short of room asks for this before dropping the picture).
var slim_art: bool = false
var sentence: String = ""
var section_title: String = ""
var footer: String = ""
var footer_color: Color = UIStyle.CREAM_DIM
var accent: Color = UIStyle.BURNT
## Space at the bottom kept free for a child button.
var bottom_space: float = 0.0
## Set to make the panel foldable ("" = always open). Same key, same memory.
var collapse_key: String = "":
	set(v):
		collapse_key = v
		collapsed = v != "" and GameSettings.is_panel_collapsed(v)
		if _bar:
			_bar.visible = v != ""
## Folded to its title bar.
var collapsed: bool = false
var _bar: Control
var _bar_hover: bool = false

var _art: CardArt
var _sentence: Label
var _footer: Label
var _layout_y: Dictionary = {"art": 0.0, "section": 0.0, "rows": 0.0, "bottom": 0.0}

const W := 300.0
const ROW_H := 24.0


func _ready() -> void:
	add_to_group(&"colour_listeners")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art = CardArt.new()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.clip_contents = true
	add_child(_art)
	_sentence = UIStyle.label(self, "", 15, UIStyle.CREAM, UIStyle.body_bold(), 0, W - 32)
	_footer = UIStyle.label(self, "", 13, UIStyle.CREAM_DIM, UIStyle.body_bold(), 0, W - 32)
	# The title bar: a click target when the panel can fold.
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_bar.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_bar.visible = collapse_key != ""
	_bar.tooltip_text = "Minimise or open this panel"
	_bar.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			toggle_collapsed()
			_bar.accept_event())
	_bar.mouse_entered.connect(func() -> void:
		_bar_hover = true
		queue_redraw())
	_bar.mouse_exited.connect(func() -> void:
		_bar_hover = false
		queue_redraw())
	add_child(_bar)


## How tall row [param i] is: a line with no value on the right that
## doesn't fit takes a second line instead of ending in "…".
func _row_h(i: int) -> float:
	return ROW_H + 15.0 if _wraps(rows[i]) else ROW_H


func _rows_h() -> float:
	var h := 0.0
	for i in rows.size():
		h += _row_h(i)
	return h


static func _wraps(row: Array) -> bool:
	if int(row[0]) == -2 or String(row[2]) != "":
		return false
	var room := W - 24.0 - (42.0 if int(row[0]) >= 0 else 20.0)
	return UIStyle.body_bold().get_string_size(String(row[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > room


## Folds or unfolds the panel and remembers it.
func toggle_collapsed() -> void:
	set_collapsed(not collapsed)


func set_collapsed(on: bool) -> void:
	if collapse_key == "" or on == collapsed:
		return
	collapsed = on
	GameSettings.set_panel_collapsed(collapse_key, on)
	MenuSounds.play(&"click")
	refresh()
	collapse_toggled.emit(collapsed)


func _title_bottom() -> float:
	return 16.0 + (16.0 if kicker != "" else 0.0) + 30.0


## Lays out children and sets the panel height; call after changing fields.
func refresh() -> void:
	if _bar:
		_bar.position = Vector2.ZERO
		_bar.size = Vector2(W, _title_bottom() + 4.0)
	if collapsed:
		_art.visible = false
		_sentence.visible = false
		_footer.visible = false
		custom_minimum_size = Vector2(W, _title_bottom() + 10.0)
		size = custom_minimum_size
		queue_redraw()
		return
	var y := 16.0
	if kicker != "":
		y += 16.0
	y += 30.0  # title
	_layout_y.art = y
	_art.visible = art_id != &""
	if _art.visible:
		_art.art_id = art_id
		_art.position = Vector2(16, y)
		# Painted pictures get a taller window; the code-drawn ones stay slim.
		var art_h := 84.0 if CardArt.image_for(art_id) != null and not slim_art else 58.0
		_art.size = Vector2(W - 32, art_h)
		y += art_h + 8.0
	_sentence.visible = sentence != ""
	_sentence.text = sentence
	if _sentence.visible:
		_sentence.position = Vector2(16, y)
		var sh := UIStyle.text_height(sentence, UIStyle.body_bold(), 15, W - 32)
		_sentence.size = Vector2(W - 32, sh)
		# The label can wrap onto one more line than the font measure says
		# (long sentences, e.g. a major challenge's rules): use its own count.
		sh = maxf(sh, _sentence.get_minimum_size().y)
		_sentence.size = Vector2(W - 32, sh)
		y += sh + 8.0
	_layout_y.section = y
	if section_title != "":
		y += 24.0
	_layout_y.rows = y
	y += _rows_h() + 4.0
	_footer.visible = footer != ""
	_footer.text = footer
	_footer.add_theme_color_override("font_color", footer_color)
	if _footer.visible:
		_footer.position = Vector2(16, y + 2)
		var fh := UIStyle.text_height(footer, UIStyle.body_bold(), 13, W - 32)
		_footer.size = Vector2(W - 32, fh)
		y += fh + 8.0
	_layout_y.bottom = y
	y += bottom_space + 12.0
	custom_minimum_size = Vector2(W, y)
	size = custom_minimum_size
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	UIStyle.draw_panel(self, r, 10)
	draw_rect(Rect2(10, 4, W - 20, 3), accent)
	var y := 16.0
	if kicker != "":
		draw_string(UIStyle.body_heavy(), Vector2(16, y + 10), kicker, HORIZONTAL_ALIGNMENT_LEFT, W - 32 - (26.0 if collapse_key != "" else 0.0), 12, UIStyle.CREAM_DIM)
		y += 16.0
	var title_w := W - 32 - (26.0 if collapse_key != "" else 0.0)
	draw_string(UIStyle.display_font(800), Vector2(16, y + 20), title, HORIZONTAL_ALIGNMENT_LEFT, title_w, 18, title_color)
	if collapse_key != "":
		# − to fold, + to unfold, top right.
		var bc := Vector2(W - 22, 22)
		if _bar_hover:
			draw_style_box(UIStyle.box(Color(1, 1, 1, 0.08), 5), Rect2(bc - Vector2(11, 10), Vector2(22, 20)))
		var col := UIStyle.CREAM if _bar_hover else UIStyle.CREAM_DIM
		draw_line(bc + Vector2(-6, 0), bc + Vector2(6, 0), col, 2.0)
		if collapsed:
			draw_line(bc + Vector2(0, -6), bc + Vector2(0, 6), col, 2.0)
	if collapsed:
		return
	if _art.visible:
		var ar := Rect2(_art.position, _art.size)
		draw_style_box(UIStyle.box(UIStyle.INK, 5), ar.grow(3))
		draw_style_box(UIStyle.box(accent.darkened(0.2), 4), ar.grow(1.5))
	if section_title != "":
		var sy: float = _layout_y.section
		draw_string(UIStyle.body_heavy(), Vector2(16, sy + 16), section_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.SANDSTONE_LIGHT)
		var tw := UIStyle.body_heavy().get_string_size(section_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_line(Vector2(24 + tw, sy + 11), Vector2(W - 16, sy + 11), Color(UIStyle.SANDSTONE, 0.35), 1.0)
	var ry: float = _layout_y.rows
	for i in rows.size():
		var row: Array = rows[i]
		var rh := _row_h(i)
		var cy := ry + ROW_H * 0.5
		if i % 2 == 0 and int(rows[i][0]) != -2:
			draw_rect(Rect2(10, ry, W - 20, rh), Color(1, 1, 1, 0.025))
		ry += rh
		var kind: int = row[0]
		var value_col: Color = row[3]
		if kind == -2:
			# Sub-heading row.
			draw_string(UIStyle.body_heavy(), Vector2(16, cy + 6), row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, value_col)
			continue
		if kind >= 0:
			HudIcon.paint(self, kind, Vector2(26, cy), 16, _icon_color(kind, value_col))
		var lx := 42.0 if kind >= 0 else 20.0
		if _wraps(row):
			draw_multiline_string(UIStyle.body_bold(), Vector2(lx, cy + 4), String(row[1]), HORIZONTAL_ALIGNMENT_LEFT, W - 24.0 - lx, 13, 2, UIStyle.CREAM)
			continue
		# Colour-blind help: an outcome row's shape before its word.
		var mark: int = int(row[4]) if row.size() > 4 and ColourMarks.on() else ColourMarks.Mark.NONE
		var mark_w := 20.0 if mark != ColourMarks.Mark.NONE else 0.0
		var fit := fit_row(String(row[1]), String(row[2]), W - 24.0 - lx - mark_w)
		var vw: float = fit.value_w
		draw_string(UIStyle.body_bold(), Vector2(lx, cy + 5), fit.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fit.label_size, UIStyle.CREAM)
		draw_string(UIStyle.body_heavy(), Vector2(W - 16 - vw, cy + 5), fit.value, HORIZONTAL_ALIGNMENT_LEFT, -1, fit.value_size, value_col)
		if mark != ColourMarks.Mark.NONE:
			ColourMarks.draw(self, mark, Vector2(W - 16 - vw - 11, cy), 6.5, value_col)


## Fits a row's label and value into [param room] pixels (label, gap, value)
## so neither is cut off mid-word: first the value's type shrinks, then the
## label's, down to 11 px; a label that still doesn't fit ends in "…".
## Returns {label, label_size, value, value_size, value_w}.
static func fit_row(label: String, value: String, room: float) -> Dictionary:
	var lf := UIStyle.body_bold()
	var vf := UIStyle.body_heavy()
	var ls := 15
	var vs := 15
	var gap := 8.0
	var lw := lf.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x
	var vw := vf.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, vs).x
	while lw + gap + vw > room and vs > 11:
		vs -= 1
		vw = vf.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, vs).x
	while lw + gap + vw > room and ls > 11:
		ls -= 1
		lw = lf.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x
	var room_for_label := room - gap - vw
	if lw > room_for_label:
		label = ellipsize(label, lf, ls, maxf(30.0, room_for_label))
	return {"label": label, "label_size": ls, "value": value, "value_size": vs, "value_w": vw}


## [param text] cut at a whole character with "…" so it fits [param width].
static func ellipsize(text: String, font: Font, font_size: int, width: float) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
		return text
	var t := text
	while t.length() > 1 and font.get_string_size(t.strip_edges() + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		t = t.left(t.length() - 1)
	return t.strip_edges() + "…"


static func _icon_color(kind: int, fallback: Color) -> Color:
	match kind:
		HudIcon.Kind.GRIP:
			return UIStyle.GRIP
		HudIcon.Kind.STAMINA:
			return UIStyle.STAMINA
		HudIcon.Kind.MOMENTUM:
			return UIStyle.MOMENTUM
		HudIcon.Kind.SCORE:
			return UIStyle.SANDSTONE_LIGHT
		HudIcon.Kind.MULTIPLIER:
			return UIStyle.BURNT
		HudIcon.Kind.WARD:
			return UIStyle.card_accent(&"calculated_risk").lightened(0.3)
	return fallback
