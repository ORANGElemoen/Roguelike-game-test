class_name ResourceBar
extends Control
## Grip or Stamina: icon socket, segmented bar, value, and a ghost preview of
## where the value will be after a choice (shown while a card is hovered or
## selected in a decision window). Changes animate and show a delta chip.

@export var icon: HudIcon.Kind = HudIcon.Kind.GRIP
@export var title: String = "GRIP"
@export var fill_color: Color = UIStyle.GRIP
@export var deep_color: Color = UIStyle.GRIP_DEEP

var max_value: int = 100
## The real value (what the simulation says).
var value: int = 100
## Animated value drawn on screen.
var shown: float = 100.0:
	set(v):
		shown = v
		queue_redraw()
## Preview value (-1 = no preview).
var preview: int = -1
var _flash: float = 0.0:
	set(v):
		_flash = v
		queue_redraw()
var _time: float = 0.0
var _chip: Label
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(200, 44)
	add_to_group(&"colour_listeners")
	_chip = UIStyle.label(self, "", 16, UIStyle.CREAM, UIStyle.body_heavy(), 5)
	_chip.modulate.a = 0.0


func set_value(v: int, animate: bool = true) -> void:
	var delta := v - value
	value = v
	if not animate or not is_inside_tree():
		if _tween and _tween.is_valid():
			_tween.kill()
		shown = v
		return
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "shown", float(v), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if delta != 0:
		_show_chip(delta)
		var f := create_tween()
		_flash = 1.0
		f.tween_property(self, "_flash", 0.0, 0.6)


func set_preview(v: int) -> void:
	preview = v
	queue_redraw()


func _process(delta: float) -> void:
	if preview >= 0 and preview != value:
		_time += delta
		queue_redraw()


func _bar_rect() -> Rect2:
	return Rect2(Vector2(40, 20), Vector2(size.x - 40, 14))


func _draw() -> void:
	# Icon socket.
	var ic := Vector2(17, 24)
	draw_circle(ic + Vector2(0, 2), 18, Color(0, 0, 0, 0.4))
	draw_circle(ic, 17, UIStyle.INK)
	draw_circle(ic, 15, deep_color.darkened(0.35))
	draw_arc(ic, 15, 0, TAU, 32, deep_color.lightened(0.1), 2.0, true)
	HudIcon.paint(self, icon, ic, 21, fill_color.lightened(0.15))
	# Title and value.
	var f := UIStyle.body_heavy()
	draw_string(f, Vector2(40, 14), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UIStyle.CREAM_DIM)
	var val_text := str(roundi(shown))
	var max_text := " / %d" % max_value
	var vw := UIStyle.display_font(800).get_string_size(val_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var mw := f.get_string_size(max_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var vx := size.x - vw - mw
	draw_string(UIStyle.display_font(800), Vector2(vx, 16), val_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UIStyle.CREAM.lerp(fill_color.lightened(0.5), _flash))
	draw_string(f, Vector2(vx + vw, 15), max_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UIStyle.CREAM_DIM)
	if preview >= 0 and preview != value:
		var arrow := "→ %d" % preview
		var col := UIStyle.BAD if preview < value else UIStyle.GOOD
		if ColourMarks.on():
			# Colour-blind help: the arrow says which way, not only its colour.
			arrow = ("▼ " if preview < value else "▲ ") + arrow
		var aw := f.get_string_size(arrow, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(f, Vector2(vx - aw - 6, 15), arrow, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
	# Track.
	var b := _bar_rect()
	draw_style_box(UIStyle.box(UIStyle.INK, 5), b.grow(2))
	draw_style_box(UIStyle.box(Color(0.1, 0.08, 0.08), 4), b)
	var frac := clampf(shown / float(max_value), 0.0, 1.0)
	var fill := Rect2(b.position, Vector2(b.size.x * frac, b.size.y))
	if fill.size.x > 1.0:
		UIStyle.draw_vgradient(self, fill, fill_color.lightened(0.25), deep_color)
		draw_line(fill.position + Vector2(2, 2), Vector2(fill.end.x - 2, fill.position.y + 2), Color(1, 1, 1, 0.35), 1.5)
		if ColourMarks.on():
			ColourMarks.draw_bar_pattern(self, fill.grow(-1.0), icon == HudIcon.Kind.STAMINA)
	# Preview ghost.
	if preview >= 0 and preview != value:
		var pulse := 0.55 + 0.45 * sin(_time * 6.0)
		var pf := clampf(float(preview) / max_value, 0.0, 1.0)
		var x0 := b.position.x + b.size.x * minf(pf, frac)
		var x1 := b.position.x + b.size.x * maxf(pf, frac)
		var ghost := Rect2(Vector2(x0, b.position.y), Vector2(x1 - x0, b.size.y))
		if preview < value:
			draw_rect(ghost, Color(UIStyle.BAD, 0.35 + 0.35 * pulse))
			for x in range(int(x0), int(x1), 6):
				draw_line(Vector2(x, b.end.y), Vector2(minf(x + 6, x1), b.position.y), Color(0, 0, 0, 0.35), 2.0)
		else:
			draw_rect(ghost, Color(fill_color.lightened(0.6), 0.25 + 0.3 * pulse))
		draw_line(Vector2(b.position.x + b.size.x * pf, b.position.y - 3), Vector2(b.position.x + b.size.x * pf, b.end.y + 3), UIStyle.CREAM, 2.0)
	# Segment ticks every 10.
	for i in range(1, max_value / 10):
		var x := b.position.x + b.size.x * float(i * 10) / max_value
		draw_line(Vector2(x, b.position.y + 2), Vector2(x, b.end.y - 2), Color(0, 0, 0, 0.35), 1.0)
	if _flash > 0.0:
		draw_style_box(UIStyle.box(Color(0, 0, 0, 0), 5, Color(fill_color.lightened(0.5), _flash), 2), b.grow(3))


func _show_chip(delta: int) -> void:
	_chip.text = UIStyle.signed(delta)
	_chip.add_theme_color_override("font_color", UIStyle.GOOD if delta > 0 else UIStyle.BAD)
	var b := _bar_rect()
	_chip.position = Vector2(b.position.x + b.size.x * clampf(float(value) / max_value, 0.05, 0.9) - 10, b.end.y - 2)
	_chip.modulate.a = 1.0
	var t := _chip.create_tween()
	t.tween_property(_chip, "position:y", _chip.position.y + 12, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(_chip, "modulate:a", 0.0, 0.9).set_delay(0.5)
