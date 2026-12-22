class_name MapLegend
extends Control
## A small key to the route point icons (bottom left of the map).

const KINDS := [MapNode.Kind.CLIMB, MapNode.Kind.TECHNICAL, MapNode.Kind.REST_CAMP, MapNode.Kind.SUPPLY_CACHE, MapNode.Kind.SHOP, MapNode.Kind.EVENT, MapNode.Kind.CRUX]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(200, 34 + KINDS.size() * 24)


func _draw() -> void:
	UIStyle.draw_panel(self, Rect2(Vector2.ZERO, size), 10, UIStyle.CHARCOAL, false)
	draw_string(UIStyle.body_heavy(), Vector2(14, 22), "ROUTE POINTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UIStyle.SANDSTONE_LIGHT)
	for i in KINDS.size():
		var k: int = KINDS[i]
		var c := Vector2(26, 42 + i * 24)
		var col := MapIcon.colour(k)
		draw_circle(c, 10, UIStyle.INK)
		draw_circle(c, 9, col.darkened(0.25))
		MapIcon.paint(self, k, c, 13, UIStyle.CREAM)
		draw_string(UIStyle.body_bold(), Vector2(44, c.y + 5), MapNode.name_of(k), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIStyle.CREAM)
