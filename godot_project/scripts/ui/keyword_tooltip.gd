class_name KeywordTooltip
extends Control
## The panel CardTips shows: each keyword's name in its colour, then what it
## means. Under the mouse it has a close button (×) and "Don't show tips",
## which turns card tooltips off (back on in Settings).

signal close_pressed
signal never_pressed

const W := 280.0
const PAD := 12.0
const GAP := 8.0
const BASE_TITLE_SIZE := 14
const BASE_TEXT_SIZE := 13
var TITLE_SIZE: int:
	get: return roundi(BASE_TITLE_SIZE * UIStyle.text_scale())
var TEXT_SIZE: int:
	get: return roundi(BASE_TEXT_SIZE * UIStyle.text_scale())
const FOOT_H := 26.0
const CLOSE := Rect2(W - 30.0, 6.0, 24.0, 22.0)

var keywords: Array[KeywordDefinition] = []
## [title label, text label] per keyword.
var _rows: Array = []
var _hover: String = ""  # "close", "never" or ""
## Where the line under the card's story sits (-1: no story line).
var _flavour_line_y: float = -1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func() -> void:
		_hover = ""
		queue_redraw())
	visible = false


## [param flavour] is the card's line of story (LoreText), shown first.
func set_keywords(p_keywords: Array[KeywordDefinition], flavour: String = "") -> void:
	keywords = p_keywords
	for child in get_children():
		child.queue_free()
	_rows.clear()
	_flavour_line_y = -1.0
	var y := PAD
	var text_w := W - PAD * 2.0
	if flavour != "":
		var fw := text_w - 24.0
		var fl := UIStyle.label(self, flavour, TEXT_SIZE, UIStyle.SANDSTONE_LIGHT, UIStyle.body_bold(), 0, fw)
		fl.position = Vector2(PAD, y)
		var fh := UIStyle.text_height(flavour, UIStyle.body_bold(), TEXT_SIZE, fw)
		fl.size = Vector2(fw, fh)
		y += fh + GAP * 1.5
		_flavour_line_y = y - GAP * 0.75 if not keywords.is_empty() else -1.0
	for i in keywords.size():
		var kw := keywords[i]
		var t := UIStyle.label(self, kw.title.to_upper(), TITLE_SIZE, kw.color, UIStyle.display_font(800), 3)
		t.position = Vector2(PAD, y)
		t.size = Vector2(text_w - (24.0 if i == 0 and flavour == "" else 0.0), 18)
		y += 20.0
		var body := CardKeywords.explain(kw)
		var d := UIStyle.label(self, body, TEXT_SIZE, UIStyle.CREAM, UIStyle.body_bold(), 0, text_w)
		d.position = Vector2(PAD, y)
		var h := UIStyle.text_height(body, UIStyle.body_bold(), TEXT_SIZE, text_w)
		d.size = Vector2(text_w, h)
		y += h + GAP
		_rows.append([t, d])
	size = Vector2(W, maxf(y - GAP, PAD + 18.0) + PAD + FOOT_H)
	queue_redraw()


func _never_rect() -> Rect2:
	return Rect2(PAD - 4.0, size.y - FOOT_H - 2.0, 132.0, FOOT_H - 2.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var h := "close" if CLOSE.has_point(event.position) else ("never" if _never_rect().has_point(event.position) else "")
		if h != _hover:
			_hover = h
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if h != "" else Control.CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if CLOSE.has_point(event.position):
			close_pressed.emit()
		elif _never_rect().has_point(event.position):
			never_pressed.emit()
		accept_event()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(UIStyle.box(Color(0, 0, 0, 0.0), 10, Color.TRANSPARENT, 0, 10), r)
	draw_style_box(UIStyle.box(Color(UIStyle.CHARCOAL, 0.97), 9, UIStyle.EDGE, 2), r)
	draw_rect(Rect2(10, 4, size.x - 20, 2), Color(UIStyle.GOLD, 0.7))
	if _flavour_line_y >= 0.0:
		draw_line(Vector2(PAD, _flavour_line_y), Vector2(size.x - PAD, _flavour_line_y), Color(UIStyle.EDGE, 0.7), 1.0)
	for i in range(1, _rows.size()):
		var y: float = (_rows[i][0] as Label).position.y - GAP * 0.5
		draw_line(Vector2(PAD, y), Vector2(size.x - PAD, y), Color(UIStyle.EDGE, 0.7), 1.0)
	# Close button.
	var cc := CLOSE.get_center()
	if _hover == "close":
		draw_style_box(UIStyle.box(Color(1, 1, 1, 0.08), 5), CLOSE)
	var xc := UIStyle.CREAM if _hover == "close" else UIStyle.CREAM_DIM
	draw_line(cc + Vector2(-5, -5), cc + Vector2(5, 5), xc, 2.0, true)
	draw_line(cc + Vector2(5, -5), cc + Vector2(-5, 5), xc, 2.0, true)
	# Footer: "Don't show tips" and where to turn them back on.
	var fy := size.y - FOOT_H
	draw_line(Vector2(PAD, fy), Vector2(size.x - PAD, fy), Color(UIStyle.EDGE, 0.7), 1.0)
	var nc := UIStyle.GOLD if _hover == "never" else UIStyle.CREAM_DIM
	draw_string(UIStyle.body_heavy(), Vector2(PAD, fy + 17), "Don't show tips", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, nc)
	if _hover == "never":
		var tw := UIStyle.body_heavy().get_string_size("Don't show tips", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_line(Vector2(PAD, fy + 20), Vector2(PAD + tw, fy + 20), nc, 1.0)
	draw_string(UIStyle.body_bold(), Vector2(PAD + 128, fy + 17), "On again in Settings", HORIZONTAL_ALIGNMENT_LEFT, size.x - PAD * 2 - 128, 11, Color(UIStyle.CREAM_DIM, 0.7))
