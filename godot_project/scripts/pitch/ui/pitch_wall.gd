class_name PitchWall
extends Control
## The pitch as a wall: three painted terrain bands, a height gauge that
## fills as Jeff climbs, the summit flag, the rope from the ground to Jeff
## (clipped to bolts below him, bare bolts above), Jeff himself, and a
## gold ghost where the card under the cursor would take him.
##
## The bands and Jeff are Blender renders (blender_source/environments/
## build_pitch_walls.py and blender_source/characters/
## render_jeff_wall_sprites.py, v0.3 pitch wall, 25 Dec 2026). If a picture
## is missing the wall falls back to plain colour bands and a drawn Jeff.

const BAND_COLOURS := {&"crimp": Color("8d867a"), &"jug": Color("7a5c45"), &"dyno": Color("8fb7c9")}
const TAG_NAMES := {&"crimp": "Crimp", &"jug": "Jug", &"dyno": "Dyno"}
const BAND_DARK := {&"crimp": Color("5d574e"), &"jug": Color("4e3828"), &"dyno": Color("57798a")}
const ART_DIR := "res://assets/ui/pitch_wall/"
## Light per act: warm low slopes, cold glacier, thin grey summit light.
const ACT_LIGHT := [Color(1.0, 0.98, 0.95), Color(0.90, 0.96, 1.02), Color(0.84, 0.87, 0.95)]
const ROPE := Color("d9a62e")
const ROPE_DARK := Color("7d5a14")
const BOLT := Color("c9ccd1")
## The Jeff sprites are 256 px square with his feet at this y.
const SPRITE_FEET := 234.0

static var _art: Dictionary = {}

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
var fell: bool = false:
	set(v):
		fell = v
		queue_redraw()
var _time: float = 0.0
var _tween: Tween
## Which hand is up: flips each climb, and every few frames while moving.
var _reach_left: bool = true
var _moving: bool = false


static func art(name: String) -> Texture2D:
	if not _art.has(name):
		var path := ART_DIR + name
		_art[name] = load(path) if ResourceLoader.exists(path) else null
	return _art[name]


func set_pitch(p: PitchDefinition) -> void:
	pitch = p
	shown = 0.0
	ghost = -1.0
	fell = false
	queue_redraw()


func climb_to(h: float, time: float = 0.35) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_reach_left = not _reach_left
	if time <= 0.0:
		_moving = false
		shown = h
		return
	_moving = true
	_tween = create_tween()
	_tween.tween_property(self, "shown", h, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.finished.connect(func() -> void:
		_moving = false
		queue_redraw())


func _process(delta: float) -> void:
	_time += delta
	# The flag waves and the ghost's rope runs, so keep drawing.
	queue_redraw()


func wall_rect() -> Rect2:
	return Rect2(Vector2(46, 34), size - Vector2(60, 46))


## The y of a height on the wall (heights past the top stand on the top).
func y_of(h: float) -> float:
	var w := wall_rect()
	return w.end.y - w.size.y * clampf(h / pitch.height, 0.0, 1.0)


func band_rect(i: int) -> Rect2:
	var w := wall_rect()
	var bh := w.size.y / pitch.bands.size()
	return Rect2(w.position.x, w.end.y - (i + 1) * bh, w.size.x, bh)


## Bands of the same rock next to each other are one stretch of that rock:
## [first band, last band] for each stretch, bottom up. They're painted as
## one band with one name, so two "Crimpy slab" bands in a row don't look
## like two different bands that happen to look alike.
func runs() -> Array:
	return pitch.stretches()


## The rect of the stretch of rock band [param i] belongs to.
func run_rect(i: int) -> Rect2:
	for run in runs():
		if i >= run[0] and i <= run[1]:
			return band_rect(run[0]).merge(band_rect(run[1]))
	return band_rect(i)


## The painting set for a band's rock: Act I's dyno band is the sandstone
## overhang (overhang_1/2), not the ice corner.
func art_name(tag: StringName) -> String:
	if tag == &"dyno" and pitch != null and pitch.act == 0 and art("overhang_1.webp") != null:
		return "overhang"
	return String(tag)


## Which painted variant a band uses (seeded, so a pitch always looks the same).
func band_variant(i: int) -> int:
	var v := absi(hash([pitch.seed, i])) % 2
	# Two bands of the same rock next to each other get different paintings.
	if i > 0 and pitch.bands[i - 1] == pitch.bands[i] and v == band_variant(i - 1) - 1:
		v = 1 - v
	return v + 1


func jeff_x() -> float:
	var w := wall_rect()
	return w.position.x + w.size.x * 0.56


## Jeff's drawn size: about one band tall.
func jeff_size() -> float:
	return clampf(wall_rect().size.y / pitch.bands.size() * 0.95, 70.0, 110.0)


func _draw() -> void:
	if pitch == null:
		return
	var w := wall_rect()
	var light: Color = ACT_LIGHT[clampi(pitch.act, 0, 2)]
	# Frame: a dark carved border the rock sits in.
	draw_style_box(UIStyle.box(Color(0.05, 0.04, 0.05, 0.55), 10, Color.TRANSPARENT, 0, 12), w.grow(6))
	draw_style_box(UIStyle.box(UIStyle.CHARCOAL, 8, UIStyle.EDGE, 2), w.grow(5))
	var stretches := runs()
	for run in stretches:
		_draw_band(run[0], light)
	for k in range(1, stretches.size()):
		_draw_seam(band_rect(stretches[k][0]).end.y, stretches[k][0])
	_draw_rope()
	for run in stretches:
		_draw_band_label(run[0])
	_draw_gauge()
	_draw_top()
	_draw_ghost()
	_draw_climber()
	# Rivets on the frame, as on the game's panels.
	for p in [w.position + Vector2(-1, -1), Vector2(w.end.x + 1, w.position.y - 1), Vector2(w.position.x - 1, w.end.y + 1), w.end + Vector2(1, 1)]:
		UIStyle.draw_diamond(self, p, 3.0, UIStyle.BURNT_DEEP.lightened(0.2))


func _draw_band(i: int, light: Color) -> void:
	var tag := pitch.bands[i]
	var rb := run_rect(i)
	var tex := art("%s_%d.webp" % [art_name(tag), band_variant(i)])
	if tex == null:
		UIStyle.draw_vgradient(self, rb, BAND_COLOURS.get(tag, Color.GRAY), BAND_DARK.get(tag, Color.DIM_GRAY))
	else:
		# Cover the band with a slice of the painting the band's shape,
		# from a seeded spot so repeated rock doesn't line up.
		var ts := tex.get_size()
		var k := maxf(rb.size.x / ts.x, rb.size.y / ts.y)
		var src_size := rb.size / k
		var slack := ts - src_size
		var t := float(absi(hash([pitch.seed, i, 7])) % 1000) / 1000.0
		draw_texture_rect_region(tex, rb, Rect2(Vector2(slack.x * t, slack.y * 0.5), src_size), light)
	# Rock above Jeff is a touch darker, so the climbed part reads.
	var jy := y_of(shown)
	if jy > rb.position.y:
		draw_rect(Rect2(rb.position, Vector2(rb.size.x, minf(jy, rb.end.y) - rb.position.y)), Color(0.05, 0.03, 0.08, 0.16))


## A rough break between two bands: a dark crack with a lit lip above it.
func _draw_seam(y: float, i: int) -> void:
	var w := wall_rect()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([pitch.seed, i, &"seam"])
	var pts := PackedVector2Array()
	var x := w.position.x
	while x < w.end.x:
		pts.append(Vector2(x, y + rng.randf_range(-3.0, 3.0)))
		x += rng.randf_range(10.0, 22.0)
	pts.append(Vector2(w.end.x, y))
	var lip := PackedVector2Array()
	for p in pts:
		lip.append(p + Vector2(0, -2.5))
	draw_polyline(pts, Color(0.10, 0.06, 0.09, 0.85), 4.0)
	draw_polyline(lip, Color(1.0, 0.92, 0.78, 0.35), 1.5)


## Each band's name on a dark plate, with what the rock rewards as a gold
## chip. The band Jeff is on gets a gold edge.
func _draw_band_label(i: int) -> void:
	var tag := pitch.bands[i]
	var rb := run_rect(i)
	var at := pitch.band_index(minf(shown, pitch.height - 0.01))
	var here := run_rect(at) == rb and not fell
	var name := pitch.band_name(i).to_upper()
	var mult := "x%s %s moves" % [str(PitchDefinition.BAND_MULT), TAG_NAMES.get(tag, "")]
	var f_name := UIStyle.display_font(800)
	var f_mult := UIStyle.body_heavy()
	var nw := f_name.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var mw := f_mult.get_string_size(mult, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var plate := Rect2(rb.position + Vector2(6, 6), Vector2(minf(nw + mw + 34, rb.size.x - 12), 20))
	# The plate sits at the band's top left; if Jeff (or his ghost) is
	# there it moves to the bottom left, and only fades if he covers both.
	var a := 1.0
	if _covers_jeff(plate):
		var low := Rect2(Vector2(plate.position.x, rb.end.y - plate.size.y - 6), plate.size)
		if not _covers_jeff(low):
			plate = low
		else:
			a = 0.35
	draw_style_box(UIStyle.box(Color(0, 0, 0, 0.35 * a), 6), Rect2(plate.position + Vector2(0, 2), plate.size))
	draw_style_box(UIStyle.box(Color(UIStyle.CHARCOAL, 0.88 * a), 6, Color(UIStyle.GOLD if here else UIStyle.EDGE, a), 2 if here else 1), plate)
	draw_string(f_name, plate.position + Vector2(8, 14.5), name, HORIZONTAL_ALIGNMENT_LEFT, plate.size.x - mw - 28, 12, Color(UIStyle.CREAM, a))
	var chip := Rect2(Vector2(plate.end.x - mw - 14, plate.position.y + 3), Vector2(mw + 10, 14))
	draw_style_box(UIStyle.box(Color(UIStyle.GOLD, (1.0 if here else 0.75) * a), 4), chip)
	draw_string(f_mult, chip.position + Vector2(5, 11.5), mult, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(UIStyle.INK, a))


func _covers_jeff(r: Rect2) -> bool:
	var s := jeff_size()
	for h in [shown, ghost]:
		if h < 0.0:
			continue
		var y := y_of(h) + (24.0 if fell and h == shown else 0.0)
		if Rect2(Vector2(jeff_x() - s * 0.3, y - s * 0.7), Vector2(s * 0.6, s * 0.7)).intersects(r):
			return true
	return false


## The height gauge down the left: chalk ticks, metre labels, and a gold
## fill up to Jeff.
func _draw_gauge() -> void:
	var w := wall_rect()
	var bar := Rect2(Vector2(w.position.x - 17, w.position.y), Vector2(7, w.size.y))
	draw_style_box(UIStyle.box(Color(UIStyle.CHARCOAL, 0.92), 3, UIStyle.EDGE, 1), bar.grow(1))
	var jy := y_of(shown)
	if not fell:
		UIStyle.draw_vgradient(self, Rect2(Vector2(bar.position.x, jy), Vector2(bar.size.x, bar.end.y - jy)), UIStyle.GOLD, UIStyle.MOMENTUM_DEEP)
	var step := _nice_step(pitch.height / 5.0)
	var m := 0.0
	while m <= pitch.height + 0.01:
		var y := y_of(m)
		draw_line(Vector2(bar.position.x - 4, y), Vector2(bar.end.x, y), UIStyle.CREAM, 2.0)
		# The top's height is on the TOP plaque.
		if m < pitch.height - step * 0.5:
			# Right-aligned to the bar; long labels may reach a little past
			# the wall's left edge (the space left of it is clear).
			var label := "%s m" % PitchFormat.metres(m)
			var lw := UIStyle.body_bold().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(UIStyle.body_bold(), Vector2(bar.position.x - 7 - lw, y + 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UIStyle.CREAM)
		m += step
	m = step * 0.5
	while m < pitch.height:
		var y := y_of(m)
		draw_line(Vector2(bar.position.x, y), Vector2(bar.end.x, y), Color(UIStyle.CREAM, 0.5), 1.0)
		m += step


func _draw_top() -> void:
	var w := wall_rect()
	# A snow cornice along the top edge, so the top reads as the top.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([pitch.seed, &"top"])
	var cap := PackedVector2Array([Vector2(w.position.x - 2, w.position.y + 3)])
	var x := w.position.x
	while x < w.end.x:
		cap.append(Vector2(x, w.position.y - rng.randf_range(1.0, 5.0)))
		x += rng.randf_range(14.0, 26.0)
	cap.append(Vector2(w.end.x + 2, w.position.y - 2))
	cap.append(Vector2(w.end.x + 2, w.position.y + 3))
	x = w.end.x
	while x > w.position.x:
		cap.append(Vector2(x, w.position.y + 3 + rng.randf_range(0.0, 5.0)))
		x -= rng.randf_range(10.0, 20.0)
	draw_colored_polygon(cap, Color("eef3f6"))
	# The summit flag: a pole and a red pennant with the game's tally marks.
	var fx := w.end.x - 26
	var top := w.position.y - 40
	draw_line(Vector2(fx, w.position.y + 2), Vector2(fx, top), UIStyle.INK, 4.0)
	draw_line(Vector2(fx, w.position.y + 2), Vector2(fx, top), UIStyle.CREAM_DIM, 2.0)
	var flag := PackedVector2Array()
	var n := 8
	for k in n + 1:
		var u := float(k) / n
		flag.append(Vector2(fx + 34 * u, top + 2 + sin(_time * 4.0 - u * 3.0) * 2.5 * u))
	for k in range(n, -1, -1):
		var u := float(k) / n
		flag.append(Vector2(fx + 34 * u, top + 20 - 7 * u + sin(_time * 4.0 - u * 3.0) * 2.5 * u))
	draw_colored_polygon(flag, UIStyle.BAD)
	for k in 3:
		var u := 0.25 + 0.17 * k
		var wave := sin(_time * 4.0 - u * 3.0) * 2.5 * u
		draw_line(Vector2(fx + 34 * u, top + 6 + wave), Vector2(fx + 34 * u, top + 16 - 5 * u + wave), Color(UIStyle.CREAM, 0.9), 2.0)
	# The top's height on a plaque.
	var text := "TOP  %s m" % PitchFormat.metres(pitch.height)
	var f := UIStyle.display_font(800)
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var plate := Rect2(Vector2(w.position.x - 4, w.position.y - 34), Vector2(tw + 20, 26))
	draw_style_box(UIStyle.box(Color(UIStyle.CHARCOAL, 0.9), 6, UIStyle.GOLD, 2, 4), plate)
	draw_string(f, plate.position + Vector2(10, 19.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UIStyle.CREAM)


## The rope: from the ground to Jeff, clipped into a bolt at each half
## gauge step below him; bolts above show the line still to climb.
func _draw_rope() -> void:
	var w := wall_rect()
	var jx := jeff_x()
	var step := _nice_step(pitch.height / 5.0) * 0.5
	var h_jeff := minf(shown, pitch.height)
	var pts := PackedVector2Array([Vector2(w.position.x + w.size.x * 0.40, w.end.y)])
	var m := step
	var k := 0
	while m < pitch.height - 0.01:
		var b := Vector2(jx + (10.0 if k % 2 == 0 else -10.0), y_of(m))
		var clipped := m <= h_jeff and not fell
		if clipped:
			pts.append(b + Vector2(0, 7))
		draw_circle(b, 3.0, Color(0.1, 0.08, 0.1, 0.7))
		draw_circle(b, 2.0, BOLT)
		if clipped:
			draw_line(b, b + Vector2(0, 7), Color(0.2, 0.2, 0.22), 2.0)
		m += step
		k += 1
	if fell:
		return
	pts.append(Vector2(jx, y_of(shown) - jeff_size() * 0.45))
	draw_polyline(pts, ROPE_DARK, 3.5, true)
	draw_polyline(pts, ROPE, 2.0, true)


func _draw_ghost() -> void:
	if ghost <= shown + 0.01 or fell:
		return
	var w := wall_rect()
	var jx := jeff_x()
	var gy := y_of(ghost)
	var y := y_of(shown) - jeff_size() * 0.5
	var dash := 9.0
	var yy := y - fmod(_time * 30.0, dash * 2)
	while yy > gy:
		draw_line(Vector2(jx, yy), Vector2(jx, maxf(gy, yy - dash)), UIStyle.GOLD, 3.0)
		yy -= dash * 2
	var to_top := ghost >= pitch.height
	_draw_jeff_at(Vector2(jx, gy), "top" if to_top else ("reach_r" if _reach_left else "reach_l"), Color(1.0, 0.85, 0.45, 0.55))
	var t := "+%s m" % PitchFormat.metres(ghost - shown)
	if to_top:
		t += "  TOP!"
	var f := UIStyle.display_font(800)
	var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var tag := Rect2(Vector2(jx + 22, gy - jeff_size() * 0.6), Vector2(tw + 14, 24))
	tag.position.x = minf(tag.position.x, w.end.x - tag.size.x - 4)
	tag.position.y = maxf(tag.position.y, w.position.y + 2)
	draw_style_box(UIStyle.box(Color(UIStyle.CHARCOAL, 0.9), 6, UIStyle.GOLD, 2), tag)
	draw_string(f, tag.position + Vector2(7, 18), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UIStyle.GOLD)


func _draw_climber() -> void:
	var w := wall_rect()
	var jx := jeff_x()
	var y := y_of(shown)
	var pose := "reach_l" if _reach_left else "reach_r"
	if _moving:
		pose = "reach_l" if int(_time * 9.0) % 2 == 0 else "reach_r"
	if fell:
		pose = "fall"
		y = minf(y + 24, w.end.y)
	elif shown >= pitch.height - 0.01:
		pose = "top"
		# Standing on the cornice, not floating above it.
		y += 6
	_draw_jeff_at(Vector2(jx, y), pose, Color.WHITE)
	var past := shown - pitch.height
	var label := "+%s m past the top" % PitchFormat.metres(past) if past > 0.01 else "Jeff  %s m" % PitchFormat.metres(shown)
	var f := UIStyle.body_heavy()
	var lw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var tag := Rect2(Vector2(jx + 24, y - jeff_size() * 0.45), Vector2(lw + 12, 20))
	if past > 0.01:
		tag.position = Vector2(w.end.x - tag.size.x - 6, w.position.y + 30)
	tag.position.x = minf(tag.position.x, w.end.x - tag.size.x - 4)
	tag.position.y = clampf(tag.position.y, w.position.y + 30, w.end.y - tag.size.y - 4)
	draw_style_box(UIStyle.box(Color(UIStyle.CHARCOAL, 0.85), 5, UIStyle.GOLD if past > 0.01 else UIStyle.EDGE, 1), tag)
	draw_string(f, tag.position + Vector2(6, 14.5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.GOLD if past > 0.01 else UIStyle.CREAM)


## Jeff in [param pose] (reach_l, reach_r, top or fall) with his feet at [param feet].
func _draw_jeff_at(feet: Vector2, pose: String, tint: Color) -> void:
	var tex := art("jeff_%s.png" % pose)
	if tex == null:
		_draw_jeff_lines(feet, UIStyle.BURNT if tint.a >= 0.99 else Color(UIStyle.GOLD, 0.6))
		return
	var s := jeff_size()
	draw_texture_rect(tex, Rect2(Vector2(feet.x - s * 0.5, feet.y - s * SPRITE_FEET / 256.0), Vector2(s, s)), false, tint)


func _draw_jeff_lines(at: Vector2, col: Color) -> void:
	# The old drawn climber, kept for when the sprites are missing.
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
