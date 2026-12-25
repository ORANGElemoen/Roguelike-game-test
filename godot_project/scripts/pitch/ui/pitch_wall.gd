class_name PitchWall
extends Control
## The pitch as a wall: three terrain bands, height marks, the top flag,
## Jeff where he is, and a dashed ghost where the card under the cursor
## would take him.

const BAND_COLOURS := {&"crimp": Color("8d867a"), &"jug": Color("7a5c45"), &"dyno": Color("8fb7c9")}
const TAG_NAMES := {&"crimp": "Crimp", &"jug": "Jug", &"dyno": "Dyno"}
const BAND_DARK := {&"crimp": Color("5d574e"), &"jug": Color("4e3828"), &"dyno": Color("57798a")}

var pitch: PitchDefinition
## Jeff's shown height (tweened) and the ghost's (-1 = none).
var shown: float = 0.0:
	set(v):
		shown = v
		queue_redraw()
var ghost: float = -1.0:
	set(v):
		ghost = v
		queue_redraw()
var fell: bool = false
var _time: float = 0.0
var _tween: Tween


func set_pitch(p: PitchDefinition) -> void:
	pitch = p
	shown = 0.0
	ghost = -1.0
	fell = false
	queue_redraw()


func climb_to(h: float, time: float = 0.35) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "shown", h, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_time += delta
	if ghost >= 0.0:
		queue_redraw()


func wall_rect() -> Rect2:
	return Rect2(Vector2(46, 34), size - Vector2(60, 46))


## The y of a height on the wall (heights past the top stand on the top).
func y_of(h: float) -> float:
	var w := wall_rect()
	return w.end.y - w.size.y * clampf(h / pitch.height, 0.0, 1.0)


func _draw() -> void:
	if pitch == null:
		return
	var w := wall_rect()
	var n := pitch.bands.size()
	var bh := w.size.y / n
	for i in n:
		var tag := pitch.bands[i]
		var y0 := w.end.y - (i + 1) * bh
		var rb := Rect2(w.position.x, y0, w.size.x, bh)
		UIStyle.draw_vgradient(self, rb, BAND_COLOURS.get(tag, Color.GRAY), BAND_DARK.get(tag, Color.DIM_GRAY))
		# A few holds and cracks so it reads as rock (seeded per band).
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([pitch.seed, i])
		for k in 14:
			var p := Vector2(rng.randf_range(rb.position.x + 8, rb.end.x - 8), rng.randf_range(rb.position.y + 8, rb.end.y - 8))
			var col := Color(0, 0, 0, 0.22) if tag != &"dyno" else Color(1, 1, 1, 0.25)
			match tag:
				&"jug":
					draw_rect(Rect2(p, Vector2(rng.randf_range(10, 18), 5)), col)
				&"crimp":
					draw_line(p, p + Vector2(rng.randf_range(6, 12), 0), col, 2.0)
				_:
					draw_line(p, p + Vector2(rng.randf_range(-10, 10), rng.randf_range(12, 24)), col, 1.5)
		var label := "%s  x%s %s moves" % [pitch.band_name(i).to_upper(), str(PitchDefinition.BAND_MULT), TAG_NAMES.get(tag, "")]
		draw_string(UIStyle.body_heavy(), Vector2(rb.position.x + 8, rb.position.y + 18), label, HORIZONTAL_ALIGNMENT_LEFT, w.size.x - 12, 12, Color(UIStyle.INK, 0.85))
		if pitch.band_index(shown) == i:
			draw_rect(rb, Color(UIStyle.GOLD, 0.10))
	draw_rect(w, UIStyle.CREAM, false, 3.0)
	# Height marks.
	var step := _nice_step(pitch.height / 5.0)
	var m := 0.0
	while m <= pitch.height + 0.01:
		var y := y_of(m)
		draw_line(Vector2(w.position.x - 8, y), Vector2(w.position.x, y), UIStyle.CREAM, 2.0)
		draw_string(UIStyle.body_bold(), Vector2(0, y + 5), "%s m" % PitchFormat.metres(m), HORIZONTAL_ALIGNMENT_RIGHT, w.position.x - 10, 12, UIStyle.CREAM)
		m += step
	# Top flag.
	var fx := w.end.x - 22
	draw_line(Vector2(fx, w.position.y), Vector2(fx, w.position.y - 30), UIStyle.CREAM, 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(fx, w.position.y - 30), Vector2(fx + 26, w.position.y - 23), Vector2(fx, w.position.y - 16)]), UIStyle.BAD)
	draw_string(UIStyle.display_font(800), Vector2(w.position.x, w.position.y - 10), "TOP  %s m" % PitchFormat.metres(pitch.height), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UIStyle.CREAM)
	# Ghost.
	# Right of centre, so Jeff on the top edge clears the TOP label.
	var jx := w.position.x + w.size.x * 0.6
	if ghost > shown + 0.01:
		var gy := y_of(ghost)
		var y := y_of(shown) - 26
		var dash := 10.0
		var off := fmod(_time * 30.0, dash * 2)
		var yy := y - off
		while yy > gy:
			draw_line(Vector2(jx, yy), Vector2(jx, maxf(gy, yy - dash)), UIStyle.GOLD, 3.0)
			yy -= dash * 2
		_draw_jeff(Vector2(jx, gy + 18), Color(UIStyle.GOLD, 0.6))
		var t := "+%s m" % PitchFormat.metres(ghost - shown)
		if ghost >= pitch.height:
			t += "  TOP!"
		draw_string(UIStyle.display_font(800), Vector2(jx + 18, gy + 4), t, HORIZONTAL_ALIGNMENT_LEFT, w.end.x - jx - 14, 18, UIStyle.GOLD)
	_draw_jeff(Vector2(jx, y_of(shown) + (30 if fell else 0)), UIStyle.BURNT if not fell else UIStyle.CREAM_DIM)
	var past := shown - pitch.height
	if past > 0.01:
		# Past the top: Jeff stands on it, and the extra goes in the label.
		draw_string(UIStyle.body_heavy(), Vector2(w.position.x, w.position.y + 38), "+%s m past the top" % PitchFormat.metres(past), HORIZONTAL_ALIGNMENT_RIGHT, w.size.x - 8, 14, UIStyle.GOLD)
	else:
		draw_string(UIStyle.body_heavy(), Vector2(jx + 18, y_of(shown) - 8), "Jeff  %s m" % PitchFormat.metres(shown), HORIZONTAL_ALIGNMENT_LEFT, w.end.x - jx - 20, 14, UIStyle.CREAM)


func _draw_jeff(at: Vector2, col: Color) -> void:
	# A small climber: helmet, body, arms up to the next hold.
	draw_circle(at + Vector2(0, -26), 7, col)
	draw_line(at + Vector2(0, -19), at + Vector2(0, -2), col, 6.0)
	draw_line(at + Vector2(0, -16), at + Vector2(-9, -30), col, 3.0)
	draw_line(at + Vector2(0, -16), at + Vector2(9, -26), col, 3.0)
	draw_line(at + Vector2(0, -2), at + Vector2(-7, 10), col, 3.0)
	draw_line(at + Vector2(0, -2), at + Vector2(8, 8), col, 3.0)


static func _nice_step(raw: float) -> float:
	for s in [5.0, 10.0, 20.0, 25.0, 50.0, 100.0, 200.0, 250.0, 500.0, 1000.0, 2000.0, 5000.0]:
		if s >= raw:
			return s
	return 10000.0
