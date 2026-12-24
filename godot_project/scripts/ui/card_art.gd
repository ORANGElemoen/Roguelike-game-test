@tool
class_name CardArt
extends Control
## Code-drawn placeholder illustration for a card, one scene per card id.
## Each card gets its own palette and emblem so cards are told apart at a
## glance.
##
## Painted art slots in with no code (ArtSlots): save the picture as
## assets/ui/cards/<card id>.webp (or .png / .jpg), e.g.
## assets/ui/cards/mirror_move.png, and it replaces the placeholder
## everywhere the card shows (cropped to fill, so 1216 x 832 works). Upgraded
## cards and copies use the original's picture. Hazard pictures use the
## ids "hazard_<name>" and live in assets/ui/hazards/<name>. See
## documentation/NEW_CARD_ART_PROMPTS.md. Map stop, end-of-run and trader
## pictures are in assets/ui/panels/ (map_climb, end_summit, trader_stall...).

## Art ids that share a painting. Empty since 23 Dec 2026: every hazard has
## its own painting in assets/ui/hazards/. Add a line here only for a new
## hazard that should borrow another's picture until its own is painted.
const ALIASES := {}

@export var art_id: StringName = &"":
	set(value):
		art_id = value
		queue_redraw()
## 0..1: extra glow for hover / activation.
var glow: float = 0.0:
	set(value):
		glow = value
		queue_redraw()

const SCENES := {
	&"calculated_risk": [Color("2c4a63"), Color("8db6cf"), Color("5b8fb0")],
	&"adrenaline_rush": [Color("5a1a1a"), Color("e8834a"), Color("d6493a")],
	&"last_push": [Color("6b3a1a"), Color("f6d58a"), Color("e9a93b")],
	&"dynamic_climber": [Color("4a2414"), Color("f0a15e"), Color("d8692c")],
	&"flow_state": [Color("232a5a"), Color("9aa8e8"), Color("6f7fd0")],
	&"summiteers_watch": [Color("3c2c17"), Color("d9c08a"), Color("b8954a")],
	&"precision_footwork": [Color("1f3a26"), Color("b7d79a"), Color("6aa06a")],
	&"safer_route": [Color("2f3a22"), Color("c9d8a0"), Color("7e9a5a")],
	&"hazard": [Color("3a1d14"), Color("d9935a"), Color("e85d43")],
	&"rest": [Color("1c2a3a"), Color("8fb2cf"), Color("e9a93b")],
	&"start": [Color("3a2418"), Color("e9b884"), Color("d8692c")],
	# Card pool, batch 2: palette here, emblem from EMBLEMS below.
	&"chalk_up": [Color("2a2c33"), Color("e8e4dc"), Color("b9b2a4")],
	&"steady_breathing": [Color("1b3346"), Color("a9d4f0"), Color("58ade0")],
	&"hazard_reader": [Color("3a2a14"), Color("e9c27a"), Color("c98a35")],
	&"climbing_rhythm": [Color("3d2216"), Color("f2b278"), Color("e0803a")],
	&"quick_thinking": [Color("2e2346"), Color("c7b4f0"), Color("8f74d6")],
	&"bold_line": [Color("4a1616"), Color("f29b7a"), Color("d6493a")],
	&"second_wind": [Color("163a3a"), Color("9fe0d6"), Color("4fb3a5")],
	&"nerves_of_steel": [Color("26282c"), Color("c4ccd6"), Color("8a96a6")],
	&"unstoppable_pace": [Color("4a3010"), Color("f6d58a"), Color("f2b542")],
	&"crux_master": [Color("3a1838"), Color("e6a6dc"), Color("b45aa6")],
	&"sticky_gloves": [Color("3b2414"), Color("e6b483"), Color("b8743f")],
	&"chalk_bag": [Color("2f2b26"), Color("efe6d4"), Color("a89a80")],
	&"approach_shoes": [Color("24301c"), Color("c9d8a0"), Color("7e9a5a")],
	&"precision_crampons": [Color("1a2c3c"), Color("cfe6f5"), Color("7fb0d0")],
	&"guide_rope": [Color("3c2a14"), Color("ecc66e"), Color("c9963a")],
	&"trail_rations": [Color("3a2a1c"), Color("e3c59a"), Color("a8794a")],
	&"emergency_supplies": [Color("4a1a14"), Color("f2a48a"), Color("e85d43")],
	&"deep_breath": [Color("16304a"), Color("b8dcf4"), Color("58ade0")],
	&"chalk_pause": [Color("2c2a28"), Color("eee4d0"), Color("c0a983")],
	&"dyno": [Color("4a2010"), Color("f8c070"), Color("e8834a")],
	&"read_the_rock": [Color("1e2a3a"), Color("c0d4ea"), Color("6f8fb8")],
	&"all_in": [Color("3c1414"), Color("f6d58a"), Color("e9a93b")],
	&"brace": [Color("232c3a"), Color("b8c8dc"), Color("6f8fb8")],
	&"rest_step": [Color("1c2e2a"), Color("b0dccd"), Color("5aa58c")],
	&"warm_up": [Color("4a2414"), Color("f6c58a"), Color("e8834a")],
	&"big_reach": [Color("3a2614"), Color("f0c890"), Color("c98a55")],
	&"bolt_anchor": [Color("2a2a2e"), Color("d0d4dc"), Color("9098a8")],
	&"crimp_focus": [Color("341a3c"), Color("dcb4ec"), Color("a874c8")],
	# Card batch 3 (22 Dec 2026).
	&"mirror_move": [Color("1f2a44"), Color("c8d4f4"), Color("8ea2e0")],
	&"ice_in_the_veins": [Color("14283c"), Color("b8e2f6"), Color("5fb4dc")],
	&"pitch_by_pitch": [Color("3a2a16"), Color("f0cf96"), Color("d09a4a")],
	&"grit": [Color("3c1e12"), Color("eeaa7c"), Color("c8643a")],
	&"patient_line": [Color("26341e"), Color("d2e2a8"), Color("8eaa62")],
	&"climbing_helmet": [Color("3a2016"), Color("f2b88a"), Color("e0703c")],
	&"down_mittens": [Color("1c2c40"), Color("d4e4f4"), Color("88aedc")],
	&"insulated_boots": [Color("2e2418"), Color("e8cfa4"), Color("b08a58")],
	&"locking_carabiner": [Color("28282e"), Color("dadce4"), Color("e9a93b")],
	&"dig_deep": [Color("401812"), Color("f4b08a"), Color("e05a3a")],
	&"send_it": [Color("3e1a10"), Color("f8d080"), Color("f08a3a")],
	&"warm_hands": [Color("3e2010"), Color("f8c890"), Color("f09a4a")],
	&"pace_yourself": [Color("1a3030"), Color("b4e0d4"), Color("5aaa96")],
	# Card batch 4: the four builds (24 Dec 2026).
	&"iron_grip": [Color("3e2010"), Color("f2b278"), Color("e0803a")],
	&"white_knuckles": [Color("3a2a20"), Color("f4e2c8"), Color("e0803a")],
	&"death_grip": [Color("4a1414"), Color("f29b7a"), Color("d6493a")],
	&"shake_out": [Color("1c2e3a"), Color("b8dcf4"), Color("e0803a")],
	&"long_haul": [Color("16304a"), Color("b8dcf4"), Color("58ade0")],
	&"second_lungs": [Color("163a3a"), Color("9fe0d6"), Color("4fb3a5")],
	&"grind": [Color("26282c"), Color("c4ccd6"), Color("58ade0")],
	&"big_push": [Color("1a2c4a"), Color("c0d8f4"), Color("e9a93b")],
	&"ride_it_out": [Color("4a3010"), Color("f6d58a"), Color("f2b542")],
	&"hanging_on": [Color("2a1630"), Color("e0a6c4"), Color("d6493a")],
	&"let_go": [Color("3c1414"), Color("f6c58a"), Color("e9a93b")],
}

## Emblems for cards without a hand-drawn scene: HudIcon kinds, drawn
## large, with a smaller second icon where the card has two parts.
const EMBLEMS := {
	&"chalk_up": [HudIcon.Kind.GRIP, HudIcon.Kind.REST],
	&"steady_breathing": [HudIcon.Kind.STAMINA, HudIcon.Kind.REST],
	&"hazard_reader": [HudIcon.Kind.WARD, HudIcon.Kind.SCORE],
	&"climbing_rhythm": [HudIcon.Kind.MOMENTUM, HudIcon.Kind.MOVE],
	&"quick_thinking": [HudIcon.Kind.MOMENTUM, HudIcon.Kind.FLAG],
	&"bold_line": [HudIcon.Kind.SCORE, HudIcon.Kind.HAZARD],
	&"second_wind": [HudIcon.Kind.STAMINA, HudIcon.Kind.ARROW_UP],
	&"nerves_of_steel": [HudIcon.Kind.SCORE, HudIcon.Kind.GRIP],
	&"unstoppable_pace": [HudIcon.Kind.MULTIPLIER, HudIcon.Kind.MOMENTUM],
	&"crux_master": [HudIcon.Kind.MULTIPLIER, HudIcon.Kind.DIFFICULT],
	&"sticky_gloves": [HudIcon.Kind.GRIP, HudIcon.Kind.HAZARD],
	&"chalk_bag": [HudIcon.Kind.GRIP, HudIcon.Kind.DIFFICULT],
	&"approach_shoes": [HudIcon.Kind.STAMINA, HudIcon.Kind.MOVE],
	&"precision_crampons": [HudIcon.Kind.SCORE, HudIcon.Kind.DIFFICULT],
	&"guide_rope": [HudIcon.Kind.MOMENTUM, HudIcon.Kind.WARD],
	&"trail_rations": [HudIcon.Kind.STAMINA, HudIcon.Kind.GRIP],
	&"emergency_supplies": [HudIcon.Kind.GRIP, HudIcon.Kind.ARROW_UP],
	&"deep_breath": [HudIcon.Kind.STAMINA, HudIcon.Kind.ARROW_UP],
	&"chalk_pause": [HudIcon.Kind.GRIP, HudIcon.Kind.STAMINA],
	&"dyno": [HudIcon.Kind.MOVE, HudIcon.Kind.SCORE],
	&"read_the_rock": [HudIcon.Kind.WARD, HudIcon.Kind.HAZARD],
	&"all_in": [HudIcon.Kind.MULTIPLIER, HudIcon.Kind.HAZARD],
	&"brace": [HudIcon.Kind.WARD, HudIcon.Kind.STAMINA],
	&"rest_step": [HudIcon.Kind.REST, HudIcon.Kind.STAMINA],
	&"warm_up": [HudIcon.Kind.MOMENTUM, HudIcon.Kind.MULTIPLIER],
	&"big_reach": [HudIcon.Kind.MOVE, HudIcon.Kind.GRIP],
	&"bolt_anchor": [HudIcon.Kind.GRIP, HudIcon.Kind.LOCK],
	&"crimp_focus": [HudIcon.Kind.MULTIPLIER, HudIcon.Kind.DIFFICULT],
	&"mirror_move": [HudIcon.Kind.MOVE, HudIcon.Kind.ARROW_UP],
	&"ice_in_the_veins": [HudIcon.Kind.SCORE, HudIcon.Kind.GRIP],
	&"pitch_by_pitch": [HudIcon.Kind.SCORE, HudIcon.Kind.MOVE],
	&"grit": [HudIcon.Kind.MOMENTUM, HudIcon.Kind.HAZARD],
	&"patient_line": [HudIcon.Kind.SCORE, HudIcon.Kind.FLAG],
	&"climbing_helmet": [HudIcon.Kind.WARD, HudIcon.Kind.HAZARD],
	&"down_mittens": [HudIcon.Kind.GRIP, HudIcon.Kind.WARD],
	&"insulated_boots": [HudIcon.Kind.STAMINA, HudIcon.Kind.WARD],
	&"locking_carabiner": [HudIcon.Kind.LOCK, HudIcon.Kind.MOMENTUM],
	&"dig_deep": [HudIcon.Kind.GRIP, HudIcon.Kind.MOMENTUM],
	&"send_it": [HudIcon.Kind.MULTIPLIER, HudIcon.Kind.MOMENTUM],
	&"warm_hands": [HudIcon.Kind.GRIP, HudIcon.Kind.REST],
	&"pace_yourself": [HudIcon.Kind.STAMINA, HudIcon.Kind.MOVE],
	&"iron_grip": [HudIcon.Kind.GRIP, HudIcon.Kind.MULTIPLIER],
	&"white_knuckles": [HudIcon.Kind.GRIP, HudIcon.Kind.MULTIPLIER],
	&"death_grip": [HudIcon.Kind.GRIP, HudIcon.Kind.SCORE],
	&"shake_out": [HudIcon.Kind.STAMINA, HudIcon.Kind.MOMENTUM],
	&"long_haul": [HudIcon.Kind.STAMINA, HudIcon.Kind.MULTIPLIER],
	&"second_lungs": [HudIcon.Kind.STAMINA, HudIcon.Kind.MOMENTUM],
	&"grind": [HudIcon.Kind.GRIP, HudIcon.Kind.STAMINA],
	&"big_push": [HudIcon.Kind.MULTIPLIER, HudIcon.Kind.STAMINA],
	&"ride_it_out": [HudIcon.Kind.MOMENTUM, HudIcon.Kind.GRIP],
	&"hanging_on": [HudIcon.Kind.MULTIPLIER, HudIcon.Kind.GRIP],
	&"let_go": [HudIcon.Kind.MOMENTUM, HudIcon.Kind.GRIP],
}


## The picture id for [param base] ("map_climb" or "map_rest") in act
## [param act] (0 to 2). Act I keeps [param base] itself; Acts II and III use
## "<base>_act2" / "<base>_act3": a painting saved as
## panels/map_climb_act2 (or map_rest_act3 and so on) drops in, and with
## none a move shows that act's backdrop (screens/act2_backdrop) and a rest
## keeps the plain picture, so the glacier never shows the canyon.
static func act_art(base: StringName, act: int) -> StringName:
	if act <= 0:
		return base
	var id := StringName("%s_act%d" % [base, act + 1])
	return id if image_for(id) != null else base


## Orange's painted picture for [param id], if one is saved (null
## otherwise): assets/ui/cards/<id>, or assets/ui/hazards/<name> for an id
## "hazard_<name>".
static func image_for(id: StringName) -> Texture2D:
	id = ALIASES.get(id, id)
	var s := String(id)
	if s == "":
		return null
	# Map stop, end-of-run and trader pictures: assets/ui/panels/<id>.
	if s.begins_with("map_") or s.begins_with("end_") or s == "trader_stall":
		var panel := ArtSlots.texture("panels", [s])
		# A move in Act II or III with no painting of its own: the act's backdrop.
		if panel == null and s.begins_with("map_climb_act"):
			return ScreenArt.act_backdrop(int(s.trim_prefix("map_climb_act")) - 1)
		return panel
	if s.begins_with("hazard_"):
		var haz := ArtSlots.texture("hazards", [s.trim_prefix("hazard_"), s])
		if haz != null:
			return haz
		# Not a hazard: the card "hazard_reader" starts the same way.
	# "card_<id>" is the lore plan's file name for the same picture.
	return ArtSlots.texture("cards", [s, "card_" + s])


func _init() -> void:
	# Painted art is drawn well under its stored size.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## [param id] if it has a painting, else [param fallback] (the code-drawn
## picture). Panels use this so a missing file never shows a blank.
static func pick(id: StringName, fallback: StringName) -> StringName:
	return id if image_for(id) != null else fallback


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var painted := CardArt.image_for(art_id)
	if painted != null:
		ArtSlots.draw_cover(self, painted, r)
		if glow > 0.0:
			draw_rect(r, Color(1, 1, 1, 0.12 * glow))
		return
	var pal: Array = SCENES.get(art_id, [Color("3a2a20"), Color("e3b27c"), UIStyle.SANDSTONE])
	var deep: Color = pal[0]
	var light: Color = pal[1]
	var accent: Color = pal[2]
	# Sky.
	UIStyle.draw_vgradient(self, r, deep, light.lerp(deep, 0.25))
	# Distant ridges, two layers.
	_ridge(r, 0.62, deep.lerp(light, 0.45), 1.7, 0.0)
	_ridge(r, 0.78, deep.lerp(Color.BLACK, 0.15), 2.3, 1.3)
	var c := r.get_center()
	var s := minf(r.size.x, r.size.y)
	if glow > 0.0:
		draw_circle(c, s * (0.35 + 0.1 * glow), Color(light, 0.25 * glow))
	match art_id:
		&"calculated_risk":
			_calculated_risk(c, s, accent, light)
		&"adrenaline_rush":
			_adrenaline(c, s, accent, light)
		&"last_push":
			_last_push(c, s, accent, light)
		&"dynamic_climber":
			_dynamic(c, s, accent, light)
		&"flow_state":
			_flow(c, s, accent, light)
		&"summiteers_watch":
			_watch(c, s, accent, light)
		&"precision_footwork":
			_footwork(c, s, accent, light)
		&"safer_route":
			_safer(c, s, accent, light)
		&"hazard":
			_hazard(c, s, accent, light)
		&"rest":
			_rest(c, s, accent, light)
		&"start":
			_start(c, s, accent, light)
		_:
			_emblem(c, s, accent, light)
	# Inner vignette.
	draw_rect(r, Color(0, 0, 0, 0.0), false)
	UIStyle.draw_vgradient(self, Rect2(r.position, Vector2(r.size.x, r.size.y * 0.25)), Color(0, 0, 0, 0.25), Color(0, 0, 0, 0))


## Generic emblem: a ringed medallion with the card's main icon and,
## where it has one, a small second icon on a badge.
func _emblem(c: Vector2, s: float, accent: Color, light: Color) -> void:
	var icons: Array = EMBLEMS.get(art_id, [HudIcon.Kind.SCORE])
	var r := s * 0.34
	draw_circle(c + Vector2(0, 3), r + 3, Color(0, 0, 0, 0.35))
	draw_circle(c, r + 2, UIStyle.INK)
	draw_circle(c, r, accent.darkened(0.35))
	draw_arc(c, r - 3, 0, TAU, 40, Color(light, 0.55), 1.5, true)
	HudIcon.paint(self, icons[0], c, r * 1.35, light)
	if icons.size() > 1:
		var b := c + Vector2(r * 0.95, r * 0.6)
		draw_circle(b, r * 0.42 + 2, UIStyle.INK)
		draw_circle(b, r * 0.42, accent)
		HudIcon.paint(self, icons[1], b, r * 0.6, UIStyle.CREAM)


func _ridge(r: Rect2, height: float, col: Color, freq: float, phase: float) -> void:
	var pts := PackedVector2Array()
	pts.append(Vector2(r.position.x, r.end.y))
	var steps := 14
	for i in steps + 1:
		var x := r.position.x + r.size.x * float(i) / steps
		var t := float(i) / steps
		var y := r.position.y + r.size.y * (height - 0.12 * absf(sin(t * PI * freq + phase)) - 0.05 * sin(t * 13.0 + phase))
		pts.append(Vector2(x, y))
	pts.append(r.end)
	draw_colored_polygon(pts, col)


func _calculated_risk(c: Vector2, s: float, accent: Color, light: Color) -> void:
	# A shield deflecting a falling rock, with crack lines.
	var rock := c + Vector2(s * 0.22, -s * 0.28)
	draw_colored_polygon(PackedVector2Array([rock + Vector2(-10, -6), rock + Vector2(2, -12), rock + Vector2(12, -4), rock + Vector2(9, 8), rock + Vector2(-6, 9)]), Color("7a5a44"))
	draw_line(rock + Vector2(-12, 12), rock + Vector2(-20, 20), Color(1, 1, 1, 0.5), 2.0, true)
	draw_line(rock + Vector2(-4, 14), rock + Vector2(-8, 24), Color(1, 1, 1, 0.4), 2.0, true)
	HudIcon.paint(self, HudIcon.Kind.WARD, c + Vector2(-s * 0.06, s * 0.06), s * 0.62, light)
	HudIcon.paint(self, HudIcon.Kind.WARD, c + Vector2(-s * 0.06, s * 0.06), s * 0.46, accent.darkened(0.15))
	draw_arc(c + Vector2(-s * 0.06, s * 0.06), s * 0.36, -PI * 0.45, -PI * 0.05, 12, Color(1, 1, 1, 0.7), 2.5, true)


func _adrenaline(c: Vector2, s: float, accent: Color, light: Color) -> void:
	# A beating heart split by a lightning bolt, with rays.
	for i in 12:
		var a := TAU * float(i) / 12.0
		draw_line(c + Vector2(cos(a), sin(a)) * s * 0.32, c + Vector2(cos(a), sin(a)) * s * 0.46, Color(light, 0.55), 2.0, true)
	var h := s * 0.22
	draw_circle(c + Vector2(-h * 0.5, -h * 0.25), h * 0.62, accent)
	draw_circle(c + Vector2(h * 0.5, -h * 0.25), h * 0.62, accent)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 1.08, -h * 0.05), c + Vector2(h * 1.08, -h * 0.05), c + Vector2(0, h * 1.15)]), accent)
	HudIcon.paint(self, HudIcon.Kind.DIFFICULT, c + Vector2(0, h * 0.1), s * 0.42, Color("ffe9a8"))


func _last_push(c: Vector2, s: float, accent: Color, light: Color) -> void:
	# The summit at dawn: a sunburst behind a peak and an arrow upward.
	var sun := c + Vector2(0, -s * 0.05)
	draw_circle(sun, s * 0.24, Color(light, 0.9))
	for i in 10:
		var a := PI + PI * float(i) / 9.0
		draw_line(sun + Vector2(cos(a), sin(a)) * s * 0.28, sun + Vector2(cos(a), sin(a)) * s * 0.42, Color(light, 0.7), 2.5, true)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.48, s * 0.42), c + Vector2(0, -s * 0.12), c + Vector2(s * 0.48, s * 0.42)]), accent.darkened(0.45))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.12), c + Vector2(-s * 0.1, s * 0.02), c + Vector2(0, -s * 0.02), c + Vector2(s * 0.1, s * 0.03)]), Color(1, 1, 1, 0.75))
	HudIcon.paint(self, HudIcon.Kind.FLAG, c + Vector2(s * 0.04, -s * 0.22), s * 0.22, accent.lightened(0.2))
	UIStyle.draw_text_centered(self, UIStyle.display_font(900), c + Vector2(0, s * 0.27), "x2", int(s * 0.2), Color("fff3cf"), 4)


func _dynamic(c: Vector2, s: float, accent: Color, light: Color) -> void:
	# A dotted leap arc between two holds, the climber mid-air.
	var a := c + Vector2(-s * 0.34, s * 0.22)
	var b := c + Vector2(s * 0.34, -s * 0.22)
	HudIcon.paint(self, HudIcon.Kind.MOVE, a, s * 0.16, light)
	HudIcon.paint(self, HudIcon.Kind.MOVE, b, s * 0.16, light)
	for i in 9:
		var t := float(i) / 8.0
		var p := a.lerp(b, t) + Vector2(0, -sin(t * PI) * s * 0.28)
		draw_circle(p, 1.8 + t * 1.2, Color(light, 0.5 + 0.5 * t))
	var body := c + Vector2(0, -s * 0.22)
	draw_circle(body + Vector2(0, -9), 5, accent.lightened(0.2))
	draw_line(body + Vector2(0, -4), body + Vector2(0, 8), accent.lightened(0.2), 4.0, true)
	draw_line(body, body + Vector2(10, -8), accent.lightened(0.2), 3.0, true)
	draw_line(body, body + Vector2(-9, 4), accent.lightened(0.2), 3.0, true)
	draw_line(body + Vector2(0, 8), body + Vector2(-8, 16), accent.lightened(0.2), 3.0, true)
	draw_line(body + Vector2(0, 8), body + Vector2(7, 14), accent.lightened(0.2), 3.0, true)


func _flow(c: Vector2, s: float, accent: Color, light: Color) -> void:
	# Three flowing waves and three beads: every third success.
	for w in 3:
		var pts := PackedVector2Array()
		for i in 25:
			var t := float(i) / 24.0
			pts.append(c + Vector2((t - 0.5) * s * 0.9, (w - 1) * s * 0.15 + sin(t * TAU * 1.2 + w * 0.8) * s * 0.06))
		draw_polyline(pts, Color(light, 0.45 + 0.2 * w), 3.0, true)
	for i in 3:
		var p := c + Vector2((i - 1) * s * 0.2, s * 0.32)
		draw_circle(p, s * 0.05, accent.lightened(0.35) if i == 2 else Color(light, 0.6))
	UIStyle.draw_text_centered(self, UIStyle.display_font(900), c + Vector2(0, -s * 0.28), "x2", int(s * 0.16), Color("eef0ff"), 3)


func _watch(c: Vector2, s: float, accent: Color, light: Color) -> void:
	# A brass pocket watch.
	var r := s * 0.3
	draw_circle(c + Vector2(0, 3), r + 5, Color(0, 0, 0, 0.35))
	draw_circle(c, r + 5, accent.darkened(0.3))
	draw_circle(c, r + 2, accent.lightened(0.25))
	draw_circle(c, r - 1, Color("f6ead2"))
	draw_circle(c + Vector2(0, -r - 8), 5, accent.lightened(0.1))
	for i in 12:
		var a := TAU * float(i) / 12.0
		draw_line(c + Vector2(cos(a), sin(a)) * (r - 7), c + Vector2(cos(a), sin(a)) * (r - 3), UIStyle.INK, 2.0 if i % 3 == 0 else 1.0, true)
	draw_line(c, c + Vector2(0, -r * 0.65), UIStyle.INK, 2.5, true)
	draw_line(c, c + Vector2(r * 0.45, r * 0.2), UIStyle.BURNT_DEEP, 2.0, true)
	draw_circle(c, 2.5, UIStyle.INK)


func _footwork(c: Vector2, s: float, accent: Color, light: Color) -> void:
	# A boot placed precisely on a small hold, with a sparkle.
	var hold := c + Vector2(0, s * 0.2)
	draw_colored_polygon(PackedVector2Array([hold + Vector2(-s * 0.2, 0), hold + Vector2(s * 0.18, -4), hold + Vector2(s * 0.22, 6), hold + Vector2(-s * 0.18, 8)]), Color("8a6a50"))
	var boot := c + Vector2(-s * 0.02, -s * 0.02)
	draw_colored_polygon(PackedVector2Array([boot + Vector2(-s * 0.08, -s * 0.28), boot + Vector2(s * 0.06, -s * 0.28), boot + Vector2(s * 0.06, -s * 0.05), boot + Vector2(s * 0.24, s * 0.04), boot + Vector2(s * 0.24, s * 0.18), boot + Vector2(-s * 0.1, s * 0.18)]), accent.darkened(0.35))
	draw_line(boot + Vector2(-s * 0.1, s * 0.15), boot + Vector2(s * 0.24, s * 0.15), UIStyle.INK, 3.0, true)
	var star := c + Vector2(s * 0.28, -s * 0.24)
	for i in 4:
		var a := PI * 0.5 * i
		draw_line(star, star + Vector2(cos(a), sin(a)) * s * 0.11, Color("fffbe0"), 2.5, true)
	draw_circle(star, 3.5, Color("fffbe0"))


func _safer(c: Vector2, s: float, accent: Color, light: Color) -> void:
	# A dotted path winding around a boulder.
	var boulder := c + Vector2(s * 0.08, -s * 0.02)
	draw_colored_polygon(PackedVector2Array([boulder + Vector2(-14, 10), boulder + Vector2(-10, -8), boulder + Vector2(4, -14), boulder + Vector2(15, -2), boulder + Vector2(12, 12)]), Color("6b5a48"))
	var pts := PackedVector2Array()
	for i in 20:
		var t := float(i) / 19.0
		pts.append(c + Vector2(-s * 0.3 + sin(t * PI) * -s * 0.05 - (1.0 - t) * s * 0.05, s * 0.4 - t * s * 0.8) + Vector2(sin(t * PI) * -s * 0.1, 0))
	for i in range(0, pts.size(), 2):
		draw_circle(pts[i], 2.5, Color(light, 0.95))
	HudIcon.paint(self, HudIcon.Kind.FLAG, c + Vector2(-s * 0.3, -s * 0.36), s * 0.18, accent.lightened(0.3))


func _hazard(c: Vector2, s: float, accent: Color, light: Color) -> void:
	# Rocks breaking off a ledge and tumbling, with a warning sign.
	var ledge := c + Vector2(-size.x * 0.2, -s * 0.05)
	draw_colored_polygon(PackedVector2Array([ledge + Vector2(-80, -6), ledge + Vector2(30, -10), ledge + Vector2(38, 4), ledge + Vector2(-80, 12)]), Color("5a4032"))
	var rocks := [[Vector2(48, 6), 9.0], [Vector2(66, 26), 7.0], [Vector2(58, 44), 5.0], [Vector2(80, 50), 4.0]]
	for rk in rocks:
		var p: Vector2 = ledge + rk[0]
		var r: float = rk[1]
		draw_colored_polygon(PackedVector2Array([p + Vector2(-r, -r * 0.4), p + Vector2(-r * 0.2, -r), p + Vector2(r, -r * 0.3), p + Vector2(r * 0.7, r * 0.8), p + Vector2(-r * 0.6, r * 0.7)]), Color("8a6a52"))
		draw_line(p + Vector2(-r * 0.6, -r * 1.6), p + Vector2(-r * 0.9, -r * 2.6), Color(1, 1, 1, 0.35), 1.5, true)
	HudIcon.paint(self, HudIcon.Kind.HAZARD, c + Vector2(size.x * 0.28, -s * 0.05), s * 0.5, accent.lightened(0.2))


func _rest(c: Vector2, s: float, accent: Color, light: Color) -> void:
	# A tent on a ledge under the stars.
	for i in 9:
		var p := Vector2(fmod(i * 53.0, size.x), fmod(i * 29.0, size.y * 0.45) + 4)
		draw_circle(p, 1.2, Color(1, 1, 1, 0.7))
	HudIcon.paint(self, HudIcon.Kind.REST, c + Vector2(0, s * 0.08), s * 0.62, light)
	draw_circle(c + Vector2(s * 0.34, s * 0.22), 4, Color(accent, 0.6))


func _start(c: Vector2, s: float, accent: Color, light: Color) -> void:
	# The route ahead: a dotted line from the foot of the cliff to the top.
	var pts := [Vector2(-0.42, 0.42), Vector2(-0.2, 0.2), Vector2(-0.05, 0.25), Vector2(0.12, 0.0), Vector2(0.3, -0.1), Vector2(0.38, -0.32)]
	for i in pts.size() - 1:
		var a: Vector2 = c + pts[i] * Vector2(size.x, size.y)
		var b: Vector2 = c + pts[i + 1] * Vector2(size.x, size.y)
		for k in 4:
			draw_circle(a.lerp(b, k / 4.0), 2.0, Color(light, 0.9))
	HudIcon.paint(self, HudIcon.Kind.FLAG, c + Vector2(0.4, -0.42) * Vector2(size.x, size.y), s * 0.28, accent.lightened(0.2))
