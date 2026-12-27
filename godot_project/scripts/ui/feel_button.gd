class_name FeelButton
extends Button
## The game's one button look (UI and game feel pass, 26 Dec 2026): a
## carved plaque with notched ends that sits on a dark lip, so pressing it
## pushes the face down onto the lip. It leans in under the pointer with a
## shine sweeping across, squashes on the press and springs back, and can
## breathe a gold glow when it's the thing to press next ([member attention]).
##
## It is a real Button (text, disabled, pressed and keyboard shortcuts work
## as usual); it only draws itself. [member key_text] puts a keycap on the
## right, [member subtitle] a second line, [member tone] picks the colour.

enum Tone { PRIMARY, SECONDARY, GOOD, DANGER, CUSTOM }

@export var tone: Tone = Tone.PRIMARY:
	set(v):
		tone = v
		queue_redraw()
## Plaque colour when [member tone] is CUSTOM.
var accent: Color = UIStyle.BURNT:
	set(v):
		accent = v
		queue_redraw()
var key_text: String = "":
	set(v):
		key_text = v
		queue_redraw()
var subtitle: String = "":
	set(v):
		subtitle = v
		queue_redraw()
## Breathes a gold glow: "press me next".
var attention: bool = false:
	set(v):
		attention = v
		set_process(v)
		queue_redraw()
## Draws only the plaque (the owner paints its own face on top).
var face_only: bool = false
## Font size of the label (0 = picked from the height).
var font_px: int = 0
var _hover: float = 0.0:
	set(v):
		_hover = v
		queue_redraw()
var _shine: float = 0.0:
	set(v):
		_shine = v
		queue_redraw()
var _hover_tw: Tween
var _shine_tw: Tween


static func make(p_text: String, p_tone: Tone = Tone.PRIMARY, p_key: String = "", p_size: Vector2 = Vector2(260, 52)) -> FeelButton:
	var b := FeelButton.new()
	b.text = p_text
	b.tone = p_tone
	b.key_text = p_key
	b.size = p_size
	b.custom_minimum_size = p_size
	return b


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(st, empty)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, Color(0, 0, 0, 0))
	set_process(false)


func _ready() -> void:
	UIFeel.attach(self)
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


func _on_enter() -> void:
	if disabled:
		return
	if _hover_tw and _hover_tw.is_valid():
		_hover_tw.kill()
	_hover_tw = create_tween()
	_hover_tw.tween_property(self, "_hover", 1.0, 0.12)
	if _shine_tw and _shine_tw.is_valid():
		_shine_tw.kill()
	_shine = 0.0
	_shine_tw = create_tween()
	_shine_tw.tween_property(self, "_shine", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_exit() -> void:
	if _hover_tw and _hover_tw.is_valid():
		_hover_tw.kill()
	_hover_tw = create_tween()
	_hover_tw.tween_property(self, "_hover", 0.0, 0.15)


func _process(_delta: float) -> void:
	if attention:
		queue_redraw()


## The plaque's colour for the current tone.
func base_colour() -> Color:
	match tone:
		Tone.SECONDARY:
			return UIStyle.EARTH
		Tone.GOOD:
			return Color("4f7a3a")
		Tone.DANGER:
			return UIStyle.BURNT_DEEP.darkened(0.1)
		Tone.CUSTOM:
			return accent
	return UIStyle.BURNT


## A plaque's second line: dim cream on the dark plaques, full cream on the
## bright orange one and on one lit up by focus, where dim cream vanished.
static func subtitle_colour(base: Color, glow: float, off: bool) -> Color:
	if off:
		return UIStyle.CREAM_DIM.darkened(0.35)
	return UIStyle.CREAM_DIM.lerp(UIStyle.CREAM, 1.0 if base == UIStyle.BURNT else glow)


## Simulates a press for keys: the squash and spring, then pressed.
func press_by_key() -> void:
	if disabled:
		return
	UIFeel.press(self)
	pressed.emit()


func _draw() -> void:
	var down := get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED] and not disabled
	var face := FeelButton.paint_plaque(self, size, base_colour(), _hover, _shine, 1.0 if down else 0.0, disabled, attention)
	if face_only:
		return
	var notch := minf(14.0, size.y * 0.26)
	var col := UIStyle.CREAM if not disabled else UIStyle.CREAM_DIM.darkened(0.3)
	var kw := UIStyle.keycap_width(key_text) + 10.0 if key_text != "" else 0.0
	var f := UIStyle.display_font(800)
	var px := font_px if font_px > 0 else clampi(int(face.size.y * 0.38), 14, 22)
	var room := face.size.x - notch * 2.0 - kw - 8.0
	while px > 11 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	var cx := face.position.x + notch + room * 0.5 + 4.0
	var cy := face.get_center().y - (7.0 if subtitle != "" else 0.0) - 1.0
	UIStyle.draw_text_centered(self, f, Vector2(cx, cy), text, px, col, 4)
	if subtitle != "":
		UIStyle.draw_text_centered(self, UIStyle.body_bold(), Vector2(cx, cy + 17), subtitle, 12, FeelButton.subtitle_colour(base_colour(), _hover, disabled), 0 if disabled else 3)
	if key_text != "":
		var kwi := UIStyle.keycap_width(key_text)
		UIStyle.draw_keycap(self, Rect2(Vector2(face.end.x - notch - kwi - 2.0, face.get_center().y - 11.0), Vector2(kwi, 21)), key_text)


## Paints the carved plaque on [param ci] (any control: FeelButton,
## PlaqueButton and MenuPlaque share it) and returns the face's rect, where
## the label goes. [param hover] and [param shine] run 0..1; [param down]
## 1 pushes the face onto its lip.
static func paint_plaque(ci: CanvasItem, sz: Vector2, base: Color, hover: float, shine: float, down: float, disabled: bool, attention: bool = false) -> Rect2:
	var r := Rect2(Vector2.ZERO, sz)
	var notch := minf(14.0, sz.y * 0.26)
	var lip := 4.0
	var face := Rect2(r.position, Vector2(r.size.x, r.size.y - lip))
	face.position.y += (lip - 1.0) * down
	if disabled:
		base = UIStyle.CHARCOAL_3
	# Glow: hover, or a slow breath when it's the thing to press next.
	var glow := 0.0 if disabled else 0.55 * hover
	if attention and not disabled:
		glow = maxf(glow, 0.35 + 0.3 * (0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)))
	if glow > 0.01:
		UIStyle.draw_ribbon(ci, face.grow(3.0 + 3.0 * glow), Color(UIStyle.GOLD, 0.45 * glow), notch + 3.0)
	# The lip the face sits on, then the face.
	var lip_r := Rect2(r.position + Vector2(0, lip), face.size)
	UIStyle.draw_ribbon(ci, lip_r.grow(1), UIStyle.INK, notch)
	UIStyle.draw_ribbon(ci, lip_r.grow(-1), base.darkened(0.55), notch - 1.0)
	UIStyle.draw_ribbon(ci, face.grow(1), UIStyle.INK, notch)
	var fill := base.lightened(0.12 * hover).darkened(0.08 * down)
	var inner := face.grow(-2)
	UIStyle.draw_ribbon(ci, inner, fill, notch - 1.0)
	var clip := UIFeel.ribbon_points(inner, notch - 1.0)
	# Gloss on the top half and a darker belly, clipped to the plaque.
	var gloss := PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), Vector2(inner.end.x, inner.position.y + inner.size.y * 0.45), Vector2(inner.position.x, inner.position.y + inner.size.y * 0.45)])
	for poly in Geometry2D.intersect_polygons(gloss, clip):
		ci.draw_colored_polygon(poly, Color(1, 1, 1, 0.1 + 0.06 * hover))
	var belly := PackedVector2Array([Vector2(inner.position.x, inner.end.y - 5), Vector2(inner.end.x, inner.end.y - 5), inner.end, Vector2(inner.position.x, inner.end.y)])
	for poly in Geometry2D.intersect_polygons(belly, clip):
		ci.draw_colored_polygon(poly, Color(0, 0, 0, 0.18))
	if inner.size.x > notch * 2.0 + 8.0:
		ci.draw_texture_rect(UIStyle.grain(), Rect2(inner.position + Vector2(notch, 2), inner.size - Vector2(notch * 2.0, 4)), true, Color(1, 0.9, 0.75, 0.06))
	# Gold edge when hovered.
	if hover > 0.01 and not disabled:
		var pts := clip.duplicate()
		pts.append(clip[0])
		ci.draw_polyline(pts, Color(UIStyle.GOLD, 0.85 * hover), 1.5, true)
	UIFeel.draw_shine(ci, clip, shine, 0.26)
	return face
