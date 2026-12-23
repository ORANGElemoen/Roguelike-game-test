class_name NextMovePlate
extends Control
## Compact "next move" plate under the route progress: name, type icons,
## costs and points. Small on purpose so the mountain stays the focus.

var _beat: BeatDefinition
## Extra Grip the hazard costs now (a major challenge rule).
var _hazard_bonus: int = 0
var _show: float = 1.0:
	set(v):
		_show = v
		modulate.a = v


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(300, 64)


func show_beat(beat: BeatDefinition, hazard_bonus: int = 0) -> void:
	_beat = beat
	_hazard_bonus = hazard_bonus
	visible = beat != null
	if beat != null:
		# Grow to fit the longest line (a hazard's name and kind, or its
		# chips), so nothing is cut off at the right edge.
		size.x = maxf(MIN_W, _needed_width())
	queue_redraw()


const MIN_W := 300.0


func _tag() -> String:
	if _beat.is_rest():
		return "Resting ledge"
	if _beat.has_hazard():
		var tag := "Hazard: %s" % _beat.hazard_name
		if _beat.hazard_keyword() != "":
			tag += " (%s)" % _beat.hazard_keyword()
		return tag
	if _beat.is_difficult:
		return "Difficult" + (", dangerous" if _beat.is_dangerous else "")
	return "Move"


func _chips() -> Array:
	if _beat.is_rest():
		return [[HudIcon.Kind.STAMINA, "+%d" % _beat.stamina_restore, UIStyle.STAMINA], [HudIcon.Kind.GRIP, "+%d" % _beat.grip_restore, UIStyle.GRIP]]
	var out: Array = [[HudIcon.Kind.STAMINA, "-%d" % _beat.stamina_cost, UIStyle.STAMINA], [HudIcon.Kind.GRIP, "-%d" % _beat.grip_cost, UIStyle.GRIP]]
	if _beat.has_hazard():
		out.append([HudIcon.Kind.HAZARD, "%s if unprepared" % _beat.hit_short(_beat.hazard_severity + _hazard_bonus), UIStyle.BAD])
	out.append([HudIcon.Kind.SCORE, "%d pts" % _beat.base_points, UIStyle.SANDSTONE_LIGHT])
	return out


func _needed_width() -> float:
	var f := UIStyle.body_heavy()
	var w := 56.0 + f.get_string_size("NEXT MOVE  ·  " + _tag().to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	w = maxf(w, 56.0 + UIStyle.display_font(800).get_string_size(_beat.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
	var x := 56.0
	for c in _chips():
		x += 22.0 + f.get_string_size(c[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	return maxf(w, x) + 12.0


func _draw() -> void:
	if _beat == null:
		return
	var r := Rect2(Vector2.ZERO, size)
	UIStyle.draw_panel(self, r, 9, UIStyle.CHARCOAL, false)
	var accent := UIStyle.SANDSTONE
	var kind := HudIcon.Kind.MOVE
	if _beat.is_rest():
		accent = UIStyle.STAMINA
		kind = HudIcon.Kind.REST
	elif _beat.has_hazard():
		accent = UIStyle.BAD
		kind = HudIcon.Kind.HAZARD
	elif _beat.is_difficult:
		accent = UIStyle.BURNT
		kind = HudIcon.Kind.DIFFICULT
	draw_rect(Rect2(4, 6, 4, size.y - 12), accent)
	draw_circle(Vector2(30, 32), 17, UIStyle.INK)
	draw_circle(Vector2(30, 32), 15, accent.darkened(0.45))
	HudIcon.paint(self, kind, Vector2(30, 32), 20, accent.lightened(0.35))
	draw_string(UIStyle.body_heavy(), Vector2(56, 20), "NEXT MOVE  ·  " + _tag().to_upper(), HORIZONTAL_ALIGNMENT_LEFT, size.x - 64, 11, UIStyle.CREAM_DIM)
	draw_string(UIStyle.display_font(800), Vector2(56, 39), _beat.display_name, HORIZONTAL_ALIGNMENT_LEFT, size.x - 64, 16, UIStyle.CREAM)
	var x := 56.0
	for c in _chips():
		x = _chip(x, 55.0, c[0], c[1], c[2])


func _chip(x: float, y: float, kind: HudIcon.Kind, text: String, col: Color) -> float:
	HudIcon.paint(self, kind, Vector2(x + 6, y - 4), 12, col)
	draw_string(UIStyle.body_heavy(), Vector2(x + 15, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UIStyle.CREAM)
	return x + 22 + UIStyle.body_heavy().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
