class_name JeffBark
extends Control
## A speech bubble over the climber for Jeff's short lines (LoreText
## JEFF_LINES): a perfect move, a slip, a ledge, the safer route, the top of
## a section, a major challenge. Presentation only.

const HOLD := 2.2
const FADE := 0.25
const MAX_W := 300.0

## Where the climber's head is on screen; the bubble sits above it.
var anchor: Vector2 = Vector2.ZERO
## Gives [member anchor] each frame (the climbing view's climber position).
var anchor_source: Callable
var text: String = ""
var _label: Label
var _time: float = 0.0
var _hold: float = HOLD


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = UIStyle.label(self, "", 15, UIStyle.INK, UIStyle.body_bold(), 0, MAX_W - 24.0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	visible = false


## Jeff started saying [param line] (AudioDirector, VoiceDirector).
signal spoke(line: String)


## Says [param line] for a moment ([param speed] shortens it at x2 and x4).
## Settings (Orange's ask, 24 Dec 2026): Jeff's voice (his spoken line, or
## the mumble) and Jeff's speech bubbles turn off separately.
func say(line: String, speed: float = 1.0) -> void:
	if line == "":
		return
	if GameSettings.jeff_voice:
		spoke.emit(line)
	if not GameSettings.jeff_bubbles:
		return
	text = line
	_label.text = line
	var w := minf(MAX_W, UIStyle.body_bold().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 28.0)
	var h := UIStyle.text_height(line, UIStyle.body_bold(), 15, w - 24.0) + 18.0
	size = Vector2(w, h)
	# Minimum width first: a label can't be sized below its old minimum, so a
	# short line after a long one used to sit off to the right of its bubble.
	_label.custom_minimum_size.x = w - 24.0
	_label.position = Vector2(12, 9)
	_label.size = Vector2(w - 24.0, h - 18.0)
	_hold = HOLD / maxf(1.0, speed * 0.75)
	_time = 0.0
	visible = true
	if anchor_source.is_valid():
		anchor = anchor_source.call()
	_place()
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	if anchor_source.is_valid():
		anchor = anchor_source.call()
	var a := clampf(_time / FADE, 0.0, 1.0) * clampf((_hold - _time) / FADE, 0.0, 1.0)
	modulate.a = a
	_place()
	if _time >= _hold:
		visible = false


func _place() -> void:
	var vs := get_viewport_rect().size
	position = Vector2(clampf(anchor.x - size.x * 0.5, 8.0, vs.x - size.x - 8.0), clampf(anchor.y - size.y - 46.0, 8.0, vs.y - size.y - 8.0))


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(UIStyle.box(Color("f5ecd8"), 10, Color(UIStyle.INK, 0.5), 2), r)
	var tip := Vector2(clampf(anchor.x - position.x, 18.0, size.x - 18.0), size.y)
	draw_colored_polygon(PackedVector2Array([tip + Vector2(-9, -1), tip + Vector2(9, -1), tip + Vector2(0, 14)]), Color("f5ecd8"))
