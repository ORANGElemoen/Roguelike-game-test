class_name UIFeel
extends RefCounted
## Shared motion for buttons and cards (UI and game feel pass, 26 Dec 2026):
## a hover that leans in, a press that squashes and springs back, and a
## shine that sweeps across. Every button in the game uses the same timings,
## so a press feels the same on the menu, the map and the climb.

const HOVER_SCALE := 1.04
const PRESS_SCALE := 0.94
const HOVER_TIME := 0.12
const SPRING_TIME := 0.28


## Turns hover and press motion on for [param c]: it scales about its
## centre, so its place in a layout never moves. [param pressed_signal] is
## the button's own "pressed" or "button_down"; leave empty to wire presses
## yourself with [method press].
static func attach(c: Control, hover_sound: bool = true) -> void:
	c.resized.connect(func() -> void: c.pivot_offset = c.size * 0.5)
	c.pivot_offset = c.size * 0.5
	c.mouse_entered.connect(func() -> void:
		if not _disabled(c):
			hover(c, true)
			if hover_sound:
				MenuSounds.play(&"hover"))
	c.mouse_exited.connect(func() -> void: hover(c, false))
	if c is BaseButton:
		(c as BaseButton).button_down.connect(func() -> void: squash(c))
		(c as BaseButton).button_up.connect(func() -> void: spring(c))


static func _disabled(c: Control) -> bool:
	if c is BaseButton:
		return (c as BaseButton).disabled
	return bool(c.get("disabled")) if "disabled" in c else false


static func _tween(c: Control, key: StringName) -> Tween:
	var old: Tween = c.get_meta(key) if c.has_meta(key) else null
	if old != null and old.is_valid():
		old.kill()
	if not c.is_inside_tree():
		return null
	var tw := c.create_tween()
	c.set_meta(key, tw)
	return tw


## Leans [param c] in (or back) under the pointer.
static func hover(c: Control, on: bool) -> void:
	var tw := _tween(c, &"_feel_scale")
	var to := Vector2.ONE * (HOVER_SCALE if on else 1.0)
	if tw == null:
		c.scale = to
		return
	tw.tween_property(c, "scale", to, HOVER_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## The press itself: a quick squash.
static func squash(c: Control) -> void:
	var tw := _tween(c, &"_feel_scale")
	if tw == null:
		return
	tw.tween_property(c, "scale", Vector2(PRESS_SCALE + 0.02, PRESS_SCALE), 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Springs back after a press, a touch past rest and settling.
static func spring(c: Control) -> void:
	var tw := _tween(c, &"_feel_scale")
	if tw == null:
		return
	var rest := HOVER_SCALE if c.get_global_rect().has_point(c.get_global_mouse_position()) else 1.0
	tw.tween_property(c, "scale", Vector2.ONE * rest, SPRING_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A whole press (keys and code): squash, then spring.
static func press(c: Control) -> void:
	var tw := _tween(c, &"_feel_scale")
	if tw == null:
		return
	tw.tween_property(c, "scale", Vector2(PRESS_SCALE + 0.02, PRESS_SCALE), 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, SPRING_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A pop for something that just changed (a number, a badge): grows and
## settles back.
static func pop(c: CanvasItem, amount: float = 0.18, time: float = 0.3) -> void:
	if not (c is Control or c is Node2D) or not c.is_inside_tree():
		return
	var tw := c.create_tween()
	c.set("scale", Vector2.ONE * (1.0 + amount))
	tw.tween_property(c, "scale", Vector2.ONE, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A soft diagonal shine across [param clip] (a polygon, e.g. a ribbon's
## outline) at [param t]: 0..1 sweeps left to right; outside that nothing
## draws. Three bands of rising and falling light, clipped to the shape.
static func draw_shine(ci: CanvasItem, clip: PackedVector2Array, t: float, strength: float = 0.22) -> void:
	if t <= 0.0 or t >= 1.0 or clip.size() < 3:
		return
	var r := Rect2(clip[0], Vector2.ZERO)
	for p in clip:
		r = r.expand(p)
	var w := r.size.y * 0.9
	var slant := r.size.y * 0.55
	var x := lerpf(r.position.x - w - slant, r.end.x + w, t)
	var bands := [[0.0, 0.25, 0.4], [0.25, 0.75, 1.0], [0.75, 1.0, 0.4]]
	for bd in bands:
		var a: float = x + w * float(bd[0])
		var b: float = x + w * float(bd[1])
		var band := PackedVector2Array([Vector2(a, r.end.y), Vector2(a + slant, r.position.y), Vector2(b + slant, r.position.y), Vector2(b, r.end.y)])
		for poly in Geometry2D.intersect_polygons(band, clip):
			if poly.size() >= 3:
				ci.draw_colored_polygon(poly, Color(1, 1, 1, strength * float(bd[2])))


## The outline [method UIStyle.draw_ribbon] draws for [param rect].
static func ribbon_points(rect: Rect2, notch: float) -> PackedVector2Array:
	var y0 := rect.position.y
	var y1 := rect.end.y
	var ym := (y0 + y1) * 0.5
	var x0 := rect.position.x
	var x1 := rect.end.x
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1 - notch, ym), Vector2(x1, y1), Vector2(x0, y1), Vector2(x0 + notch, ym)])
