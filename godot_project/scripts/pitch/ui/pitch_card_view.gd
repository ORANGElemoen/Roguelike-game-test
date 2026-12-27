class_name PitchCardView
extends Control
## One card in the v0.3 hand, reward pick or deck list: cost gem, name,
## picture, kind and build ribbon, rules text and key. Painted art comes
## from assets/ui/cards: a card's own painting (cards/<id>) wins, else ART
## names the painting it uses. Every v0.3 card shows a different picture.
## Gear art: gear/<id>, else GEAR_ART names a card painting of that object.

signal pressed(view: PitchCardView)
signal hover_changed(view: PitchCardView, on: bool)
## Drag to play (hand cards with [member draggable]): picked up past a few
## pixels, moved, and let go at a point on screen (global).
signal drag_started(view: PitchCardView)
signal drag_moved(view: PitchCardView, at: Vector2)
signal drag_released(view: PitchCardView, at: Vector2)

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
	# Batch 2 (step 20): unused v0.2 paintings as stand-ins until Forge is back.
	&"plant_your_feet": &"insulated_boots", &"tick_marks": &"emergency_supplies", &"crescendo": &"deep_breath",
	&"fixed_line": &"patient_line", &"dig_deep": &"dig_deep",
}

## Gear with no gear/<id> painting that shows the object in a card painting.
## Sticky Rubber, Belay Plate, Headlamp and Crimp Tape borrow v0.2 card
## paintings of the same kit until they have their own (playtest, 26 Dec 2026).
## Ice Axe, Prusik Knot, Tally Stick, Summit Flag and Nana June's Rope have
## gear/<id> stand-ins painted in the cloud (blender_source/props); Forge
## paintings should replace them.
const GEAR_ART := {&"chalk_bag": &"chalk_bag", &"summiteers_watch": &"summiteers_watch", &"jug_gloves": &"sticky_gloves",
	&"sticky_rubber": &"approach_shoes", &"belay_plate": &"bolt_anchor", &"headlamp": &"climbing_helmet", &"crimp_tape": &"crimp_focus",
	&"camp_stove": &"warm_hands", &"torn_mitts": &"down_mittens"}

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
		_place()
		queue_redraw()
## Sideways push while a neighbour is hovered (the hand opens around it).
var nudge: float = 0.0:
	set(v):
		nudge = v
		_place()
## How much a hovered card grows (hand cards: 0.1 = 10 % bigger), from
## [member base_scale] (the deck view draws its cards small).
var zoom: float = 0.0
var base_scale: float = 1.0
## Right-click opens the card inspector.
var inspectable: bool = true
## Shows what the upgrade changed: those numbers in the upgrade colour, and
## a ring round the cost if that changed (the deck's View upgrades).
var show_changes: bool = false
## In the hand: the fan's tilt for this card (radians), a slow idle sway, a
## lean toward the pointer, drag to play and a glow when it can be played.
var in_hand: bool = false:
	set(v):
		in_hand = v
		set_process(v)
var fan_angle: float = 0.0
var draggable: bool = false
## Out of the hand's hold: flying to the wall or swept to the discard, so
## home, lift and nudge no longer place it.
var loose: bool = false
var dragging: bool = false
## Breathing blue edge: this card can be played now.
var glow_playable: bool = false
## Clicked while another card is still being counted: it plays next. The
## number is its place in the line (0 = not waiting).
var queued: int = 0:
	set(v):
		if v == queued:
			return
		queued = v
		queue_redraw()
## How far the card still has to slide to its home (dealt in, or closing a
## gap), and how big it is on the way. Kept apart from home, lift and nudge
## so a card can be hovered or picked while it's still sliding.
var slide: Vector2 = Vector2.ZERO:
	set(v):
		slide = v
		_place()
var deal: float = 1.0:
	set(v):
		deal = v
		_place()
var _tex: Texture2D
var _lift_tween: Tween
var _nudge_tween: Tween
var _slide_tween: Tween
var _phase: float = randf() * TAU
var _t: float = 0.0
var _press_at: Vector2 = Vector2.ZERO
var _press_on: bool = false
var _grab: Vector2 = Vector2.ZERO
## 1 → 0 after a refused play: the cost gem flashes red and the card shakes.
var _deny: float = 0.0:
	set(v):
		_deny = v
		queue_redraw()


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


func _init() -> void:
	set_process(false)


func _place() -> void:
	if dragging or loose:
		return
	position = home + slide + Vector2(nudge, -26.0 * lift)
	if zoom > 0.0 or deal != 1.0:
		scale = Vector2.ONE * base_scale * (1.0 + zoom * lift) * deal


## Slides from [param from] (in the hand's space) to [member home].
func slide_from(from: Vector2, delay: float, time: float) -> void:
	if _slide_tween and _slide_tween.is_valid():
		_slide_tween.kill()
	slide = from - home
	if not is_inside_tree():
		slide = Vector2.ZERO
		return
	_slide_tween = create_tween()
	if delay > 0.0:
		_slide_tween.tween_interval(delay)
	_slide_tween.tween_property(self, "slide", Vector2.ZERO, time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Pushes the card sideways (the hand opening round a hovered neighbour).
func set_nudge(x: float) -> void:
	if not is_inside_tree():
		nudge = x
		return
	if _nudge_tween and _nudge_tween.is_valid():
		_nudge_tween.kill()
	_nudge_tween = create_tween()
	_nudge_tween.tween_property(self, "nudge", x, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## A refused play: the card shakes its head and its cost gem flashes.
func deny() -> void:
	_deny = 1.0
	if not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_property(self, "_deny", 0.0, 0.5)
	if in_hand:
		return  # _process adds the shake to the hand's own tilt
	var base := rotation
	var sh := create_tween()
	for k in 4:
		sh.tween_property(self, "rotation", base + deg_to_rad(5.0 if k % 2 == 0 else -5.0) * (1.0 - k * 0.2), 0.04)
	sh.tween_property(self, "rotation", base, 0.05)


func _process(delta: float) -> void:
	if not in_hand or dragging:
		return
	_t += delta
	# The fan's tilt, eased out while lifted, plus a slow sway and, when
	# hovered, a lean toward the pointer.
	var target := fan_angle * (1.0 - lift) + deg_to_rad(0.8) * sin(_t * 1.4 + _phase) * (1.0 - lift)
	if hovered:
		var lx := clampf((get_local_mouse_position().x - size.x * 0.5) / (size.x * 0.5), -1.0, 1.0)
		target += deg_to_rad(3.0) * lx
	rotation = lerpf(rotation, target, clampf(delta * 12.0, 0.0, 1.0)) + deg_to_rad(7.0) * sin(_deny * 38.0) * _deny * _deny
	if hovered or glow_playable:
		queue_redraw()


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
	if dragging or loose:
		return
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
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and inspectable and card != null:
		# Right-click reads the card in full.
		CardInspector.open(card, live_metres)
		accept_event()
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if not draggable:
			if e.pressed:
				pressed.emit(self)
				accept_event()
			return
		# Draggable: a click plays on release; moving past a few pixels
		# first picks the card up instead.
		if e.pressed:
			_press_on = true
			_press_at = e.global_position
			_grab = e.global_position - global_position
		else:
			if dragging:
				dragging = false
				drag_released.emit(self, e.global_position)
			elif _press_on:
				pressed.emit(self)
			_press_on = false
		accept_event()
	elif e is InputEventMouseMotion and _press_on:
		var at: Vector2 = e.global_position
		if not dragging and at.distance_to(_press_at) > 8.0:
			dragging = true
			drag_started.emit(self)
		if dragging:
			drag_moved.emit(self, at)
		accept_event()


## Lets go of a card being dragged without playing it (the turn ended).
func drop() -> void:
	dragging = false
	_press_on = false


## Where the card was grabbed, from its top left (for following the pointer).
func grab_offset() -> Vector2:
	return _grab


func accent() -> Color:
	return BUILD_COLOURS.get(card.build, UIStyle.SANDSTONE)


func _draw() -> void:
	if card == null:
		return
	var r := Rect2(Vector2.ZERO, size)
	var acc := accent()
	if in_hand and not dragging:
		# A slow bob, drawn (not moved), so the card's place stays its home.
		draw_set_transform(Vector2(0, 2.0 * sin(_t * 1.1 + _phase) * (1.0 - lift)))
	if glow_playable and playable and not selected and queued == 0 and hint_step == 0:
		var g := 0.5 + 0.5 * sin(_t * 2.6 + _phase)
		draw_style_box(UIStyle.box(Color(0, 0, 0, 0), 15, Color(UIStyle.STAMINA, 0.25 + 0.25 * g + 0.3 * lift), 3), r.grow(4 + 2 * g))
	draw_style_box(UIStyle.box(Color(0, 0, 0, 0), 12, Color.TRANSPARENT, 0, int(6 + lift * 10)), r.grow(-2))
	if selected or queued > 0:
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
	UIStyle.draw_text_centered(self, tfont, Vector2(left + room * 0.5, 24), title, ts, UIStyle.UPGRADE_INK if card.upgraded else UIStyle.INK)
	# Cost gem.
	if card.kind != PitchCard.Kind.STATUS:
		var gc := Vector2(22, 22)
		UIStyle.draw_gem(self, gc, 15 + 3.0 * _deny, UIStyle.STAMINA.lerp(UIStyle.BAD, _deny), UIStyle.STAMINA_DEEP.lerp(UIStyle.GRIP_DEEP, _deny))
		UIStyle.draw_text_centered(self, UIStyle.display_font(900), gc + Vector2(0, -1), str(card.cost), 17, UIStyle.CREAM, 4)
		if show_changes and card.upgraded and card.cost != card.base().cost:
			draw_arc(gc, 20, 0, TAU, 32, UIStyle.GOLD, 3.0, true)
	# Rules text.
	var text := card.text()
	var font := UIStyle.body_bold()
	var fs := 14 if text.length() < 46 else 12
	if show_changes and card.upgraded:
		_draw_changed_text(font, art_r.end.y + 32, fs)
	else:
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
	elif (hovered or dragging) and in_hand:
		# Foil-like light that follows the pointer across the card.
		var t := clampf(get_local_mouse_position().x / size.x, 0.0, 1.0)
		UIFeel.draw_shine(self, UIStyle.rounded_rect_points(r.grow(-3), 9.0), 0.15 + 0.7 * t, 0.12)
	if queued > 0:
		# Waiting its turn: "NEXT" on a gold tab on the top edge.
		var tab := Rect2(size.x * 0.5 - 30, -14, 60, 20)
		draw_style_box(UIStyle.box(UIStyle.GOLD, 6, UIStyle.EARTH_DEEP, 2), tab)
		UIStyle.draw_text_centered(self, UIStyle.body_heavy(), tab.get_center(), "NEXT" if queued == 1 else "THEN", 12, UIStyle.INK)
	elif hint_step > 0:
		# The route hint's order: a green numbered badge on the top edge.
		var bc := Vector2(size.x - 18, -4)
		draw_circle(bc, 15, UIStyle.EARTH_DEEP)
		draw_circle(bc, 13, UIStyle.GOOD)
		UIStyle.draw_text_centered(self, UIStyle.display_font(900), bc + Vector2(0, -1), str(hint_step), 17, UIStyle.INK)


## The rules text word by word, what the upgrade changed on a pale blue
## plate in the upgrade colour.
func _draw_changed_text(font: Font, y: float, fs: int) -> void:
	var room := size.x - 28.0
	var space := font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var lines: Array = [[]]
	var x := 0.0
	for w in card.text_words():
		var ww := font.get_string_size(w[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if x > 0.0 and x + ww > room + 5.0:
			lines.append([])
			x = 0.0
		lines[-1].append([w[0], w[1], ww])
		x += ww + space
	for line in lines:
		var total := -space
		for w in line:
			total += float(w[2]) + space
		var at := 14.0 + (room - total) * 0.5
		for w in line:
			if w[1]:
				draw_style_box(UIStyle.box(Color(UIStyle.UPGRADE_LIGHT, 0.45), 4), Rect2(at - 2.0, y - fs + 1.0, float(w[2]) + 4.0, fs + 4.0))
			draw_string(font, Vector2(at, y), w[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIStyle.UPGRADE_INK if w[1] else UIStyle.INK)
			at += float(w[2]) + space
		y += font.get_height(fs)
