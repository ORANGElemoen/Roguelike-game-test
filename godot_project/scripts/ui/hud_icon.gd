@tool
class_name HudIcon
extends Control
## Small code-drawn icons for resources and beat types, so the HUD reads at a
## glance without text. Call HudIcon.paint() from any _draw to reuse them.

enum Kind {
	GRIP,
	STAMINA,
	MOMENTUM,
	SCORE,
	MULTIPLIER,
	HAZARD,
	REST,
	DIFFICULT,
	LOCK,
	UNLOCK,
	WARD,
	MOVE,
	FLAG,
	ARROW_UP,
	SUPPLIES,
}

@export var kind: Kind = Kind.GRIP:
	set(value):
		kind = value
		queue_redraw()
@export var color: Color = Color.WHITE:
	set(value):
		color = value
		queue_redraw()


func _draw() -> void:
	paint(self, kind, size * 0.5, minf(size.x, size.y), color)


## Draws icon [param k] centred on [param c], [param s] pixels across.
static func paint(ci: CanvasItem, k: Kind, c: Vector2, s: float, col: Color) -> void:
	var u := s / 24.0  # icons are designed on a 24 px grid
	var dark := Color(0.08, 0.05, 0.04, 0.85)
	match k:
		Kind.GRIP:
			# Chalked hand on a hold.
			ci.draw_circle(c + Vector2(0, 4) * u, 6.5 * u, col)
			for i in 4:
				var x := (-6.0 + i * 4.0) * u
				var h := (7.0 + (2.0 if i == 1 or i == 2 else 0.0)) * u
				var r := Rect2(c + Vector2(x - 1.6 * u, -h + 1.0 * u), Vector2(3.4 * u, h + 2.0 * u))
				ci.draw_style_box(UIStyle.box(col, int(1.7 * u)), r)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-7, 3) * u, c + Vector2(-10.5, -1.5) * u, c + Vector2(-8.5, -3) * u, c + Vector2(-5, 1) * u]), col)
			ci.draw_line(c + Vector2(-9, 10) * u, c + Vector2(9, 10) * u, col.darkened(0.4), 2.0 * u, true)
		Kind.STAMINA:
			# Droplet.
			var pts := PackedVector2Array()
			pts.append(c + Vector2(0, -10.5) * u)
			for i in 13:
				var a := PI * (-0.15 + 1.3 * float(i) / 12.0)
				pts.append(c + Vector2(cos(a), sin(a)) * 7.0 * u + Vector2(0, 3) * u)
			ci.draw_colored_polygon(pts, col)
			ci.draw_arc(c + Vector2(0, 3) * u, 4.2 * u, PI * 0.95, PI * 1.45, 6, Color(1, 1, 1, 0.55), 1.6 * u, true)
		Kind.MOMENTUM:
			# Double chevron climbing upwards.
			for i in 2:
				var y := (2.0 - i * 7.0) * u
				ci.draw_polyline(PackedVector2Array([c + Vector2(-8 * u, y + 5 * u), c + Vector2(0, y - 3 * u), c + Vector2(8 * u, y + 5 * u)]), col, 3.6 * u, true)
		Kind.SCORE:
			# Peak with a summit flag.
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-11, 9) * u, c + Vector2(-1, -5) * u, c + Vector2(3, 0) * u, c + Vector2(6, -3) * u, c + Vector2(11, 9) * u]), col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-1, -5) * u, c + Vector2(-4, -1) * u, c + Vector2(-1.5, -2) * u, c + Vector2(1, 0) * u, c + Vector2(3, 0) * u]), Color(1, 1, 1, 0.6))
			ci.draw_line(c + Vector2(-1, -5) * u, c + Vector2(-1, -11) * u, col, 1.4 * u, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-1, -11) * u, c + Vector2(5, -9.5) * u, c + Vector2(-1, -8) * u]), col)
		Kind.MULTIPLIER:
			# Flame.
			var flame := PackedVector2Array([
				c + Vector2(0, -11) * u, c + Vector2(4, -5) * u, c + Vector2(6, -7) * u, c + Vector2(8, 0) * u,
				c + Vector2(6, 7) * u, c + Vector2(0, 10) * u, c + Vector2(-6, 7) * u, c + Vector2(-8, 0) * u,
				c + Vector2(-5, -4) * u, c + Vector2(-3, -1) * u])
			ci.draw_colored_polygon(flame, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -2) * u, c + Vector2(3, 3) * u, c + Vector2(2, 7) * u, c + Vector2(-2, 7) * u, c + Vector2(-3, 3) * u]), Color(1, 0.95, 0.7, 0.85))
		Kind.HAZARD:
			# Falling rocks inside a warning triangle.
			var tri := PackedVector2Array([c + Vector2(0, -11) * u, c + Vector2(11, 9) * u, c + Vector2(-11, 9) * u])
			ci.draw_colored_polygon(tri, col)
			ci.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), dark, 1.2 * u, true)
			ci.draw_line(c + Vector2(0, -4) * u, c + Vector2(0, 2.5) * u, dark, 2.6 * u, true)
			ci.draw_circle(c + Vector2(0, 6) * u, 1.5 * u, dark)
		Kind.REST:
			# Tent with a little fire.
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-11, 8) * u, c + Vector2(-2, -8) * u, c + Vector2(7, 8) * u]), col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-2, 8) * u, c + Vector2(-2, -1) * u, c + Vector2(2, 8) * u]), dark)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(8, 8) * u, c + Vector2(10, 2) * u, c + Vector2(12, 8) * u]), UIStyle.BURNT)
		Kind.DIFFICULT:
			# Steep bolt.
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(2, -11) * u, c + Vector2(-7, 2) * u, c + Vector2(-1, 2) * u, c + Vector2(-3, 11) * u, c + Vector2(7, -2) * u, c + Vector2(1, -2) * u]), col)
		Kind.LOCK, Kind.UNLOCK:
			var body := Rect2(c + Vector2(-7, -1) * u, Vector2(14, 11) * u)
			if k == Kind.LOCK:
				ci.draw_arc(c + Vector2(0, -2) * u, 4.5 * u, PI, TAU, 10, col, 2.4 * u, true)
			else:
				ci.draw_arc(c + Vector2(4, -4) * u, 4.5 * u, PI, TAU * 0.98, 10, col, 2.4 * u, true)
			ci.draw_style_box(UIStyle.box(col, int(2 * u)), body)
			ci.draw_circle(c + Vector2(0, 3.5) * u, 1.6 * u, dark)
		Kind.WARD:
			# Shield.
			var sh := PackedVector2Array([c + Vector2(0, -11) * u, c + Vector2(9, -7) * u, c + Vector2(8, 2) * u, c + Vector2(0, 11) * u, c + Vector2(-8, 2) * u, c + Vector2(-9, -7) * u])
			ci.draw_colored_polygon(sh, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8) * u, c + Vector2(6, -5) * u, c + Vector2(5, 1) * u, c + Vector2(0, 7) * u]), Color(1, 1, 1, 0.3))
		Kind.MOVE:
			# A hold.
			ci.draw_circle(c, 7.5 * u, col)
			ci.draw_circle(c + Vector2(-2, -2) * u, 3 * u, Color(1, 1, 1, 0.35))
		Kind.FLAG:
			ci.draw_line(c + Vector2(-6, 11) * u, c + Vector2(-6, -11) * u, col, 2.2 * u, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -11) * u, c + Vector2(9, -6) * u, c + Vector2(-6, -1) * u]), col)
		Kind.SUPPLIES:
			# A wooden crate with a rope handle.
			var box := Rect2(c + Vector2(-9, -5) * u, Vector2(18, 14) * u)
			ci.draw_style_box(UIStyle.box(col, int(2 * u)), box)
			ci.draw_rect(Rect2(box.position + Vector2(1.5, 1.5) * u, Vector2(15, 3) * u), Color(1, 1, 1, 0.3))
			ci.draw_line(box.position + Vector2(2, 6) * u, box.end - Vector2(2, 2) * u, dark, 1.6 * u, true)
			ci.draw_line(Vector2(box.end.x - 2 * u, box.position.y + 6 * u), Vector2(box.position.x + 2 * u, box.end.y - 2 * u), dark, 1.6 * u, true)
			ci.draw_arc(c + Vector2(0, -5) * u, 4 * u, PI, TAU, 10, col, 2 * u, true)
		Kind.ARROW_UP:
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -11) * u, c + Vector2(9, -1) * u, c + Vector2(3, -1) * u, c + Vector2(3, 10) * u, c + Vector2(-3, 10) * u, c + Vector2(-3, -1) * u, c + Vector2(-9, -1) * u]), col)
