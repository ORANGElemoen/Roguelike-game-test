class_name KeywordTooltip
extends Control
## The panel CardTips shows: each keyword's name in its colour, then what it
## means. Never takes the mouse.

const W := 280.0
const PAD := 12.0
const GAP := 8.0
const TITLE_SIZE := 14
const TEXT_SIZE := 13

var keywords: Array[KeywordDefinition] = []
## [title label, text label] per keyword.
var _rows: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func set_keywords(p_keywords: Array[KeywordDefinition]) -> void:
	keywords = p_keywords
	for child in get_children():
		child.queue_free()
	_rows.clear()
	var y := PAD
	var text_w := W - PAD * 2.0
	for kw in keywords:
		var t := UIStyle.label(self, kw.title.to_upper(), TITLE_SIZE, kw.color, UIStyle.display_font(800), 3)
		t.position = Vector2(PAD, y)
		t.size = Vector2(text_w, 18)
		y += 20.0
		var body := CardKeywords.explain(kw)
		var d := UIStyle.label(self, body, TEXT_SIZE, UIStyle.CREAM, UIStyle.body_bold(), 0, text_w)
		d.position = Vector2(PAD, y)
		var h := UIStyle.text_height(body, UIStyle.body_bold(), TEXT_SIZE, text_w)
		d.size = Vector2(text_w, h)
		y += h + GAP
		_rows.append([t, d])
	size = Vector2(W, y - GAP + PAD)
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(UIStyle.box(Color(0, 0, 0, 0.0), 10, Color.TRANSPARENT, 0, 10), r)
	draw_style_box(UIStyle.box(Color(UIStyle.CHARCOAL, 0.97), 9, UIStyle.EDGE, 2), r)
	draw_rect(Rect2(10, 4, size.x - 20, 2), Color(UIStyle.GOLD, 0.7))
	for i in range(1, _rows.size()):
		var y: float = (_rows[i][0] as Label).position.y - GAP * 0.5
		draw_line(Vector2(PAD, y), Vector2(size.x - PAD, y), Color(UIStyle.EDGE, 0.7), 1.0)
