class_name FeedbackLayer
extends Control
## Short, satisfying feedback drawn over the 3D view, mostly right next to
## the climber: floating numbers and words, spark bursts, shield rings, and
## glowing orbs that fly from a card to the climber or a HUD value.
## Presentation only: nothing here feeds back into the simulation.

var _sparks: Array = []   # [pos, vel, life, max_life, color, size]
var _rings: Array = []    # [pos, life, max_life, color, radius]
var _orbs: Array = []     # [from, to, t, duration, color, callback]
## Coloured glow around the screen's edges (polish item 8): colour, life, max life, strength.
var _edge: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Floating text that pops in, rises and fades.
func popup(text: String, color: Color, at: Vector2, font_size: int = 26, rise: float = 46.0, hold: float = 0.6, delay: float = 0.0, mark: int = ColourMarks.Mark.NONE) -> Label:
	var l := UIStyle.label(self, text, font_size, color, UIStyle.display_font(900), 9)
	if mark != ColourMarks.Mark.NONE and ColourMarks.on():
		# Colour-blind help: the outcome's shape just left of the word.
		var tw := UIStyle.display_font(900).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var m := Control.new()
		m.name = "ColourMark"
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var r := font_size * 0.36
		m.draw.connect(func() -> void: ColourMarks.draw(m, mark, Vector2(210.0 - tw * 0.5 - r - 10.0, (font_size + 12) * 0.5), r, color))
		l.add_child(m)
	# A soft dark shadow under the outline so the words read on bright rock too.
	l.add_theme_color_override("font_shadow_color", Color(0.05, 0.03, 0.02, 0.7))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_constant_override("shadow_outline_size", 14)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(420, font_size + 12)
	l.position = at - Vector2(210, font_size * 0.6)
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2(0.4, 0.4)
	l.modulate.a = 0.0
	var t := l.create_tween()
	t.tween_interval(delay)
	t.tween_property(l, "modulate:a", 1.0, 0.05)
	t.parallel().tween_property(l, "scale", Vector2(1.15, 1.15), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "scale", Vector2.ONE, 0.1)
	t.tween_property(l, "position:y", l.position.y - rise, hold + 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.4).set_delay(hold)
	t.tween_callback(l.queue_free)
	return l


## Seconds a nudge chip takes, pop to gone (Stage 6: short, so a long chain
## never piles up).
const CHIP_TIME := 0.5


## A small chip ("+30", "x1.5 mult") that pops off a card in the build row
## and rises a little as it fades (Stage 6, the big moment). [param at] is
## the chip's centre to start from.
func chip(text: String, color: Color, at: Vector2, delay: float = 0.0) -> Label:
	var l := UIStyle.label(self, text, 15, color, UIStyle.display_font(900), 5)
	l.name = "NudgeChip"
	var sb := UIStyle.box(UIStyle.CHARCOAL, 7, color.darkened(0.15), 2).duplicate()
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	l.add_theme_stylebox_override("normal", sb)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.reset_size()
	var sz := l.get_combined_minimum_size()
	l.size = sz
	l.position = at - sz * 0.5
	l.pivot_offset = sz * 0.5
	l.scale = Vector2(0.5, 0.5)
	l.modulate.a = 0.0
	var t := l.create_tween()
	if delay > 0.0:
		t.tween_interval(delay)
	t.tween_property(l, "modulate:a", 1.0, 0.04)
	t.parallel().tween_property(l, "scale", Vector2(1.12, 1.12), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "scale", Vector2.ONE, 0.06)
	t.parallel().tween_property(l, "position:y", l.position.y - 34.0, CHIP_TIME - 0.04).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.16).set_delay(CHIP_TIME - 0.24)
	t.tween_callback(l.queue_free)
	return l


## The SMASHED moment's banner (Stage 6): a chalk word on a dark plaque with
## a gold rim and a tally gate either side, popped in, held, then lifted
## away. It takes no input.
func smash_banner(text: String, sub: String, at: Vector2) -> Control:
	var b := Control.new()
	b.name = "SmashBanner"
	b.set_meta(&"popup", true)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := UIStyle.display_font(900)
	var w := maxf(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x + 190.0, 380.0)
	b.size = Vector2(w, 98)
	b.position = at - b.size * 0.5
	b.pivot_offset = b.size * 0.5
	b.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, b.size)
		b.draw_style_box(UIStyle.box(Color(0, 0, 0, 0.5), 14), Rect2(r.position + Vector2(0, 6), r.size))
		b.draw_style_box(UIStyle.box(UIStyle.CHARCOAL, 14, UIStyle.GOLD, 3), r)
		b.draw_style_box(UIStyle.box(Color(0, 0, 0, 0), 10, Color(UIStyle.GOLD, 0.45), 1), r.grow(-7))
		UIStyle.draw_text_centered(b, f, Vector2(w * 0.5, 40), text, 46, UIStyle.GOLD, 8, UIStyle.INK)
		UIStyle.draw_text_centered(b, UIStyle.body_heavy(), Vector2(w * 0.5, 76), sub, 15, UIStyle.CREAM, 4, UIStyle.INK)
		# A chalked five-bar gate each side: the tally kept twice over.
		StoryArt.draw_tally(b, Vector2(26, 49), 44, 1.0, 5)
		StoryArt.draw_tally(b, Vector2(w - 70, 49), 44, 1.0, 5))
	add_child(b)
	b.scale = Vector2(0.45, 0.45)
	b.modulate.a = 0.0
	var t := b.create_tween()
	t.tween_property(b, "modulate:a", 1.0, 0.06)
	t.parallel().tween_property(b, "scale", Vector2(1.12, 1.12), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(b, "scale", Vector2.ONE, 0.08)
	t.tween_interval(0.85)
	t.tween_property(b, "position:y", b.position.y - 36.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(b, "modulate:a", 0.0, 0.35)
	t.tween_callback(b.queue_free)
	return b


## Fades out one floating word (or banner) at once, if it is still up.
func fade_out(c: Control, time: float = 0.12) -> void:
	if c == null or not is_instance_valid(c) or c.is_queued_for_deletion() or c.has_meta(&"fading"):
		return
	c.set_meta(&"fading", true)
	var t := c.create_tween()
	t.tween_property(c, "modulate:a", 0.0, time)
	t.tween_callback(c.queue_free)


## Fades out every floating word already up (a decision window is opening
## over them). Words popped after this call are left alone.
## Fix (24 Dec 2026 playtest): the last move's "PERFECT +113" sat on top of
## the pause's banner ("HAZARD AHEAD"), worst at x2 and x4 speed.
func fade_popups(time: float = 0.15) -> void:
	for c in get_children():
		if (c is Label or c.has_meta(&"popup")) and not c.is_queued_for_deletion() and not c.has_meta(&"fading"):
			c.set_meta(&"fading", true)
			var t := c.create_tween()
			t.tween_property(c, "modulate:a", 0.0, time)
			t.tween_callback(c.queue_free)


## A ring of sparks.
func burst(at: Vector2, color: Color, count: int = 18, speed: float = 220.0, spark_size: float = 4.0) -> void:
	for i in count:
		var a := TAU * float(i) / count + randf() * 0.3
		var v := Vector2(cos(a), sin(a)) * speed * (0.55 + randf() * 0.6)
		var life := 0.45 + randf() * 0.35
		_sparks.append([at, v, life, life, color, spark_size * (0.7 + randf() * 0.6)])
	set_process(true)


## An expanding ring (a shield blocking a hazard, a card landing).
func ring(at: Vector2, color: Color, radius: float = 70.0, duration: float = 0.55) -> void:
	_rings.append([at, duration, duration, color, radius])
	set_process(true)


## A glowing orb flying along an arc; [param on_arrive] runs when it lands.
func orb(from: Vector2, to: Vector2, color: Color, duration: float = 0.45, on_arrive: Callable = Callable()) -> void:
	_orbs.append([from, to, 0.0, duration, color, on_arrive])
	set_process(true)


## A glow around the screen's edges that fades (red on a slip, gold on a
## big combo). Halved with Reduce flashes on.
func edge_flash(color: Color, strength: float = 0.45, time: float = 0.6) -> void:
	if GameSettings.reduce_flashes:
		strength *= 0.4
	_edge = [color, time, time, strength]
	queue_redraw()


func _process(delta: float) -> void:
	if not _edge.is_empty():
		_edge[1] -= delta
		if _edge[1] <= 0.0:
			_edge = []
		queue_redraw()
	for s in _sparks:
		s[0] += s[1] * delta
		s[1] *= 0.9
		s[1].y += 260.0 * delta
		s[2] -= delta
	_sparks = _sparks.filter(func(s: Array) -> bool: return s[2] > 0.0)
	for r in _rings:
		r[1] -= delta
	_rings = _rings.filter(func(r: Array) -> bool: return r[1] > 0.0)
	var arrived: Array = []
	for o in _orbs:
		o[2] += delta / o[3]
		if o[2] >= 1.0:
			arrived.append(o)
	for o in arrived:
		_orbs.erase(o)
		burst(o[1], o[4], 10, 140.0, 3.0)
		var cb: Callable = o[5]
		if cb.is_valid():
			cb.call()
	queue_redraw()
	if _sparks.is_empty() and _rings.is_empty() and _orbs.is_empty():
		set_process(false)


func _draw() -> void:
	if not _edge.is_empty():
		var a: float = _edge[3] * clampf(_edge[1] / _edge[2], 0.0, 1.0)
		var c: Color = _edge[0]
		var depth := size.y * 0.16
		UIStyle.draw_vgradient(self, Rect2(0, 0, size.x, depth), Color(c, a), Color(c, 0))
		UIStyle.draw_vgradient(self, Rect2(0, size.y - depth, size.x, depth), Color(c, 0), Color(c, a))
		for i in 12:
			var f := float(i) / 12.0
			var w := depth * 0.9 / 12.0
			draw_rect(Rect2(i * w, 0, w + 1, size.y), Color(c, a * (1.0 - f)))
			draw_rect(Rect2(size.x - (i + 1) * w, 0, w + 1, size.y), Color(c, a * (1.0 - f)))
	for r in _rings:
		var t: float = 1.0 - r[1] / r[2]
		var col: Color = r[3]
		draw_arc(r[0], r[4] * (0.3 + 0.7 * t), 0, TAU, 48, Color(col, 1.0 - t), 6.0 * (1.0 - t) + 1.0, true)
		draw_arc(r[0], r[4] * (0.2 + 0.6 * t), 0, TAU, 48, Color(Color.WHITE, 0.5 * (1.0 - t)), 2.0, true)
	for s in _sparks:
		var k: float = s[2] / s[3]
		var col: Color = s[4]
		var p: Vector2 = s[0]
		var sz: float = s[5] * k
		UIStyle.draw_diamond(self, p, sz + 1.5, Color(col.lightened(0.5), 0.35 * k))
		UIStyle.draw_diamond(self, p, sz, Color(col, k))
	for o in _orbs:
		var t: float = clampf(o[2], 0.0, 1.0)
		var from: Vector2 = o[0]
		var to: Vector2 = o[1]
		var col: Color = o[4]
		var ctrl := (from + to) * 0.5 + Vector2(0, -minf(160.0, from.distance_to(to) * 0.45))
		for k in 6:
			var tt := maxf(t - k * 0.04, 0.0)
			var p := _bezier(from, ctrl, to, tt)
			draw_circle(p, 9.0 - k * 1.3, Color(col, 0.55 - k * 0.08))
		var head := _bezier(from, ctrl, to, t)
		draw_circle(head, 6.0, Color(1, 0.97, 0.88))


static func _bezier(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return a * u * u + b * 2.0 * u * t + c * t * t
