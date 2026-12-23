class_name StoryArt
extends RefCounted
## Code-drawn placeholders for the story panels until Orange's paintings
## arrive (prompts in documentation/LORE_INTEGRATION.md). Each scene gets a
## sky, Old Tally's three bands and one clue to where it is: a window for
## the cottage and Juniper House, the red register box for the summit, the
## inn at dawn for being sent down.


static func draw_placeholder(ci: CanvasItem, r: Rect2, art: StringName) -> void:
	var name := String(art)
	var summit := name.begins_with("summit")
	var dawn := name.begins_with("sent_down") or name.ends_with("inn_door")
	var top := Color("1b2c63") if summit else (Color("3d4f86") if dawn else Color("3f74c4"))
	var horizon := Color("efc1b4") if summit else (Color("f2b98d") if dawn else Color("f3cf9e"))
	UIStyle.draw_vgradient(ci, r, top, horizon)
	if summit:
		_draw_summit(ci, r)
	else:
		_draw_mountain(ci, r, 1.0)
	if name.begins_with("opening_1") or name.begins_with("opening_3") or name.begins_with("juniper"):
		_draw_window(ci, r)
	if name.begins_with("juniper"):
		_draw_armchair(ci, r)
	if dawn:
		_draw_inn(ci, r)
	if name.begins_with("opening_1"):
		_draw_box(ci, r.position + r.size * Vector2(0.5, 0.86), r.size.x * 0.12, Color("b08a5a"))
	if name.begins_with("opening_2"):
		_draw_note(ci, r)
	if name.begins_with("opening_3"):
		_draw_watch(ci, r.position + r.size * Vector2(0.5, 0.8), r.size.y * 0.11)


static func _draw_mountain(ci: CanvasItem, r: Rect2, scale: float) -> void:
	var w := r.size.x
	var h := r.size.y
	var o := r.position
	var peak := o + Vector2(w * 0.55, h * (1.0 - 0.78 * scale))
	var base := PackedVector2Array([o + Vector2(w * 0.08, h), peak, o + Vector2(w * 0.98, h)])
	ci.draw_colored_polygon(base, Color("b8744a"))
	# Glacier band and snowy ridge.
	ci.draw_colored_polygon(PackedVector2Array([peak.lerp(base[0], 0.55), peak, peak.lerp(base[2], 0.55)]), Color("9cc3e6"))
	ci.draw_colored_polygon(PackedVector2Array([peak.lerp(base[0], 0.25), peak, peak.lerp(base[2], 0.25)]), Color("f4f1ec"))
	# Pines along the bottom.
	var x := o.x + 6.0
	while x < r.end.x:
		var ph := h * (0.08 + 0.04 * sin(x * 0.37))
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x - ph * 0.3, r.end.y), Vector2(x, r.end.y - ph), Vector2(x + ph * 0.3, r.end.y)]), Color("2f4a34"))
		x += h * 0.05


static func _draw_summit(ci: CanvasItem, r: Rect2) -> void:
	var w := r.size.x
	var h := r.size.y
	var o := r.position
	# Far ranges below, then the summit block in front.
	ci.draw_colored_polygon(PackedVector2Array([o + Vector2(0, h * 0.75), o + Vector2(w * 0.2, h * 0.62), o + Vector2(w * 0.4, h * 0.72), o + Vector2(w * 0.7, h * 0.6), o + Vector2(w, h * 0.7), o + Vector2(w, h), o + Vector2(0, h)]), Color("6a6584"))
	ci.draw_colored_polygon(PackedVector2Array([o + Vector2(w * 0.2, h), o + Vector2(w * 0.38, h * 0.7), o + Vector2(w * 0.62, h * 0.68), o + Vector2(w * 0.8, h)]), Color("e9e6f0"))
	var stake := o + Vector2(w * 0.52, h * 0.69)
	ci.draw_line(stake, stake + Vector2(0, -h * 0.12), Color("3a3a40"), 4.0)
	_draw_box(ci, stake + Vector2(-w * 0.05, -h * 0.02), w * 0.06, Color("b33a2e"))


static func _draw_window(ci: CanvasItem, r: Rect2) -> void:
	var frame := Color("4a3426")
	var t := r.size.y * 0.06
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, t)), frame)
	ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - t * 1.6), Vector2(r.size.x, t * 1.6)), frame)
	ci.draw_rect(Rect2(r.position, Vector2(t, r.size.y)), frame)
	ci.draw_rect(Rect2(r.end - Vector2(t, r.size.y), Vector2(t, r.size.y)), frame)
	ci.draw_rect(Rect2(r.position + Vector2(r.size.x * 0.5 - t * 0.35, 0), Vector2(t * 0.7, r.size.y)), frame)


static func _draw_armchair(ci: CanvasItem, r: Rect2) -> void:
	var c := Color("6b3f2a")
	var base := r.position + r.size * Vector2(0.18, 0.62)
	var s := r.size.y * 0.3
	ci.draw_rect(Rect2(base, Vector2(s * 0.9, s)), c)
	ci.draw_rect(Rect2(base + Vector2(-s * 0.12, s * 0.35), Vector2(s * 1.14, s * 0.3)), c.darkened(0.2))
	ci.draw_circle(base + Vector2(s * 0.45, -s * 0.05), s * 0.17, Color("e8e2d6"))


static func _draw_inn(ci: CanvasItem, r: Rect2) -> void:
	var w := r.size.x * 0.26
	var h := r.size.y * 0.24
	var p := r.position + Vector2(r.size.x * 0.12, r.size.y - h)
	ci.draw_rect(Rect2(p, Vector2(w, h)), Color("5a4a3e"))
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-w * 0.08, 0), p + Vector2(w * 0.5, -h * 0.5), p + Vector2(w * 1.08, 0)]), Color("3a2c24"))
	for i in 3:
		ci.draw_rect(Rect2(p + Vector2(w * (0.12 + i * 0.3), h * 0.3), Vector2(w * 0.16, h * 0.25)), Color("ffcf7a"))


static func _draw_box(ci: CanvasItem, p: Vector2, w: float, color: Color) -> void:
	ci.draw_rect(Rect2(p, Vector2(w, w * 0.55)), color)
	ci.draw_rect(Rect2(p + Vector2(-w * 0.04, -w * 0.1), Vector2(w * 1.08, w * 0.14)), color.darkened(0.25))


static func _draw_note(ci: CanvasItem, r: Rect2) -> void:
	var p := r.position + r.size * Vector2(0.3, 0.2)
	var s := r.size * Vector2(0.4, 0.62)
	ci.draw_rect(Rect2(p, s), Color("efe2c4"))
	var y := p.y + s.y * 0.15
	while y < p.y + s.y * 0.85:
		ci.draw_line(Vector2(p.x + s.x * 0.1, y), Vector2(p.x + s.x * (0.6 + 0.3 * sin(y)), y), Color("5e4636", 0.7), 2.0)
		y += s.y * 0.09
	draw_juniper(ci, p + s * Vector2(0.82, 0.82), s.x * 0.08, Color("4d6b45"))


static func _draw_watch(ci: CanvasItem, c: Vector2, rad: float) -> void:
	ci.draw_rect(Rect2(c + Vector2(-rad * 0.5, -rad * 2.2), Vector2(rad, rad * 4.4)), Color("6b4a2e"))
	ci.draw_circle(c, rad * 1.1, Color("c9a35a"))
	ci.draw_circle(c, rad * 0.9, Color("efe7d4"))
	ci.draw_line(c, c + Vector2(0, -rad * 0.7), Color("2b2b2b"), 2.0)
	ci.draw_line(c, c + Vector2(rad * 0.5, 0), Color("2b2b2b"), 2.0)
	ci.draw_line(c + Vector2(-rad * 0.6, -rad * 0.3), c + Vector2(rad * 0.2, rad * 0.6), Color(1, 1, 1, 0.8), 1.0)


## June's crest: a juniper sprig with three berries.
static func draw_juniper(ci: CanvasItem, c: Vector2, s: float, color: Color) -> void:
	ci.draw_line(c + Vector2(0, s), c + Vector2(0, -s), color, maxf(1.5, s * 0.1))
	for i in 4:
		var y := -s * 0.7 + i * s * 0.45
		ci.draw_line(c + Vector2(0, y), c + Vector2(-s * 0.45, y - s * 0.25), color, maxf(1.0, s * 0.07))
		ci.draw_line(c + Vector2(0, y), c + Vector2(s * 0.45, y - s * 0.25), color, maxf(1.0, s * 0.07))
	for b in [Vector2(-0.3, 0.55), Vector2(0.3, 0.6), Vector2(0.0, 0.8)]:
		ci.draw_circle(c + b * s, s * 0.14, Color("3d5a8a"))
	ci.draw_arc(c + Vector2(0, s * 0.05), s * 1.25, 0, TAU, 40, color, maxf(1.0, s * 0.06))


## [param count] tally marks in chalk, in fives (four strokes and the fifth
## across them), from [param at]'s x, centred on its height, [param h]
## tall. The game's name (Summit Tally) and the Summit Log's summits use it.
static func draw_tally(ci: CanvasItem, at: Vector2, h: float, k: float, count: int, alpha: float = 1.0) -> void:
	var gap := h * 0.3
	var chalk := Color(UIStyle.CREAM, 0.95 * alpha)
	var shadow := Color(0.08, 0.04, 0.03, 0.55 * alpha)
	var x0 := at.x
	var left := count
	while left > 0:
		var strokes := mini(left, 5)
		for i in mini(strokes, 4):
			var x := x0 + i * gap
			var lean := (1.5 if i % 2 == 0 else -1.0) * k
			var top := Vector2(x + lean, at.y - h * 0.5)
			var bottom := Vector2(x - lean, at.y + h * 0.5)
			ci.draw_line(top + Vector2(2, 3) * k, bottom + Vector2(2, 3) * k, shadow, 5.0 * k)
			ci.draw_line(top, bottom, chalk, 4.0 * k, true)
		if strokes == 5:
			var a := Vector2(x0 - gap * 0.5, at.y + h * 0.36)
			var b := Vector2(x0 + gap * 3.5, at.y - h * 0.36)
			ci.draw_line(a + Vector2(2, 3) * k, b + Vector2(2, 3) * k, shadow, 5.5 * k)
			ci.draw_line(a, b, Color(UIStyle.BURNT, alpha), 4.5 * k, true)
		left -= strokes
		x0 += gap * 4.0 + h * 0.45


## [param count] tally marks in chalk, centred on [param c], in rows of up
## to ten fives ([param h] tall), the newest chalking itself on as
## [param mark] goes from 0 to 1 (the last beat of the morning at the inn,
## RunOpening). Past six rows the oldest are left off.
static func draw_tally_marks(ci: CanvasItem, c: Vector2, h: float, k: float, count: int, mark: float = 1.0) -> void:
	if count <= 0:
		return
	var gap := h * 0.3
	var group_w := gap * 4.0 + h * 0.45
	var per_row := 50
	var rows := mini(ceili(count / float(per_row)), 6)
	var first := maxi(0, count - per_row * rows)
	var shown := count - first
	var row_h := h + 18.0 * k
	var top := c.y - (rows - 1) * row_h * 0.5
	for row in rows:
		var in_row := clampi(shown - row * per_row, 0, per_row)
		var groups := ceili(in_row / 5.0)
		var w := groups * group_w - h * 0.45 - gap * 0.5
		var at := Vector2(c.x - w * 0.5 + gap * 0.5, top + row * row_h)
		var newest := row == rows - 1
		var full := in_row - 1 if newest else in_row
		draw_tally(ci, at, h, k, full)
		if newest and mark > 0.0:
			var seg := _tally_mark(at, h, k, full)
			var col: Color = Color(UIStyle.BURNT) if full % 5 == 4 else Color(UIStyle.CREAM, 0.95)
			ci.draw_line(seg[0], seg[0].lerp(seg[1], mark), col, 4.0 * k, true)


## Where mark number [param i] (from 0) goes in draw_tally's layout: [top, bottom].
static func _tally_mark(at: Vector2, h: float, k: float, i: int) -> Array:
	var gap := h * 0.3
	var gx := at.x + (i / 5) * (gap * 4.0 + h * 0.45)
	var j := i % 5
	if j == 4:
		return [Vector2(gx - gap * 0.5, at.y + h * 0.36), Vector2(gx + gap * 3.5, at.y - h * 0.36)]
	var lean := (1.5 if j % 2 == 0 else -1.0) * k
	return [Vector2(gx + j * gap + lean, at.y - h * 0.5), Vector2(gx + j * gap - lean, at.y + h * 0.5)]
