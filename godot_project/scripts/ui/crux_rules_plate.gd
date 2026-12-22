class_name CruxRulesPlate
extends Control
## A major challenge's special rules in the climbing view (left, under the
## NextMovePlate): a gold "MAJOR CHALLENGE" band and one line per rule, like
## a boss's banner. Shifting Seracs adds how much harder hazards hit now.
## Hidden on every other section.

const W := 300.0
const LINE_H := 34.0

var _rules: Array[CruxRule] = []
var _hazard_bonus: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func setup(route: RouteDefinition) -> void:
	_rules = route.rules.duplicate() if route != null else []
	_hazard_bonus = 0
	visible = not _rules.is_empty()
	_resize()


## Extra Grip every hazard costs now (Shifting Seracs).
func set_hazard_bonus(bonus: int) -> void:
	if bonus == _hazard_bonus:
		return
	_hazard_bonus = bonus
	_resize()


func has_rules() -> bool:
	return not _rules.is_empty()


func _resize() -> void:
	var lines := _rules.size() + (1 if _hazard_bonus > 0 else 0)
	size = Vector2(W, 30 + LINE_H * lines + 6)
	queue_redraw()


func _draw() -> void:
	if _rules.is_empty():
		return
	var r := Rect2(Vector2.ZERO, size)
	UIStyle.draw_panel(self, r, 9, UIStyle.CHARCOAL, false)
	draw_rect(Rect2(4, 6, 4, size.y - 12), UIStyle.GOLD)
	HudIcon.paint(self, HudIcon.Kind.FLAG, Vector2(24, 16), 14, UIStyle.GOLD)
	draw_string(UIStyle.body_heavy(), Vector2(38, 21), "MAJOR CHALLENGE  ·  SPECIAL RULES", HORIZONTAL_ALIGNMENT_LEFT, W - 46, 11, UIStyle.GOLD)
	var y := 30.0
	for rule in _rules:
		draw_string(UIStyle.display_font(800), Vector2(18, y + 14), rule.display_name, HORIZONTAL_ALIGNMENT_LEFT, W - 26, 15, UIStyle.CREAM)
		draw_string(UIStyle.body_bold(), Vector2(18, y + 29), rule.short_text, HORIZONTAL_ALIGNMENT_LEFT, W - 26, 12, UIStyle.CREAM_DIM)
		y += LINE_H
	if _hazard_bonus > 0:
		HudIcon.paint(self, HudIcon.Kind.HAZARD, Vector2(24, y + 16), 14, UIStyle.BAD)
		draw_string(UIStyle.body_heavy(), Vector2(38, y + 21), "Hazards now hit %d harder" % _hazard_bonus, HORIZONTAL_ALIGNMENT_LEFT, W - 46, 13, Color("ff9a7a"))
