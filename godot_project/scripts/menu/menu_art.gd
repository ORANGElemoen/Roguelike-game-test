class_name MenuArt
extends Control
## The main menu's painted backdrop in the game's low-poly, warm-canyon
## look: a golden-hour sky and sun, hazy far ranges, a big faceted peak with
## a snow cap and a summit flag, a pine forest, and a sandstone crag in front
## with the climber on it.
##
## Art upgrade (21 Dec 2026): the picture is a Blender render
## (blender_source/environments/build_menu_backdrop.py) in four layers,
## assets/ui/menu/{sky,massif,forest,crag}.webp, which shift a little against
## each other with the mouse and a slow idle sway (parallax), with warm motes
## floating in front. If the layers are missing, the older code-drawn picture
## below is used instead.
##
## Smoothness fix (22 Dec 2026): the layers used to be TextureRects, and
## Godot snaps a Control's position to whole pixels (gui/common/
## snap_controls_to_pixels), so each layer jumped a pixel at a time, each at a
## different moment, which read as shaking. They are now Sprite2Ds, which
## move in sub-pixel steps, and follow the mouse through a critically damped
## spring (smooth_damp) that eases in and out the same at any frame rate.
##
## Placeholder until concept art arrives: replace the four images (same
## names; a single painting can go in sky.webp with the others removed).

## Rebuilt whenever the size changes (seeded, so the picture is stable).
var _tris: Array = []        # [PackedVector2Array, Color]
var _far: Array = []         # [PackedVector2Array, PackedColorArray]
var _pines: Array = []       # [PackedVector2Array, Color, depth]
var _hill := PackedVector2Array()
var _crag: Array = []        # [PackedVector2Array, Color]
var _flag_pos: Vector2
var _climber_pos: Vector2
var _climber_scale: float = 1.0
var _sun: Vector2
var _built_for: Vector2 = Vector2.ZERO

var _clouds: Node2D
var _motes: Node2D
var _front: Node2D
var _time: float = 0.0

const LAYER_DIR := "res://assets/ui/menu/"
## The painted layers, back to front, and how far each moves with the mouse
## (as a share of the screen width, at the screen's edge).
const LAYERS := [["sky", 0.0], ["massif", 0.0025], ["forest", 0.0055], ["crag", 0.0095]]
## Extra size on the layers so their edges never show when they move.
const OVERSCAN := 0.025
## How long the layers take to catch up with the mouse (seconds, roughly).
const FOLLOW_TIME := 0.7
## The slow idle sway, in the same units as the mouse (1 = screen edge).
const SWAY := 0.22
var _painted: Array = []   # [Sprite2D, depth]
var _parallax := Vector2.ZERO
var _parallax_vel := Vector2.ZERO
var _mouse_want := Vector2.ZERO

const SKY_TOP := Color("27304a")
const SKY_MID := Color("7c5a6a")
const SKY_LOW := Color("e7a467")
const SKY_HORIZON := Color("f6d49a")
const SUN := Color("fff0c8")
const HAZE := Color("a7869a")
const LIGHT := Vector3(0.62, -0.42, 0.66)  # from the sun, upper right, toward us


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	if _load_painted():
		_motes = Node2D.new()
		_motes.draw.connect(_draw_motes)
		add_child(_motes)
		resized.connect(_layout_painted)
		_layout_painted()
		return
	_clouds = Node2D.new()
	_clouds.draw.connect(_draw_clouds)
	add_child(_clouds)
	_front = Node2D.new()
	_front.draw.connect(_draw_front)
	add_child(_front)
	_motes = Node2D.new()
	_motes.draw.connect(_draw_motes)
	add_child(_motes)
	resized.connect(_rebuild)
	_rebuild()


func _process(delta: float) -> void:
	_time += delta
	if not _painted.is_empty():
		# Follow the mouse (centre = no shift) through a soft spring, plus a
		# slow sway. When the mouse leaves the window the picture stays put.
		if get_viewport() and size.x > 0.0:
			var m := get_local_mouse_position() / size
			if m.x >= 0.0 and m.x <= 1.0 and m.y >= 0.0 and m.y <= 1.0:
				_mouse_want = (m - Vector2(0.5, 0.5)) * -2.0
		var want := _mouse_want + Vector2(sin(_time * 0.11), sin(_time * 0.07) * 0.4) * SWAY
		var step := smooth_damp(_parallax, want, _parallax_vel, FOLLOW_TIME, minf(delta, 0.1))
		_parallax = step[0]
		_parallax_vel = step[1]
		_layout_painted()
		_motes.queue_redraw()
		return
	_clouds.queue_redraw()
	_motes.queue_redraw()
	_front.queue_redraw()


# ---- The painted layers ---------------------------------------------------------------

func _load_painted() -> bool:
	var textures: Array = []
	for l in LAYERS:
		var path: String = LAYER_DIR + String(l[0]) + ".webp"
		if not ResourceLoader.exists(path):
			path = LAYER_DIR + String(l[0]) + ".png"
		if not ResourceLoader.exists(path):
			if l[0] == "sky":
				return false
			continue
		textures.append([load(path), float(l[1]), String(l[0])])
	for t in textures:
		# A Sprite2D, not a TextureRect: Controls are snapped to whole pixels,
		# which made the layers step and shake as they moved.
		var sp := Sprite2D.new()
		sp.name = "Layer_" + String(t[2])
		sp.texture = t[0]
		sp.centered = false
		add_child(sp)
		_painted.append([sp, t[1]])
	return not _painted.is_empty()


func _layout_painted() -> void:
	var grow := size * OVERSCAN
	var cover := size + grow * 2.0
	for p in _painted:
		var sp: Sprite2D = p[0]
		var depth: float = p[1]
		var tex_size := sp.texture.get_size()
		# Cover the area keeping the picture's shape, centred, like
		# TextureRect's "keep aspect covered".
		var k := maxf(cover.x / tex_size.x, cover.y / tex_size.y)
		sp.scale = Vector2(k, k)
		sp.position = -grow + (cover - tex_size * k) * 0.5 + _parallax * depth * size.x


## Where a point of a painted layer is right now, in this control's
## coordinates: [param uv] is a fraction of the layer's picture (0,0 top
## left, 1,1 bottom right), so a mark placed on the mountain stays on it at
## any window shape and moves with the parallax. Without the painted
## layers it's a fraction of this control's size.
func layer_point(layer: String, uv: Vector2) -> Vector2:
	for p in _painted:
		var sp: Sprite2D = p[0]
		if sp.name == "Layer_" + layer:
			return sp.position + uv * sp.texture.get_size() * sp.scale
	return uv * size


## How much the painted layers are scaled (1 = the picture's own pixels).
func layer_scale() -> float:
	if _painted.is_empty():
		return 1.0
	return (_painted[0][0] as Sprite2D).scale.x


## One step of a critically damped spring from `current` toward `target`
## (Unity's SmoothDamp): eases in and out with no overshoot, and comes out
## the same whatever the frame rate. Returns [new position, new velocity].
static func smooth_damp(current: Vector2, target: Vector2, velocity: Vector2, smooth_time: float, delta: float) -> Array:
	var omega := 2.0 / maxf(0.0001, smooth_time)
	var x := omega * delta
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := current - target
	var temp := (velocity + change * omega) * delta
	var new_vel := (velocity - temp * omega) * e
	var out := target + (change + temp) * e
	# Never pass the target (no overshoot).
	if (target - current).dot(out - target) > 0.0:
		out = target
		new_vel = Vector2.ZERO
	return [out, new_vel]


# ---- Building the picture -------------------------------------------------------------

func _rebuild() -> void:
	if size.x < 8 or size.y < 8 or size == _built_for:
		return
	_built_for = size
	var w := size.x
	var h := size.y
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261221
	_sun = Vector2(w * 0.915, h * 0.20)
	_far.clear()
	_far.append(_ridge(rng, h * 0.50, h * 0.12, 7, HAZE.lerp(SKY_LOW, 0.35), HAZE.lerp(SKY_HORIZON, 0.55)))
	_far.append(_ridge(rng, h * 0.58, h * 0.10, 9, Color("8a6a78"), Color("b98d84")))
	_build_peak(rng, w, h)
	_build_pines(rng, w, h)
	_build_crag(rng, w, h)
	queue_redraw()


## A jagged far ridgeline as one polygon with a vertical colour fade.
func _ridge(rng: RandomNumberGenerator, base_y: float, amp: float, bumps: int, top: Color, bottom: Color) -> Array:
	var w := size.x
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var step := w / float(bumps * 3)
	var x := -20.0
	while x <= w + 20.0:
		var y := base_y - amp * (0.45 + 0.55 * absf(sin(x / w * PI * bumps * 0.5 + rng.randf() * 0.4))) + rng.randf_range(-amp, amp) * 0.15
		pts.append(Vector2(x, y))
		cols.append(top)
		x += step * rng.randf_range(0.6, 1.3)
	pts.append(Vector2(w + 20, size.y))
	cols.append(bottom)
	pts.append(Vector2(-20, size.y))
	cols.append(bottom)
	return [pts, cols]


## Peaks of the main massif: [centre x, apex y, half-width at the base, depth].
func _peaks(w: float, h: float) -> Array:
	return [
		[w * 0.60, h * 0.13, w * 0.34, 1.0],   # the summit
		[w * 0.40, h * 0.33, w * 0.24, 0.7],   # left shoulder
		[w * 0.85, h * 0.30, w * 0.22, 0.75],  # right shoulder
		[w * 0.28, h * 0.48, w * 0.20, 0.5],
	]


func _top_at(x: float, peaks: Array, base_y: float) -> float:
	var top := base_y
	for p in peaks:
		var slope: float = (base_y - float(p[1])) / float(p[2])
		top = minf(top, float(p[1]) + absf(x - float(p[0])) * slope)
	return top


## Pseudo depth of a point inside the massif (for facet shading).
func _depth(pt: Vector2, peaks: Array, base_y: float) -> float:
	var z := 0.0
	for p in peaks:
		var apex_y: float = p[1]
		if pt.y < apex_y:
			continue
		var t := (pt.y - apex_y) / (base_y - apex_y)
		var half: float = maxf(4.0, float(p[2]) * t)
		var d := 1.0 - absf(pt.x - float(p[0])) / half
		if d > 0.0:
			z = maxf(z, d * half * 0.9 * float(p[3]))
	return z


func _build_peak(rng: RandomNumberGenerator, w: float, h: float) -> void:
	_tris.clear()
	var base_y := h * 0.78
	var peaks := _peaks(w, h)
	var pts := PackedVector2Array()
	# The jagged ridgeline: every ~26 px, a little noise.
	var x := -30.0
	var outline: Array[Vector2] = []
	while x <= w + 30.0:
		var y := _top_at(x, peaks, base_y)
		if y < base_y - 2.0:
			y += rng.randf_range(-6.0, 8.0) * (1.0 if y > h * 0.16 else 0.3)
		outline.append(Vector2(x, y))
		pts.append(Vector2(x, y))
		x += rng.randf_range(20.0, 34.0)
	# Interior points on a jittered grid.
	var gy := h * 0.1
	var cell := maxf(30.0, w / 34.0)
	while gy < base_y + cell:
		var gx := -30.0 + rng.randf() * cell
		while gx < w + 30.0:
			var p := Vector2(gx + rng.randf_range(-0.35, 0.35) * cell, minf(gy + rng.randf_range(-0.35, 0.35) * cell, base_y + cell))
			if p.y > _top_at(p.x, peaks, base_y) + 6.0:
				pts.append(p)
			gx += cell
		gy += cell * 0.86
	var tri_idx := Geometry2D.triangulate_delaunay(pts)
	_flag_pos = Vector2(float(peaks[0][0]), float(peaks[0][1]))
	for i in range(0, tri_idx.size(), 3):
		var a := pts[tri_idx[i]]
		var b := pts[tri_idx[i + 1]]
		var c := pts[tri_idx[i + 2]]
		var cen := (a + b + c) / 3.0
		if cen.y < _top_at_outline(cen.x, outline) + 1.0:
			continue
		var col := _facet_color(a, b, c, cen, peaks, base_y, h, rng)
		_tris.append([PackedVector2Array([a, b, c]), col])


func _top_at_outline(x: float, outline: Array[Vector2]) -> float:
	for i in range(1, outline.size()):
		if outline[i].x >= x:
			var t := (x - outline[i - 1].x) / maxf(0.001, outline[i].x - outline[i - 1].x)
			return lerpf(outline[i - 1].y, outline[i].y, t)
	return outline[outline.size() - 1].y


func _facet_color(a: Vector2, b: Vector2, c: Vector2, cen: Vector2, peaks: Array, base_y: float, h: float, rng: RandomNumberGenerator) -> Color:
	var pa := Vector3(a.x, a.y, _depth(a, peaks, base_y))
	var pb := Vector3(b.x, b.y, _depth(b, peaks, base_y))
	var pc := Vector3(c.x, c.y, _depth(c, peaks, base_y))
	var n := (pb - pa).cross(pc - pa).normalized()
	if n.z < 0.0:
		n = -n
	var lit := clampf(n.dot(LIGHT.normalized()), 0.0, 1.0)
	lit = clampf(lit + rng.randf_range(-0.06, 0.06), 0.0, 1.0)
	var height := 1.0 - (cen.y - h * 0.1) / (base_y - h * 0.1)  # 0 at the foot, 1 at the top
	var snowline := 0.62 + rng.randf_range(-0.05, 0.05) + absf(cen.x - float(peaks[0][0])) / size.x * 0.25
	var col: Color
	if height > snowline:
		col = Color("7f8fb0").lerp(Color("fff6e6"), pow(lit, 0.8))
	else:
		var dark := Color("4a2c2a")
		var mid := UIStyle.SANDSTONE.darkened(0.08)
		var bright := Color("f4b77a")
		col = dark.lerp(mid, clampf(lit * 1.6, 0.0, 1.0)).lerp(bright, clampf(lit * 1.6 - 1.0, 0.0, 1.0))
		# Greener and darker toward the foot.
		col = col.lerp(Color("56603a"), clampf((0.28 - height) * 2.2, 0.0, 0.55) * (0.5 + 0.5 * lit))
	# Haze: lower facets fade into the warm air a little.
	return col.lerp(SKY_LOW, clampf(0.18 - height * 0.18, 0.0, 0.18))


func _build_pines(rng: RandomNumberGenerator, w: float, h: float) -> void:
	_pines.clear()
	# A rolling hill band in front of the massif.
	var hill := PackedVector2Array()
	var x := -20.0
	while x <= w + 20.0:
		hill.append(Vector2(x, h * 0.80 + sin(x / w * 7.0) * h * 0.02 + rng.randf_range(-3, 3)))
		x += 40.0
	hill.append(Vector2(w + 20, h))
	hill.append(Vector2(-20, h))
	_hill = hill
	for i in 150:
		var px := rng.randf_range(-10.0, w + 10.0)
		var py := h * 0.80 + sin(px / w * 7.0) * h * 0.02 + rng.randf_range(-4.0, h * 0.10)
		var s := rng.randf_range(0.6, 1.25) * h / 720.0 * (0.8 + (py - h * 0.78) / (h * 0.1) * 0.5)
		var col := Color("2b3526").lerp(Color("4a4a2c"), rng.randf() * 0.6)
		for tier in 3:
			var ty := py - tier * 9.0 * s
			var tw := (13.0 - tier * 3.2) * s
			_pines.append([PackedVector2Array([Vector2(px - tw, ty), Vector2(px + tw, ty), Vector2(px, ty - 15.0 * s)]), col.lightened(tier * 0.04), py + tier * 0.01])
	# Far trees first, so nearer ones overlap them.
	_pines.sort_custom(func(a: Array, b: Array) -> bool: return float(a[2]) < float(b[2]))


## The sandstone crag in the right foreground, faceted, rim-lit by the sun.
func _build_crag(rng: RandomNumberGenerator, w: float, h: float) -> void:
	_crag.clear()
	var outline := [
		Vector2(w * 0.70, h + 10), Vector2(w * 0.735, h * 0.86), Vector2(w * 0.76, h * 0.74),
		Vector2(w * 0.79, h * 0.63), Vector2(w * 0.815, h * 0.55), Vector2(w * 0.86, h * 0.50),
		Vector2(w * 0.905, h * 0.47), Vector2(w * 0.95, h * 0.50), Vector2(w + 10, h * 0.46),
		Vector2(w + 10, h + 10),
	]
	var pts := PackedVector2Array(outline)
	for i in 40:
		var p := Vector2(rng.randf_range(w * 0.72, w + 10), rng.randf_range(h * 0.5, h + 10))
		if Geometry2D.is_point_in_polygon(p, pts):
			pts.append(p)
	var idx := Geometry2D.triangulate_delaunay(pts)
	var poly := PackedVector2Array(outline)
	for i in range(0, idx.size(), 3):
		var a := pts[idx[i]]
		var b := pts[idx[i + 1]]
		var c := pts[idx[i + 2]]
		if not Geometry2D.is_point_in_polygon((a + b + c) / 3.0, poly):
			continue
		var n := Vector3(b.x - a.x, b.y - a.y, rng.randf_range(-30, 30)).cross(Vector3(c.x - a.x, c.y - a.y, rng.randf_range(-30, 30))).normalized()
		if n.z < 0:
			n = -n
		var lit := clampf(n.dot(Vector3(-0.5, -0.3, 0.8).normalized()) * 0.8 + rng.randf_range(-0.12, 0.12), 0.0, 1.0)
		var col := Color("2a1a14").lerp(UIStyle.EARTH, lit)
		_crag.append([PackedVector2Array([a, b, c]), col])
	# Where the climber hangs: on the steep face, below the crag's top.
	_climber_pos = Vector2(w * 0.772, h * 0.665)
	_climber_scale = h / 720.0 * 1.35


# ---- Drawing ---------------------------------------------------------------------------

func _draw() -> void:
	if not _painted.is_empty():
		return
	if _built_for != size:
		_rebuild()
	var w := size.x
	var h := size.y
	# Sky.
	UIStyle.draw_vgradient(self, Rect2(0, 0, w, h * 0.30), SKY_TOP, SKY_MID)
	UIStyle.draw_vgradient(self, Rect2(0, h * 0.30 - 1, w, h * 0.22), SKY_MID, SKY_LOW)
	UIStyle.draw_vgradient(self, Rect2(0, h * 0.52 - 1, w, h * 0.48 + 1), SKY_LOW, SKY_HORIZON)
	# Sun with soft glow rings.
	for i in 16:
		var t := i / 15.0
		draw_circle(_sun, h * lerpf(0.42, 0.06, t), Color(SUN.lerp(SKY_HORIZON, 0.4), 0.018 + 0.03 * t * t))
	draw_circle(_sun, h * 0.05, Color(SUN, 0.97))
	draw_circle(_sun, h * 0.043, Color(1, 1, 0.95))
	# Far ridges.
	for f in _far:
		draw_polygon(f[0], f[1])
	# The massif.
	for t in _tris:
		draw_colored_polygon(t[0], t[1])
	# Summit flag.
	var fp := _flag_pos + Vector2(0, -2)
	draw_line(fp, fp + Vector2(0, -26) * (h / 720.0), UIStyle.INK, 2.0)
	var fl := fp + Vector2(0, -26) * (h / 720.0)
	draw_colored_polygon(PackedVector2Array([fl, fl + Vector2(18, 5) * (h / 720.0), fl + Vector2(0, 10) * (h / 720.0)]), UIStyle.BURNT)
	# Low haze band over the foot of the mountain.
	UIStyle.draw_vgradient(self, Rect2(0, h * 0.66, w, h * 0.14), Color(SKY_LOW, 0.0), Color(SKY_LOW, 0.35))
	draw_colored_polygon(_hill, Color("3b3525"))
	for p in _pines:
		draw_colored_polygon(p[0], p[1])


## Clouds drift slowly left to right and wrap.
func _draw_clouds() -> void:
	var w := size.x
	var h := size.y
	var specs := [[0.18, 0.22, 1.0, 6.0], [0.55, 0.30, 0.8, 4.0], [0.88, 0.18, 1.2, 7.5], [0.35, 0.40, 0.7, 3.0], [0.72, 0.43, 0.9, 5.0]]
	for s in specs:
		var x := fposmod(float(s[0]) * w + _time * float(s[3]), w + 400.0) - 200.0
		var y: float = float(s[1]) * h
		var k: float = float(s[2]) * h / 720.0
		var col := Color("fbe3c4", 0.2 if not _painted.is_empty() else 0.32)
		for j in 5:
			var off := Vector2((j - 2) * 34.0 * k, -absf(j - 2.0) * -6.0 * k - (10.0 * k if j == 2 else 0.0))
			_ellipse(_clouds, Vector2(x, y) + off, Vector2(46.0, 18.0) * k * (1.2 - absf(j - 2.0) * 0.18), col)
		_ellipse(_clouds, Vector2(x, y + 8.0 * k), Vector2(120.0, 10.0) * k, Color("c98a7a", 0.18))


func _ellipse(ci: CanvasItem, c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	ci.draw_colored_polygon(pts, col)


## The crag, its sun rim and the climber with a swaying rope.
func _draw_front() -> void:
	var h := size.y
	for t in _crag:
		_front.draw_colored_polygon(t[0], t[1])
	# Rim light on the crag's top edge.
	var w := size.x
	var rim := PackedVector2Array([Vector2(w * 0.76, h * 0.74), Vector2(w * 0.79, h * 0.63), Vector2(w * 0.815, h * 0.55), Vector2(w * 0.86, h * 0.50), Vector2(w * 0.905, h * 0.47), Vector2(w * 0.95, h * 0.50), Vector2(w + 10, h * 0.46)])
	_front.draw_polyline(rim, Color("f7b26a", 0.85), 2.5 * h / 720.0, true)
	_draw_climber(_climber_pos, _climber_scale)


func _draw_climber(p: Vector2, k: float) -> void:
	var ci := _front
	var sway := sin(_time * 1.3) * 3.0 * k
	var reach := sin(_time * 0.9) * 2.0 * k
	# Rope from the harness down the face, swaying a little.
	var rope := PackedVector2Array()
	for i in 12:
		var t := i / 11.0
		rope.append(p + Vector2(4 * k + sin(t * PI) * sway * 2.0 - t * 18.0 * k, 14 * k + t * 230.0 * k))
	ci.draw_polyline(rope, Color("e8d6a8"), 1.6 * k, true)
	# Legs (charcoal), bent, toes on the rock.
	var hip := p + Vector2(0, 12) * k
	ci.draw_polyline(PackedVector2Array([hip, hip + Vector2(10, 10) * k, hip + Vector2(14, 22) * k]), UIStyle.CHARCOAL, 4.5 * k)
	ci.draw_polyline(PackedVector2Array([hip, hip + Vector2(-4, 12) * k, hip + Vector2(5, 24) * k]), UIStyle.CHARCOAL_2, 4.5 * k)
	# Backpack.
	ci.draw_rect(Rect2(p + Vector2(-11, -12) * k, Vector2(8, 16) * k), UIStyle.EARTH)
	# Torso: orange jacket, leaning into the wall (to the right).
	var torso := PackedVector2Array([p + Vector2(-5, -14) * k, p + Vector2(6, -12) * k, p + Vector2(5, 13) * k, p + Vector2(-5, 12) * k])
	ci.draw_colored_polygon(torso, UIStyle.BURNT)
	ci.draw_line(p + Vector2(4, -12) * k, p + Vector2(4, 12) * k, Color("f08a45"), 2.0 * k)
	# Arms: one reaching up for a hold, one lower.
	var sh := p + Vector2(3, -11) * k
	ci.draw_polyline(PackedVector2Array([sh, sh + Vector2(8, -10) * k, sh + Vector2(12, -24 + reach) * k]), UIStyle.BURNT_DEEP, 3.5 * k)
	ci.draw_polyline(PackedVector2Array([sh, sh + Vector2(10, 2) * k, sh + Vector2(13, -6) * k]), UIStyle.BURNT, 3.5 * k)
	ci.draw_circle(sh + Vector2(12, -24 + reach) * k, 2.2 * k, Color("e8c29a"))
	# Head with a white helmet.
	var head := p + Vector2(4, -19) * k
	ci.draw_circle(head, 5.0 * k, Color("e8c29a"))
	ci.draw_arc(head + Vector2(0, -1) * k, 5.6 * k, PI * 1.0, PI * 2.0, 10, Color("f6f1e6"), 4.0 * k)


## Warm motes drifting up through the light.
func _draw_motes() -> void:
	var w := size.x
	var h := size.y
	for i in 48:
		var fx := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		var fy := fposmod(sin(i * 78.233) * 12345.678, 1.0)
		var speed := 6.0 + fposmod(i * 7.3, 11.0)
		var x := fx * w + sin(_time * 0.4 + i) * 12.0
		var y := fposmod(fy * h - _time * speed, h)
		var a := 0.25 + 0.25 * sin(_time * 1.7 + i * 0.7)
		_motes.draw_circle(Vector2(x, y), 1.2 + fposmod(i * 0.37, 1.4), Color(1.0, 0.9, 0.7, a))
