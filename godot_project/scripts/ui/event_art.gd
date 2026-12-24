class_name EventArt
extends Control
## Code-drawn picture for a map event (placeholder art, like the card
## illustrations). The sky and rock take the act's colours; [member art]
## picks the scene. A painted picture saved as
## assets/ui/events/<event id>.webp (or <art>.webp) replaces it (ArtSlots,
## prompts in documentation/ART_PROMPTS.md).

var art: StringName = &"storm":
	set(v):
		art = v
		queue_redraw()
var sky_top: Color = Color(0.36, 0.55, 0.82)
var sky_bottom: Color = Color(0.74, 0.82, 0.92)
var rock: Color = Color("c98a55")
var rock_dark: Color = Color("8a5a38")
var _t: float = 0.0
## The event's own id: its painted picture can be its own, or shared by art.
var event_id: StringName = &"":
	set(v):
		event_id = v
		queue_redraw()


## File names from the lore plan's prompts (LORE_INTEGRATION.md) that
## differ from "event_<id>".
const LORE_NAMES := {&"cairn": "event_old_cairn", &"high_view": "event_view_from_ridge"}


## The painted picture for this event, or null (the code-drawn one is used).
## Takes the names in ART_PROMPTS.md ("storm") and in the lore plan
## ("event_storm"), then the shared scene ("climber").
func painted() -> Texture2D:
	var names: Array = [event_id, "event_%s" % event_id, LORE_NAMES.get(event_id, ""), art]
	var tex := ArtSlots.texture("events", names)
	if tex == null and STAND_INS.has(event_id):
		tex = ArtSlots.texture(STAND_INS[event_id][0], [STAND_INS[event_id][1]])
	return tex


## v0.2's new events borrow a painting that fits until their own is painted
## (folder under assets/ui/, file name). Their own picture, saved as
## events/event_<id>.webp, takes over by itself.
const STAND_INS := {
	&"gerald_revenge": ["events", "event_abandoned_camp"],
	&"biscuit_runs_off": ["panels", "map_trader"],
	&"apex_drone": ["events", "event_other_expedition"],
	&"letter_in_tin": ["events", "event_buried_cache"],
	&"mags_old_route": ["events", "event_fixed_rope"],
}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _process(delta: float) -> void:
	_t += delta
	if painted() != null:
		return
	if art == &"storm" or art == &"hut" or art == &"view":
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var tex := painted()
	if tex != null:
		ArtSlots.draw_cover(self, tex, Rect2(0, 0, w, h))
		UIStyle.draw_vgradient(self, Rect2(0, h * 0.82, w, h * 0.18), Color(0, 0, 0, 0), Color(0, 0, 0, 0.3))
		return
	var top := sky_top
	var bottom := sky_bottom
	if art == &"storm":
		top = top.darkened(0.55)
		bottom = bottom.darkened(0.45)
	elif art == &"cave":
		top = Color("10263a")
		bottom = Color("2b5878")
	UIStyle.draw_vgradient(self, Rect2(0, 0, w, h), top, bottom)
	if art != &"cave":
		# Far range and a near slope.
		draw_colored_polygon(PackedVector2Array([Vector2(0, h * 0.62), Vector2(w * 0.18, h * 0.42), Vector2(w * 0.34, h * 0.55), Vector2(w * 0.55, h * 0.32), Vector2(w * 0.78, h * 0.5), Vector2(w, h * 0.4), Vector2(w, h), Vector2(0, h)]), bottom.darkened(0.25).lerp(rock_dark, 0.3))
		draw_colored_polygon(PackedVector2Array([Vector2(0, h * 0.78), Vector2(w * 0.4, h * 0.7), Vector2(w * 0.7, h * 0.76), Vector2(w, h * 0.68), Vector2(w, h), Vector2(0, h)]), rock_dark)
	match art:
		&"storm":
			_storm(w, h)
		&"climber":
			_ledge_climber(w, h)
		&"cache":
			_cache(w, h)
		&"rope":
			_rope(w, h)
		&"hut":
			_hut(w, h)
		&"camp":
			_camp(w, h)
		&"boulder":
			_boulder(w, h)
		&"cairn":
			_cairn(w, h)
		&"cave":
			_cave(w, h)
		&"crevasse":
			_crevasse(w, h)
		&"view":
			_view(w, h)
	# Vignette.
	draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.0))
	UIStyle.draw_vgradient(self, Rect2(0, h * 0.82, w, h * 0.18), Color(0, 0, 0, 0), Color(0, 0, 0, 0.35))


func _cloud(c: Vector2, s: float, col: Color) -> void:
	for p in [Vector2(-1.0, 0.1), Vector2(-0.4, -0.25), Vector2(0.3, -0.3), Vector2(0.9, 0.05), Vector2(0, 0.15)]:
		draw_circle(c + p * s, s * 0.55, col)


func _storm(w: float, h: float) -> void:
	_cloud(Vector2(w * 0.35, h * 0.2), 46, Color("3a3f4a"))
	_cloud(Vector2(w * 0.72, h * 0.16), 40, Color("2c3039"))
	var flick := 0.5 + 0.5 * sin(_t * 9.0)
	if fmod(_t, 2.4) < 0.18:
		draw_polyline(PackedVector2Array([Vector2(w * 0.55, h * 0.24), Vector2(w * 0.5, h * 0.38), Vector2(w * 0.57, h * 0.4), Vector2(w * 0.49, h * 0.58)]), Color(1, 0.95, 0.7, 0.9), 3.0, true)
	for i in 26:
		var x := fmod(i * 37.0 + _t * 60.0, w)
		var y := fmod(i * 53.0 + _t * 220.0, h * 0.75) + h * 0.22
		draw_line(Vector2(x, y), Vector2(x - 3, y + 9), Color(0.85, 0.9, 1.0, 0.35 + 0.2 * flick), 1.5)
	_figure(Vector2(w * 0.3, h * 0.72), 0.9, false)


## A small climber: seated or standing, with a pack.
func _figure(feet: Vector2, s: float, seated: bool) -> void:
	var body := UIStyle.BURNT.darkened(0.1)
	var skin := Color("e9c39a")
	var hip := feet + Vector2(0, -22) * s if not seated else feet + Vector2(0, -6) * s
	var neck := hip + Vector2(0, -24) * s
	draw_rect(Rect2(neck + Vector2(-12, 2) * s, Vector2(10, 18) * s), Color("4c6a3a"))  # pack
	draw_line(hip, neck, body, 7 * s)
	draw_circle(neck + Vector2(0, -7) * s, 6 * s, skin)
	draw_line(neck + Vector2(0, 4) * s, neck + Vector2(10, 14) * s, body, 4 * s)
	if seated:
		draw_line(hip, hip + Vector2(16, 0) * s, Color("3b3f52"), 5 * s)
		draw_line(hip + Vector2(16, 0) * s, hip + Vector2(18, 10) * s, Color("3b3f52"), 5 * s)
	else:
		draw_line(hip, feet + Vector2(-6, 0) * s, Color("3b3f52"), 5 * s)
		draw_line(hip, feet + Vector2(6, 0) * s, Color("3b3f52"), 5 * s)


func _ledge_climber(w: float, h: float) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.1, h * 0.7), Vector2(w * 0.7, h * 0.66), Vector2(w * 0.74, h * 0.74), Vector2(w * 0.08, h * 0.78)]), rock.darkened(0.1))
	_figure(Vector2(w * 0.36, h * 0.67), 1.2, true)
	_figure(Vector2(w * 0.62, h * 0.66), 1.0, false)


func _cache(w: float, h: float) -> void:
	for i in 14:
		draw_circle(Vector2(w * (0.15 + 0.05 * i), h * (0.8 + 0.03 * sin(i * 1.7))), 10 + (i % 3) * 3, rock.darkened(0.15 + 0.05 * (i % 2)))
	var r := Rect2(Vector2(w * 0.36, h * 0.6), Vector2(w * 0.3, h * 0.17))
	draw_rect(r.grow(2), UIStyle.INK)
	draw_rect(r, Color("7a5a3c"))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 8)), Color("9a7650"))
	draw_circle(r.get_center(), 8, UIStyle.GOLD)
	draw_circle(r.get_center(), 4, UIStyle.GOLD.darkened(0.35))


func _rope(w: float, h: float) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.25, 0), Vector2(w * 0.8, 0), Vector2(w * 0.86, h), Vector2(w * 0.2, h)]), rock)
	for i in 6:
		draw_line(Vector2(w * (0.3 + 0.09 * i), h * 0.1 * i), Vector2(w * (0.36 + 0.08 * i), h * (0.1 * i + 0.3)), rock_dark, 2.0)
	var pts := PackedVector2Array()
	for i in 12:
		pts.append(Vector2(w * 0.52 + sin(i * 0.9) * 6.0, h * 0.06 + i * h * 0.08))
	draw_polyline(pts, Color("d0b070"), 3.0, true)
	draw_circle(Vector2(w * 0.52, h * 0.06), 5, Color("8a8a90"))
	draw_line(Vector2(w * 0.5, h * 0.48), Vector2(w * 0.56, h * 0.5), Color("5a4a30"), 3.0)  # a frayed bit


func _hut(w: float, h: float) -> void:
	var base := Vector2(w * 0.5, h * 0.76)
	draw_rect(Rect2(base + Vector2(-60, -50), Vector2(120, 50)), Color("8f8478"))
	draw_colored_polygon(PackedVector2Array([base + Vector2(-72, -48), base + Vector2(0, -92), base + Vector2(72, -48)]), Color("5b3b27"))
	draw_rect(Rect2(base + Vector2(-12, -32), Vector2(24, 32)), UIStyle.INK)
	draw_rect(Rect2(base + Vector2(26, -36), Vector2(20, 16)), Color(1, 0.8, 0.45))
	draw_rect(Rect2(base + Vector2(30, -96), Vector2(12, 26)), Color("6a6058"))
	for i in 4:
		var p := base + Vector2(36 + sin(_t * 1.5 + i) * 6.0, -104 - i * 18)
		draw_circle(p, 8 + i * 2, Color(0.9, 0.9, 0.92, 0.35 - i * 0.07))


func _camp(w: float, h: float) -> void:
	var c := Vector2(w * 0.48, h * 0.76)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-70, 0), c + Vector2(-8, -70), c + Vector2(60, 0)]), Color("c9783a"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -70), c + Vector2(20, -30), c + Vector2(4, -22), c + Vector2(-6, -40)]), Color("8a4a20"))  # the tear
	draw_colored_polygon(PackedVector2Array([c + Vector2(-14, 0), c + Vector2(-6, -34), c + Vector2(4, 0)]), UIStyle.INK)
	draw_rect(Rect2(c + Vector2(64, -18), Vector2(26, 18)), Color("4c6a3a"))
	draw_line(c + Vector2(-90, 0), c + Vector2(100, 0), rock.darkened(0.2), 3.0)


func _boulder(w: float, h: float) -> void:
	var c := Vector2(w * 0.5, h * 0.62)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-90, 50), c + Vector2(-70, -30), c + Vector2(-10, -64), c + Vector2(60, -40), c + Vector2(96, 30), c + Vector2(80, 54)]), rock)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-10, -64), c + Vector2(60, -40), c + Vector2(96, 30), c + Vector2(30, 0)]), rock_dark)
	for p in [Vector2(-40, -10), Vector2(-20, -36), Vector2(10, -20), Vector2(36, -44), Vector2(-56, 20)]:
		draw_circle(c + p, 6, Color(1, 1, 1, 0.65))
	_figure(Vector2(w * 0.18, h * 0.8), 0.8, false)


func _cairn(w: float, h: float) -> void:
	var c := Vector2(w * 0.5, h * 0.8)
	var y := 0.0
	for i in 7:
		var rw := 46.0 - i * 5.0
		draw_style_box(UIStyle.box(rock.lerp(Color("9a948a"), 0.5).darkened(0.08 * (i % 2)), int(rw * 0.4)), Rect2(c + Vector2(-rw, y - 20), Vector2(rw * 2, 22)))
		y -= 19.0
	draw_line(c + Vector2(0, y - 2), c + Vector2(0, y - 30), UIStyle.CREAM, 2.0)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, y - 30), c + Vector2(22, y - 24), c + Vector2(0, y - 18)]), UIStyle.BURNT)


func _cave(w: float, h: float) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(w * 0.8, h), Vector2(w * 0.75, h * 0.4), Vector2(w * 0.5, h * 0.22), Vector2(w * 0.25, h * 0.4), Vector2(w * 0.2, h), Vector2(0, h)]), Color("a9d4f0"))
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.25, h * 0.4), Vector2(w * 0.5, h * 0.22), Vector2(w * 0.75, h * 0.4), Vector2(w * 0.8, h), Vector2(w * 0.2, h)]), Color("0c1a28"))
	for i in 5:
		draw_colored_polygon(PackedVector2Array([Vector2(w * (0.1 + 0.2 * i), 0), Vector2(w * (0.14 + 0.2 * i), h * 0.14), Vector2(w * (0.18 + 0.2 * i), 0)]), Color("e6f4ff"))
	var glint := 0.5 + 0.5 * sin(_t * 3.0)
	draw_circle(Vector2(w * 0.52, h * 0.72), 5, Color(1, 0.9, 0.5, 0.6 + 0.4 * glint))


func _crevasse(w: float, h: float) -> void:
	draw_rect(Rect2(0, h * 0.62, w, h * 0.38), Color("e8f0f8"))
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.38, h * 0.62), Vector2(w * 0.62, h * 0.62), Vector2(w * 0.56, h), Vector2(w * 0.44, h)]), Color("1d3a55"))
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.36, h * 0.6), Vector2(w * 0.64, h * 0.6), Vector2(w * 0.6, h * 0.66), Vector2(w * 0.4, h * 0.66)]), Color("f6fbff"))
	_figure(Vector2(w * 0.24, h * 0.66), 0.9, false)


func _view(w: float, h: float) -> void:
	draw_circle(Vector2(w * 0.72, h * 0.26), 26 + 2 * sin(_t), Color(1, 0.92, 0.65, 0.9))
	for i in 3:
		var y := h * (0.55 + 0.1 * i)
		var col := sky_bottom.lerp(rock_dark, 0.25 + 0.25 * i)
		var pts := PackedVector2Array([Vector2(0, y)])
		for k in 7:
			pts.append(Vector2(w * k / 6.0, y - 22 * absf(sin(k * 1.3 + i))))
		pts.append(Vector2(w, h))
		pts.append(Vector2(0, h))
		draw_colored_polygon(pts, col)
	_figure(Vector2(w * 0.3, h * 0.86), 1.1, true)
