class_name ColourMarks
extends RefCounted
## Colour-blind help (v0.2, GameSettings.colour_blind): a shape beside each
## outcome word so PERFECT, SLIP and FALL read without their colours, and a
## pattern on the Grip (diagonal stripes) and Stamina (dots) bars so the
## two bars differ by more than orange and blue.
##
## Shapes: PERFECT a star, a clean move a tick, SLIP a down triangle, FALL a
## cross, a rest a ring, the safer route a diamond.

enum Mark { NONE, STAR, TICK, DOWN, UP, CROSS, RING, DIAMOND }


static func on() -> bool:
	return GameSettings.colour_blind


## The shape for a move's outcome.
static func for_outcome(outcome: int) -> Mark:
	match outcome:
		BeatResolution.Outcome.PERFECT:
			return Mark.STAR
		BeatResolution.Outcome.SUCCESS:
			return Mark.TICK
		BeatResolution.Outcome.SLIP:
			return Mark.DOWN
		BeatResolution.Outcome.FALL:
			return Mark.CROSS
		BeatResolution.Outcome.REST:
			return Mark.RING
		BeatResolution.Outcome.SAFE:
			return Mark.DIAMOND
	return Mark.NONE


## Draws [param mark] centred on [param c], [param r] across from the
## middle, in [param color] with a dark outline so it reads on rock and paper.
static func draw(ci: CanvasItem, mark: Mark, c: Vector2, r: float, color: Color) -> void:
	var dark := Color(0.06, 0.04, 0.03, 0.9 * color.a)
	var w := maxf(2.0, r * 0.38)
	match mark:
		Mark.STAR:
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI * 0.5 + i * PI / 5.0
				pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
			_outlined(ci, pts, color, dark, w * 0.5)
		Mark.TICK:
			var pts := PackedVector2Array([c + Vector2(-r * 0.8, 0.0), c + Vector2(-r * 0.2, r * 0.6), c + Vector2(r * 0.85, -r * 0.65)])
			ci.draw_polyline(pts, dark, w + 3.0, true)
			ci.draw_polyline(pts, color, w, true)
		Mark.DOWN, Mark.UP:
			var s := 1.0 if mark == Mark.DOWN else -1.0
			_outlined(ci, PackedVector2Array([c + Vector2(-r, -r * 0.7 * s), c + Vector2(r, -r * 0.7 * s), c + Vector2(0, r * 0.9 * s)]), color, dark, w * 0.5)
		Mark.CROSS:
			for d in [Vector2(r, r), Vector2(r, -r)]:
				ci.draw_line(c - d * 0.8, c + d * 0.8, dark, w + 3.0, true)
			for d in [Vector2(r, r), Vector2(r, -r)]:
				ci.draw_line(c - d * 0.8, c + d * 0.8, color, w, true)
		Mark.RING:
			ci.draw_arc(c, r * 0.75, 0.0, TAU, 24, dark, w + 3.0, true)
			ci.draw_arc(c, r * 0.75, 0.0, TAU, 24, color, w, true)
		Mark.DIAMOND:
			_outlined(ci, PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.8, 0), c + Vector2(0, r), c + Vector2(-r * 0.8, 0)]), color, dark, w * 0.5)


static func _outlined(ci: CanvasItem, pts: PackedVector2Array, color: Color, dark: Color, ow: float) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, dark, ow * 2.0 + 2.0, true)
	ci.draw_colored_polygon(pts, color)


## Grip's pattern: diagonal stripes across [param rect], or Stamina's
## (when [param stamina]) rows of dots. Light, so the fill still shows.
static func draw_bar_pattern(ci: CanvasItem, rect: Rect2, stamina: bool) -> void:
	if rect.size.x < 2.0 or rect.size.y < 2.0:
		return
	if stamina:
		# One row of dots along the middle (two rows on a tall bar).
		var rows := 1 if rect.size.y < 18.0 else 2
		var rad := maxf(1.5, rect.size.y / rows * 0.2)
		var step := maxf(6.0, rect.size.y / rows * 0.95)
		for row in rows:
			var y := rect.position.y + rect.size.y * (row + 0.5) / rows
			var x := rect.position.x + step * (0.5 if row % 2 == 0 else 1.0)
			while x < rect.end.x - rad:
				ci.draw_circle(Vector2(x, y), rad, Color(0.05, 0.03, 0.02, 0.5))
				x += step
		return
	var gap := maxf(7.0, rect.size.y * 0.8)
	var x0 := rect.position.x - rect.size.y
	while x0 < rect.end.x:
		var a := Vector2(x0, rect.end.y)
		var b := Vector2(x0 + rect.size.y, rect.position.y)
		# Clip the stripe to the bar.
		if a.x < rect.position.x:
			a = Vector2(rect.position.x, rect.end.y - (rect.position.x - a.x))
		if b.x > rect.end.x:
			b = Vector2(rect.end.x, rect.position.y + (b.x - rect.end.x))
		if b.x > a.x:
			ci.draw_line(a, b, Color(0.05, 0.03, 0.02, 0.42), maxf(2.0, rect.size.y * 0.18), true)
		x0 += gap
