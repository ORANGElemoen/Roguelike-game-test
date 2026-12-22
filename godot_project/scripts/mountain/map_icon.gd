class_name MapIcon
extends RefCounted
## Code-drawn icons and colours for route points on the mountain map.
## Placeholder art like the card illustrations: swap for painted icons later.

## The base camp below Act I (not a MapNode kind).
const BASE := -1


static func colour(kind: int) -> Color:
	match kind:
		MapNode.Kind.CLIMB:
			return UIStyle.SANDSTONE
		MapNode.Kind.TECHNICAL:
			return Color("d6493a")
		MapNode.Kind.REST_CAMP:
			return UIStyle.STAMINA
		MapNode.Kind.SUPPLY_CACHE:
			return Color("7fae5a")
		MapNode.Kind.CRUX:
			return UIStyle.GOLD
		MapNode.Kind.SHOP:
			return Color("c9783a")
		MapNode.Kind.EVENT:
			return Color("9b7fc4")
	return UIStyle.BURNT


## Draws the icon for [param kind] centred on [param c], [param s] px across.
static func paint(ci: CanvasItem, kind: int, c: Vector2, s: float, col: Color) -> void:
	var u := s / 24.0
	match kind:
		MapNode.Kind.CLIMB:
			_peak(ci, c + Vector2(0, 2) * u, 10 * u, 9 * u, col)
		MapNode.Kind.TECHNICAL:
			_peak(ci, c + Vector2(-3, 3) * u, 8 * u, 11 * u, col)
			_peak(ci, c + Vector2(5, 3) * u, 5 * u, 7 * u, col.darkened(0.15))
			# A small bolt: harder line.
			ci.draw_polyline(PackedVector2Array([c + Vector2(7, -12) * u, c + Vector2(2, -6) * u, c + Vector2(6, -5) * u, c + Vector2(1, 1) * u]), UIStyle.GOLD, 2.0 * u, true)
		MapNode.Kind.REST_CAMP, BASE:
			var tent := PackedVector2Array([c + Vector2(0, -9) * u, c + Vector2(10, 8) * u, c + Vector2(-10, 8) * u])
			ci.draw_colored_polygon(tent, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -2) * u, c + Vector2(3.5, 8) * u, c + Vector2(-3.5, 8) * u]), UIStyle.INK)
			ci.draw_line(c + Vector2(-11, 8) * u, c + Vector2(11, 8) * u, col, 1.6 * u)
		MapNode.Kind.SUPPLY_CACHE:
			var r := Rect2(c - Vector2(8, 7) * u, Vector2(16, 14) * u)
			ci.draw_rect(r, col)
			ci.draw_rect(r, UIStyle.INK, false, 1.4 * u)
			ci.draw_line(r.position, r.end, UIStyle.INK, 1.4 * u)
			ci.draw_line(Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), UIStyle.INK, 1.4 * u)
		MapNode.Kind.CRUX:
			_peak(ci, c + Vector2(0, 4) * u, 11 * u, 11 * u, col)
			ci.draw_line(c + Vector2(0, -7) * u, c + Vector2(0, -13) * u, UIStyle.CREAM, 1.6 * u)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -13) * u, c + Vector2(7, -11) * u, c + Vector2(0, -9) * u]), UIStyle.BURNT)
		MapNode.Kind.SHOP:
			# A trader's pack with a coin.
			var bag := PackedVector2Array([c + Vector2(-8, -4) * u, c + Vector2(8, -4) * u, c + Vector2(10, 9) * u, c + Vector2(-10, 9) * u])
			ci.draw_colored_polygon(bag, col)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-5, -4) * u, c + Vector2(-3, -10) * u, c + Vector2(3, -10) * u, c + Vector2(5, -4) * u]), col, 1.8 * u, true)
			ci.draw_circle(c + Vector2(0, 3) * u, 4 * u, UIStyle.GOLD)
			ci.draw_circle(c + Vector2(0, 3) * u, 2 * u, UIStyle.GOLD.darkened(0.3))
		MapNode.Kind.EVENT:
			# A question mark.
			var f := UIStyle.display_font(900)
			var fs := int(maxf(20.0 * u, 8.0))
			var sz := f.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			ci.draw_string(f, c + Vector2(-sz.x * 0.5, fs * 0.36), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		_:
			ci.draw_circle(c, 6 * u, col)


## A mountain peak with a snow cap.
static func _peak(ci: CanvasItem, base_centre: Vector2, half_w: float, h: float, col: Color) -> void:
	var top := base_centre + Vector2(0, -h)
	ci.draw_colored_polygon(PackedVector2Array([top, base_centre + Vector2(half_w, h * 0.55), base_centre + Vector2(-half_w, h * 0.55)]), col)
	var k := 0.35
	ci.draw_colored_polygon(PackedVector2Array([top, top + Vector2(half_w * k, h * 1.55 * k), top + Vector2(0, h * 1.2 * k), top + Vector2(-half_w * k, h * 1.55 * k)]), UIStyle.CREAM)
