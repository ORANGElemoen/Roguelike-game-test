class_name PitchCardView
extends Control
## One card in the v0.3 hand, reward pick or deck list: cost gem, name,
## picture, kind and build ribbon, rules text and key. Painted art comes
## from assets/ui/cards: a card's own painting (cards/<id>) wins, else ART
## names the painting it uses. Every v0.3 card shows a different picture.
## Gear art: gear/<id>, else GEAR_ART names a card painting of that object.

signal pressed(view: PitchCardView)
signal hover_changed(view: PitchCardView, on: bool)

const SIZE := Vector2(164, 232)

## Paintings the v0.3 cards use where they have none under their own id
## (card id → art). Picked to show the card's move; no two cards share one.
const ART := {
	&"reach": &"big_reach", &"pull_up": &"climbing_rhythm", &"chalk_up": &"chalk_up", &"dyno": &"dyno",
	&"smear": &"precision_footwork", &"heel_hook": &"mirror_move", &"lunge": &"bold_line", &"shake_out": &"chalk_pause",
	&"read_the_route": &"read_the_rock", &"rest_step": &"rest_step", &"clip_in": &"locking_carabiner", &"body_weight": &"grit",
	&"mantle": &"brace", &"lock_off": &"calculated_risk", &"belay": &"guide_rope", &"iron_will": &"hazard_reader",
	&"quick_feet": &"precision_crampons", &"flash": &"dynamic_climber", &"find_the_rhythm": &"quick_thinking", &"in_the_zone": &"crux_master",
	&"send_it": &"send_it", &"second_wind": &"second_wind", &"flow_state": &"flow_state", &"warm_up": &"warm_up",
	&"steady": &"steady_breathing", &"grind": &"unstoppable_pace", &"big_wall": &"pitch_by_pitch", &"train": &"pace_yourself",
	&"haul_bag": &"trail_rations", &"run_it_out": &"adrenaline_rush", &"let_go": &"all_in", &"hang_tough": &"ice_in_the_veins",
	&"commit": &"last_push", &"nerve": &"nerves_of_steel", &"fingertip_dance": &"sticky_gloves",
}

## Gear with no gear/<id> painting that shows the object in a card painting.
## Sticky Rubber, Belay Plate, Headlamp and Crimp Tape borrow v0.2 card
## paintings of the same kit until they have their own (playtest, 26 Dec 2026).
## Ice Axe, Prusik Knot, Tally Stick, Summit Flag and Nana June's Rope have
## gear/<id> stand-ins painted in the cloud (blender_source/props); Forge
## paintings should replace them.
const GEAR_ART := {&"chalk_bag": &"chalk_bag", &"summiteers_watch": &"summiteers_watch", &"jug_gloves": &"sticky_gloves",
	&"sticky_rubber": &"approach_shoes", &"belay_plate": &"bolt_anchor", &"headlamp": &"climbing_helmet", &"crimp_tape": &"crimp_focus"}

const BUILD_COLOURS := {&"grip": Color("e0803a"), &"hum": Color("f2b542"), &"haul": Color("58ade0"), &"edge": Color("e85d43"), &"any": Color("9acb6c"), &"start": Color("cbb99b"), &"status": Color("6a5a64")}

var card: PitchCard
var key_text: String = ""
var playable: bool = true
var reason: String = ""
var selected: bool = false
var hovered: bool = false
## Metres this card would climb now (moves), shown on the card; < 0 = none.
var live_metres: float = -1.0
## Place of this card in the route hint's line (1, 2, 3 ...); 0 = not in it.
var hint_step: int = 0
## The highest grade this card has been to the summit at (chalk mark on the
## art's corner; -1 = none). with_chalk() looks it up in the profile.
var chalk_grade: int = -1
var home: Vector2 = Vector2.ZERO
var lift: float = 0.0:
	set(v):
		lift = v
		position = home + Vector2(0, -26.0 * lift)
		queue_redraw()
var _tex: Texture2D
var _lift_tween: Tween


## Looks up this card's chalk mark in the current profile (rewards, Prue and
## the deck view show it, like v0.2's cards).
func with_chalk() -> PitchCardView:
	if card != null and card.kind != PitchCard.Kind.STATUS:
		chalk_grade = PlayerProfile.current().pitch_card_grade(card.id)
	return self


static func art_for(id: StringName) -> Texture2D:
	var own := CardArt.image_for(id)
	if own != null:
		return own
	return CardArt.image_for(ART.get(id, id))


## A gear item's picture (gear/<id>, else its GEAR_ART card painting), or null.
static func gear_art(id: StringName) -> Texture2D:
	var own := ArtSlots.texture("gear", [String(id)])
	if own != null:
		return own
	return CardArt.image_for(GEAR_ART[id]) if GEAR_ART.has(id) else null


## Draws [param tex] to fill [param rect] with rounded corners, scaled down to
## cover it and centred, so the whole painting shows and only the overflow on
## one side is trimmed (paintings are stored far larger than they're drawn).
static func draw_cover(ci: CanvasItem, tex: Texture2D, rect: Rect2, radius: float, modulate: Color = Color.WHITE) -> void:
	var ts := tex.get_size()
	if ts.x <= 0.0 or ts.y <= 0.0 or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var span := ts * maxf(rect.size.x / ts.x, rect.size.y / ts.y)
	var off := (span - rect.size) * 0.5
	var pts := UIStyle.rounded_rect_points(rect, radius)
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append((p - rect.position + off) / span)
	ci.draw_colored_polygon(pts, modulate, uvs, tex)


func setup(c: PitchCard, key: String = "") -> PitchCardView:
	card = c
	key_text = key
	custom_minimum_size = SIZE
	size = SIZE
	_tex = art_for(c.id)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not mouse_entered.is_connected(_on_hover):
		mouse_entered.connect(_on_hover.bind(true))
		mouse_exited.connect(_on_hover.bind(false))
	tooltip_text = ""
	queue_redraw()
	return self


func _on_hover(on: bool) -> void:
	hovered = on
	if on:
		PitchAudio.sfx("card_hover", randf_range(0.95, 1.05), -8.0, 0.04)
	set_lift(1.0 if on or selected else 0.0)
	hover_changed.emit(self, on)
	queue_redraw()


func set_lift(t: float) -> void:
	if not is_inside_tree():
		lift = t
		return
	if _lift_tween and _lift_tween.is_valid():
		_lift_tween.kill()
	_lift_tween = create_tween()
	_lift_tween.tween_property(self, "lift", t, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	z_index = 20 if t > 0.0 else 0


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit(self)
		accept_event()


func accent() -> Color:
	return BUILD_COLOURS.get(card.build, UIStyle.SANDSTONE)


func _draw() -> void:
	if card == null:
		return
	var r := Rect2(Vector2.ZERO, size)
	var acc := accent()
	draw_style_box(UIStyle.box(Color(0, 0, 0, 0), 12, Color.TRANSPARENT, 0, int(6 + lift * 10)), r.grow(-2))
	if selected:
		draw_style_box(UIStyle.box(Color(0, 0, 0, 0), 14, UIStyle.GOLD, 4), r.grow(5))
	elif hint_step > 0:
		draw_style_box(UIStyle.box(Color(0, 0, 0, 0), 14, UIStyle.GOOD, 3), r.grow(5))
	elif hovered and playable:
		draw_style_box(UIStyle.box(Color(0, 0, 0, 0), 13, Color(UIStyle.CREAM, 0.6), 2), r.grow(4))
	draw_style_box(UIStyle.box(UIStyle.EARTH_DEEP, 11), r)
	draw_style_box(UIStyle.box(acc.darkened(0.25), 9), r.grow(-3))
	UIStyle.draw_parchment(self, r.grow(-6), 7)
	# Picture.
	var art_r := Rect2(12, 40, size.x - 24, 84)
	draw_style_box(UIStyle.box(UIStyle.EARTH_DEEP, 4), art_r.grow(3))
	if _tex != null:
		PitchCardView.draw_cover(self, _tex, art_r, 3.0)
	else:
		UIStyle.draw_vgradient(self, art_r, acc.lightened(0.2), acc.darkened(0.5))
		var icon := HudIcon.Kind.MOVE
		if card.kind == PitchCard.Kind.SKILL:
			icon = HudIcon.Kind.WARD if card.fx.has("brace") else HudIcon.Kind.STAMINA
		elif card.kind == PitchCard.Kind.POWER:
			icon = HudIcon.Kind.MULTIPLIER
		HudIcon.paint(self, icon, art_r.get_center(), 46, UIStyle.CREAM)
	if chalk_grade >= 0:
		CardView.draw_chalk_mark(self, Rect2(art_r.position + Vector2(4, 4), Vector2(34, 18)), chalk_grade)
	# Ribbon: kind · hold · build.
	var bits: PackedStringArray = [card.kind_name().to_upper()]
	if card.tag_name() != "":
		bits.append(card.tag_name().to_upper())
	if card.build_name() != "":
		bits.append(card.build_name().to_upper())
	var rib := Rect2(8, art_r.end.y - 8, size.x - 16, 20)
	UIStyle.draw_ribbon(self, rib, acc.darkened(0.35), 6.0)
	UIStyle.draw_text_centered(self, UIStyle.body_heavy(), rib.get_center() + Vector2(0, 1), " · ".join(bits), 10, UIStyle.CREAM)
	# Title.
	# Title: in the space right of the cost gem, shrunk until it fits.
	var title := card.display_title()
	var tfont := UIStyle.display_font(800)
	var left := 40.0 if card.kind != PitchCard.Kind.STATUS else 10.0
	var room := size.x - left - 10.0
	var ts := 19
	while ts > 11 and tfont.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x > room:
		ts -= 1
	UIStyle.draw_text_centered(self, tfont, Vector2(left + room * 0.5, 24), title, ts, UIStyle.INK)
	# Cost gem.
	if card.kind != PitchCard.Kind.STATUS:
		var gc := Vector2(22, 22)
		UIStyle.draw_gem(self, gc, 15, UIStyle.STAMINA, UIStyle.STAMINA_DEEP)
		UIStyle.draw_text_centered(self, UIStyle.display_font(900), gc + Vector2(0, -1), str(card.cost), 17, UIStyle.CREAM, 4)
	# Rules text.
	var text := card.text()
	var font := UIStyle.body_bold()
	var fs := 14 if text.length() < 46 else 12
	draw_multiline_string(font, Vector2(14, art_r.end.y + 32), text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 28, fs, 4, UIStyle.INK)
	# Live metres for moves (what it climbs right now).
	if live_metres >= 0.0 and card.kind == PitchCard.Kind.MOVE:
		var chip := Rect2(size.x * 0.5 - 42, size.y - 36, 84, 22)
		draw_style_box(UIStyle.box(UIStyle.INK, 8), chip)
		UIStyle.draw_text_centered(self, UIStyle.display_font(800), chip.get_center() + Vector2(0, -1), "+%s m" % PitchFormat.metres(live_metres), 14, UIStyle.GOLD)
	if key_text != "":
		var kw := UIStyle.keycap_width(key_text)
		UIStyle.draw_keycap(self, Rect2(Vector2(size.x - kw - 10, size.y - 32), Vector2(kw, 22)), key_text)
	if not playable:
		draw_style_box(UIStyle.box(Color(0.08, 0.06, 0.05, 0.42), 9), r.grow(-3))
	if hint_step > 0:
		# The route hint's order: a green numbered badge on the top edge.
		var bc := Vector2(size.x - 18, -4)
		draw_circle(bc, 15, UIStyle.EARTH_DEEP)
		draw_circle(bc, 13, UIStyle.GOOD)
		UIStyle.draw_text_centered(self, UIStyle.display_font(900), bc + Vector2(0, -1), str(hint_step), 17, UIStyle.INK)
