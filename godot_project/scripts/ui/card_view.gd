class_name CardView
extends Control
## One illustrated card: frame, cost gem, name, art, type line, effect text,
## keyboard shortcut and its play state.
##
## Hovering the card (after a moment) or moving onto it with the keyboard or
## a controller shows a tooltip explaining its keywords (CardTips).
##
## States: hover (lifts and grows), selected (pulsing highlight), not
## playable (dimmed, with the reason on a ribbon), used, and a flash when the
## card triggers. The parent places the card by setting [member home]; the
## card offsets itself from there when it lifts.

signal hover_changed(view: CardView, hovered: bool)
signal pressed(view: CardView)
## Drag and drop in the passive row: move card [param from] to [param to].
signal reorder_requested(from: int, to: int)

enum Layout {
	COMPACT,  ## passive row
	FULL,     ## decision window hand
}

const FULL_SIZE := Vector2(172, 248)
const COMPACT_SIZE := Vector2(124, 168)

var card: CardDefinition
var layout: Layout = Layout.FULL
var key_text: String = ""
## Position in the build (passive row) or in the hand.
var index: int = 0
var home: Vector2 = Vector2.ZERO:
	set(value):
		home = value
		_apply_lift()
var playable: bool = true
var reason: String = ""
var used: bool = false
var selected: bool = false:
	set(value):
		selected = value
		_set_lift_target()
		_update_tips()
		if not playable:
			_apply_dim()
		queue_redraw()
## Kits and ladders (Stage 8): the highest grade a summit was reached at
## with this card in the deck, shown as a small chalk mark on the art's
## top-left corner (-1 = none, no mark). Set show_chalk before setup() to
## have the card look it up in the profile (PlayerProfile.card_grade); the
## deck editor, rewards and the trader do.
var show_chalk: bool = false
var chalk_grade: int = -1:
	set(value):
		chalk_grade = value
		if _mark != null:
			_mark.visible = chalk_grade >= 0
			_mark.queue_redraw()
## Keyword tooltip on hover and focus (off for drag ghosts).
var tips_enabled: bool = true
var reorder_enabled: bool = false
## How far the card rises when hovered or selected (px).
var lift_height: float = 26.0
var hover_scale: float = 0.08

var lift: float = 0.0:
	set(value):
		lift = value
		_apply_lift()
var flash_amount: float = 0.0:
	set(value):
		flash_amount = value
		if _art:
			_art.glow = value
		queue_redraw()

var _hovered: bool = false
var _art: CardArt
var _title: String = ""
var _title_size: int = 12
var _title_rect: Rect2
var _reason_bg: Control
var _mark: Control
var _desc: Label
var _type: Label
var _reason: Label
var _lift_tween: Tween
var _time: float = 0.0


func setup(p_card: CardDefinition, p_layout: Layout, p_index: int, p_key: String = "") -> void:
	card = p_card
	layout = p_layout
	index = p_index
	key_text = p_key
	custom_minimum_size = FULL_SIZE if layout == Layout.FULL else COMPACT_SIZE
	size = custom_minimum_size
	pivot_offset = Vector2(size.x * 0.5, size.y)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_build()
	if show_chalk:
		chalk_grade = profile_grade(card)
	else:
		chalk_grade = chalk_grade


## The chalk mark's grade for [param c] in the current profile (-1 = none).
static func profile_grade(c: CardDefinition) -> int:
	if c == null:
		return -1
	return PlayerProfile.current().card_grade(c.id)


func set_state(p_playable: bool, p_reason: String, p_used: bool = false) -> void:
	playable = p_playable
	reason = p_reason
	used = p_used
	_reason.text = (("DROPPED FOR STAMINA" if reason.begins_with("Dropped") else "USED THIS SECTION") if used else reason)
	# One line on the slim tag: shrink a long reason before it would be cut.
	var base := 11 if layout == Layout.FULL else 9
	var fs := base
	while fs > 7 and UIStyle.body_heavy().get_string_size(_reason.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > _reason.size.x:
		fs -= 1
	_reason.add_theme_font_size_override("font_size", fs)
	_reason.visible = not playable
	_reason_bg.visible = not playable
	_apply_dim()
	queue_redraw()


## Unplayable cards are dimmed, less so while selected so the keyboard or
## controller focus stays easy to see.
func _apply_dim() -> void:
	if playable:
		modulate = Color(1, 1, 1)
	elif selected:
		modulate = Color(0.88, 0.84, 0.8)
	else:
		modulate = Color(0.66, 0.65, 0.64)


func is_hovered() -> bool:
	return _hovered


## Pretend the mouse is over the card (preview captures, keyboard focus).
func force_hover(on: bool) -> void:
	_on_hover(on)


func flash() -> void:
	var t := create_tween()
	flash_amount = 0.35 if GameSettings.reduce_flashes else 1.0
	t.tween_property(self, "flash_amount", 0.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var p := create_tween()
	p.tween_property(self, "lift", 0.3, 0.08)
	p.tween_property(self, "lift", 1.0 if (selected or _hovered) else 0.0, 0.3).set_trans(Tween.TRANS_BACK)


## A flash and a quick hop (Stage 6: a passive card nudging the score).
## Short (about 0.3 s), so a chain of cards reads left to right.
func bump() -> void:
	var t := create_tween()
	flash_amount = 0.35 if GameSettings.reduce_flashes else 1.0
	t.tween_property(self, "flash_amount", 0.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var p := create_tween()
	p.tween_property(self, "lift", 0.75, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	p.tween_property(self, "lift", 1.0 if (selected or _hovered) else 0.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func accent() -> Color:
	return UIStyle.card_accent(card.family_id()) if card else UIStyle.SANDSTONE


# ---- Build ------------------------------------------------------------------

func _build() -> void:
	for child in get_children():
		child.queue_free()
	var full := layout == Layout.FULL
	var w := size.x
	_art = CardArt.new()
	_art.art_id = card.family_id()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.position = Vector2(12, 40) if full else Vector2(9, 30)
	_art.size = Vector2(w - 24, 88) if full else Vector2(w - 18, 62)
	_art.clip_contents = true
	add_child(_art)

	# Name: one line, shrunk to fit the banner.
	var name_w := (w - 50) if full else (w - 16)
	var name_size := 14 if full else 11
	var title := card.display_name.to_upper()
	while name_size > 8 and UIStyle.display_font(800).get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x > name_w:
		name_size -= 1
	_title = title
	_title_size = name_size
	_title_rect = Rect2(Vector2(40, 9), Vector2(name_w, 26)) if full else Rect2(Vector2(8, 6), Vector2(name_w, 20))

	# Kind ribbon: one line, shrunk to fit so a long kind ("EQUIPMENT · HANDS")
	# can't stretch the label and push the ribbon off the card's right edge.
	var type_text := _type_text()
	var type_w := (w - 52) if full else (w - 28)
	var type_size := 10 if full else 9
	while type_size > 7 and UIStyle.body_heavy().get_string_size(type_text, HORIZONTAL_ALIGNMENT_LEFT, -1, type_size).x > type_w:
		type_size -= 1
	_type = UIStyle.label(self, type_text, type_size, UIStyle.CREAM, UIStyle.body_heavy())
	_type.clip_text = true
	_type.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_type.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_type.position = Vector2(26, 121) if full else Vector2(14, 85)
	_type.size = Vector2(w - 52, 18) if full else Vector2(w - 28, 14)

	# Effect text: shrunk until it fits its box, so a long effect never spills
	# up over the kind ribbon or down past the card.
	var desc_w := (w - 28) if full else (w - 16)
	var desc_h := 50.0 if full else 42.0
	var desc_size := 14 if full else 12
	while desc_size > 9 and UIStyle.body_bold().get_multiline_string_size(card.description, HORIZONTAL_ALIGNMENT_CENTER, desc_w, desc_size).y - 2.0 * _line_count(card.description, desc_w, desc_size) > desc_h:
		desc_size -= 1
	_desc = UIStyle.label(self, card.description, desc_size, UIStyle.INK, UIStyle.body_bold(), 0, desc_w)
	_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_desc.add_theme_constant_override("line_spacing", -2)
	_desc.position = Vector2(14, 142) if full else Vector2(8, 101)
	_desc.size = Vector2(w - 28, 50) if full else Vector2(w - 16, 60)
	if full and card.is_active():
		var usable := UIStyle.label(self, "Usable: " + _windows_text(), 11, UIStyle.INK_SOFT, UIStyle.body_bold(), 0, w - 28)
		usable.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		usable.position = Vector2(14, 193)

	_reason_bg = Control.new()
	_reason_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reason_bg.visible = false
	add_child(_reason_bg)
	# Why it can't be played: a slim dark tag with a padlock along the bottom
	# of the art (polish item 3), so the picture still shows and a hand that
	# starts mostly locked reads calm instead of a wall of red.
	_reason = UIStyle.label(self, "", 11 if full else 9, UIStyle.CREAM, UIStyle.body_heavy(), 0, 0)
	_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reason.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_reason.clip_text = true
	_reason.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_reason.position = Vector2(30, 104) if full else Vector2(22, 74)
	_reason.size = Vector2(w - 42, 20) if full else Vector2(w - 30, 16)
	_reason.visible = false
	_reason_bg.position = Vector2(12, 104) if full else Vector2(9, 74)
	_reason_bg.size = Vector2(w - 24, 20) if full else Vector2(w - 18, 16)
	_reason_bg.draw.connect(func() -> void:
		var rb := Rect2(Vector2.ZERO, _reason_bg.size)
		_reason_bg.draw_rect(rb, Color(0.1, 0.08, 0.07, 0.86))
		_reason_bg.draw_rect(Rect2(rb.position, Vector2(rb.size.x, 1)), Color(1, 1, 1, 0.12))
		_draw_padlock(_reason_bg, Vector2(10 if full else 8, rb.size.y * 0.5 + 1), 4.0 if full else 3.2, UIStyle.CREAM_DIM))

	# The chalk grade mark, over the art's top-left corner (Stage 8).
	_mark = Control.new()
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.position = _art.position + Vector2(3, 3)
	_mark.size = Vector2(32, 19) if full else Vector2(29, 17)
	_mark.visible = false
	_mark.draw.connect(func() -> void:
		draw_chalk_mark(_mark, Rect2(Vector2.ZERO, _mark.size), chalk_grade))
	add_child(_mark)

	if not mouse_entered.is_connected(_on_hover):
		mouse_entered.connect(_on_hover.bind(true))
		mouse_exited.connect(_on_hover.bind(false))


static func _line_count(text: String, width: float, font_size: int) -> int:
	var f := UIStyle.body_bold()
	var one := f.get_height(font_size)
	return maxi(1, roundi(f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size).y / maxf(one, 1.0)))


## The chalk grade mark in [param r]: a slate tag with a chalk peak and the
## grade's number, like a mark on the tally board.
static func draw_chalk_mark(ci: CanvasItem, r: Rect2, grade: int) -> void:
	if grade < 0:
		return
	var chalk := Color(0.96, 0.95, 0.9)
	ci.draw_style_box(UIStyle.box(Color(0.11, 0.12, 0.12, 0.92), 4, Color(chalk, 0.6), 1), r)
	# The peak: a solid chalk mountain, so it reads at the smallest size.
	var h := r.size.y
	var base_y := r.position.y + h * 0.78
	var px := r.position.x + h * 0.2
	var pw := h * 0.78
	ci.draw_colored_polygon(PackedVector2Array([Vector2(px, base_y), Vector2(px + pw * 0.5, r.position.y + h * 0.2), Vector2(px + pw, base_y)]), Color(chalk, 0.9))
	var fs := int(round(h * 0.92))
	var tx := px + pw + (r.end.x - (px + pw)) * 0.5
	UIStyle.draw_text_centered(ci, UIStyle.display_font(900), Vector2(tx, r.get_center().y - 0.5), str(grade), fs, chalk)


## A small padlock: shackle arc over a body, centred at [param c].
static func _draw_padlock(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_arc(c + Vector2(0, -r * 0.55), r * 0.62, PI, TAU, 10, col, maxf(1.2, r * 0.32), true)
	ci.draw_rect(Rect2(c + Vector2(-r, -r * 0.45), Vector2(r * 2.0, r * 1.5)), col)


## Where an active card can be played, in words.
func _windows_text() -> String:
	var where: PackedStringArray = []
	if card.play_windows & DecisionWindow.Kind.BEFORE_CLIMB:
		where.append("start")
	if card.play_windows & DecisionWindow.Kind.HAZARD:
		where.append("hazard")
	if card.play_windows & DecisionWindow.Kind.REST:
		where.append("ledge")
	return ", ".join(where)


func _type_text() -> String:
	var kind := _kind_text()
	# The build the card belongs to, on the full card (Stage 3 of the builds plan).
	var b := CardBuilds.build_of(card)
	if b != &"" and layout == Layout.FULL:
		kind = "%s · %s" % [kind.trim_suffix(" CARD"), CardBuilds.name_of(b).to_upper()]
	return kind


func _kind_text() -> String:
	if card.is_active():
		return "ACTIVE CARD"
	match card.category:
		CardDefinition.Category.EQUIPMENT:
			if layout == Layout.FULL and card.slot_name() != "":
				return "EQUIPMENT · %s" % card.slot_name().to_upper()
			return "EQUIPMENT"
		CardDefinition.Category.RELIC:
			return "RELIC"
	return "TECHNIQUE"


# ---- Drawing ------------------------------------------------------------------

func _draw() -> void:
	var full := layout == Layout.FULL
	var r := Rect2(Vector2.ZERO, size)
	var acc := accent()
	# Shadow grows as the card lifts.
	draw_style_box(UIStyle.box(Color(0, 0, 0, 0.0), 12, Color.TRANSPARENT, 0, int(8 + lift * 10)), r.grow(-2))
	# Selection / hover glow.
	if selected:
		var pulse := 0.55 + 0.45 * sin(_time * 5.0)
		draw_style_box(UIStyle.box(Color(0, 0, 0, 0), 14, Color(UIStyle.GOLD, 0.5 + 0.5 * pulse), 4), r.grow(5))
		draw_style_box(UIStyle.box(Color(0, 0, 0, 0), 16, Color(UIStyle.BURNT, 0.35 * pulse), 3), r.grow(9))
	elif _hovered:
		draw_style_box(UIStyle.box(Color(0, 0, 0, 0), 13, Color(UIStyle.CREAM, 0.55), 2), r.grow(4))
	# Frame: dark earth rim, accent bevel, parchment face.
	draw_style_box(UIStyle.box(UIStyle.EARTH_DEEP, 11), r)
	draw_style_box(UIStyle.box(acc.darkened(0.25), 9), r.grow(-3))
	UIStyle.draw_parchment(self, r.grow(-6), 7)
	# Art window border.
	var art_r := Rect2(_art.position, _art.size)
	draw_style_box(UIStyle.box(UIStyle.EARTH_DEEP, 4), art_r.grow(3))
	draw_style_box(UIStyle.box(acc, 3), art_r.grow(1.5))
	# Type ribbon over the bottom of the art.
	UIStyle.draw_ribbon(self, Rect2(_type.position - Vector2(6, 0), _type.size + Vector2(12, 0)), acc.darkened(0.35), 6.0)
	# Divider flourish above the text.
	var dy := _desc.position.y - 2
	draw_line(Vector2(size.x * 0.3, dy), Vector2(size.x * 0.7, dy), Color(UIStyle.INK_SOFT, 0.35), 1.0)
	UIStyle.draw_diamond(self, Vector2(size.x * 0.5, dy), 2.5, Color(acc, 0.8))
	# Rarity pip on the art window's top-right corner.
	UIStyle.draw_diamond(self, art_r.position + Vector2(art_r.size.x - 2, 2), 6.0 if full else 5.0, UIStyle.INK)
	UIStyle.draw_diamond(self, art_r.position + Vector2(art_r.size.x - 2, 2), 4.2 if full else 3.4, UIStyle.rarity_color(card.rarity))
	# Cost gem (active cards) — Momentum amber, Stamina blue.
	if card.is_active() and full:
		var gem_c := Vector2(20, 20)
		# Grip first, then Stamina, then Momentum (one gem; the footer lists all).
		var cost := card.cost_momentum
		var icon_kind := HudIcon.Kind.MOMENTUM
		var gem_col := UIStyle.MOMENTUM
		var gem_deep := UIStyle.MOMENTUM_DEEP
		if card.cost_grip > 0:
			cost = card.cost_grip
			icon_kind = HudIcon.Kind.GRIP
			gem_col = UIStyle.GRIP
			gem_deep = UIStyle.GRIP_DEEP
		elif card.cost_stamina > 0:
			cost = card.cost_stamina
			icon_kind = HudIcon.Kind.STAMINA
			gem_col = UIStyle.STAMINA
			gem_deep = UIStyle.STAMINA_DEEP
		UIStyle.draw_gem(self, gem_c, 15, gem_col, gem_deep)
		UIStyle.draw_text_centered(self, UIStyle.display_font(900), gem_c + Vector2(0, -1), str(cost), 15, UIStyle.CREAM, 4)
		draw_circle(gem_c + Vector2(13, 12), 7.5, UIStyle.INK)
		HudIcon.paint(self, icon_kind, gem_c + Vector2(13, 12), 11, gem_col)
	# Footer: cost in words and the key.
	if full:
		var foot_y := size.y - 22
		var cost_line := "Cost: %s" % card.cost_text() if card.is_active() else ""
		if cost_line != "":
			draw_string(UIStyle.body_heavy(), Vector2(14, foot_y + 9), cost_line, HORIZONTAL_ALIGNMENT_LEFT, size.x - 60, 12, UIStyle.INK_SOFT)
		if key_text != "":
			var kw := UIStyle.keycap_width(key_text)
			UIStyle.draw_keycap(self, Rect2(Vector2(size.x - kw - 10, foot_y - 6), Vector2(kw, 22)), key_text)
	# Name.
	var tf := UIStyle.display_font(800)
	var tw := tf.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, _title_size).x
	draw_string(tf, Vector2(_title_rect.position.x + (_title_rect.size.x - tw) * 0.5, _title_rect.get_center().y + _title_size * 0.36), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, _title_size, UIStyle.INK)
	# Not playable: dark wash (the reason ribbon is a child above the art).
	if not playable:
		draw_style_box(UIStyle.box(Color(0.08, 0.06, 0.05, 0.28), 9), r.grow(-3))
	if flash_amount > 0.0:
		draw_style_box(UIStyle.box(Color(1, 0.95, 0.8, 0.35 * flash_amount), 11), r)
		draw_style_box(UIStyle.box(Color(0, 0, 0, 0), 14, Color(acc.lightened(0.4), flash_amount), 4), r.grow(4))


func _process(delta: float) -> void:
	if selected:
		_time += delta
		queue_redraw()


# ---- Hover and press ------------------------------------------------------------

func _on_hover(on: bool) -> void:
	if _hovered == on:
		return
	_hovered = on
	_set_lift_target()
	_update_tips(true)
	hover_changed.emit(self, on)
	queue_redraw()


## Keyword tooltip: after a moment under the mouse; at once when the
## keyboard or controller selects the card.
func _update_tips(from_hover: bool = false) -> void:
	if not is_inside_tree():
		return
	var tips := get_node_or_null(^"/root/CardTips")
	if tips == null or card == null:
		return
	if not tips_enabled:
		return
	if selected and not InputMode.using_mouse() and not from_hover:
		tips.focus(self, card)
	elif _hovered and from_hover:
		tips.hover(self, card)
	elif not _hovered and not (selected and not InputMode.using_mouse()):
		tips.release(self)


func _exit_tree() -> void:
	var tips := get_node_or_null(^"/root/CardTips")
	if tips != null:
		tips.release(self)


func _set_lift_target() -> void:
	if not is_inside_tree():
		return
	var target := 1.0 if (_hovered or selected) else 0.0
	if _lift_tween and _lift_tween.is_valid():
		_lift_tween.kill()
	_lift_tween = create_tween()
	_lift_tween.tween_property(self, "lift", target, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	z_index = 20 if target > 0.0 else 0


func _apply_lift() -> void:
	position = home + Vector2(0, -lift * lift_height)
	scale = Vector2.ONE * (1.0 + lift * hover_scale)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit(self)
		accept_event()


# ---- Drag and drop (passive row) --------------------------------------------------

func _get_drag_data(_at: Vector2) -> Variant:
	if not reorder_enabled:
		return null
	var ghost := CardView.new()
	ghost.tips_enabled = false
	ghost.setup(card, layout, index)
	ghost.modulate = Color(1, 1, 1, 0.85)
	ghost.rotation = -0.05
	var holder := Control.new()
	holder.add_child(ghost)
	ghost.position = -size * 0.5
	set_drag_preview(holder)
	return {"card_from": index}


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return reorder_enabled and data is Dictionary and data.has("card_from")


func _drop_data(_at: Vector2, data: Variant) -> void:
	reorder_requested.emit(int(data.card_from), index)
