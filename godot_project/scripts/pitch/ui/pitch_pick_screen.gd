class_name PitchPickScreen
extends Control
## One screen for every v0.3 pick: a card reward after a pitch, a gear
## reward after a storm pitch or a crux, and Prue's stall. Items are cards
## (drawn as PitchCardView) or gear (drawn as tiles), each with an optional
## price in Supplies.
##
## Keys: 1-6 pick, the same key again or Enter takes it, S or Esc skips
## (leaves). A click takes an item at once.
##
##   var i: int = await pick.choose(heading, sub, items, skip_text, supplies)
## items: [{"kind": "card" | "gear" | "service", "id": StringName, "price": int}]
## A "service" is a tile with words, not a card or gear: Prue's "remove a
## card" (id remove), and the camp's Rest and Train (ids rest, train), which
## take "title" and "text" in the item.
## Returns the index taken, or -1 for skip.

signal chosen(index: int)

var heading: String = ""
var subheading: String = ""
var skip_text: String = "Skip"
var supplies: int = -1
var items: Array = []
var selected: int = -1
var _nodes: Array[Control] = []
var _skip: FeelButton
var _open: bool = false
var _asking: bool = false
## Clicks and keys are ignored for this long after the screen opens: the
## click that left the result (or took the last reward) would otherwise land
## on a card that has only just appeared under it.
const OPEN_GUARD_MS := 320
var _opened_at: int = 0
static var _pool_light: GradientTexture2D
## 1 → 0 after picking something you can't pay for.
var _short_t: float = 0.0:
	set(v):
		_short_t = v
		queue_redraw()
## 0 → 1 as the heading drops in.
var _head_t: float = 1.0:
	set(v):
		_head_t = v
		queue_redraw()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func is_open() -> bool:
	return _open


## A yes-or-no question is up (no cards or gear to pick).
func is_asking() -> bool:
	return _open and _asking


func choose(p_heading: String, p_sub: String, p_items: Array, p_skip: String = "Skip", p_supplies: int = -1) -> int:
	heading = p_heading
	subheading = p_sub
	items = p_items
	skip_text = p_skip
	supplies = p_supplies
	selected = -1
	_build()
	visible = true
	_open = true
	_opened_at = Time.get_ticks_msec()
	PitchAudio.sfx("reward_popup", 1.0, -4.0)
	var i: int = await chosen
	visible = false
	_open = false
	return i


## A yes-or-no question on the same screen: Enter or the left button says
## yes, S or Esc the right one. True for yes.
func ask(p_heading: String, p_sub: String, yes_text: String, no_text: String) -> bool:
	heading = p_heading
	subheading = p_sub
	items = []
	skip_text = no_text
	supplies = -1
	selected = -1
	_build()
	_skip.position.x += 160
	var yes := FeelButton.make(yes_text, FeelButton.Tone.PRIMARY, "Enter", _skip.size + Vector2(60, 0))
	yes.position = Vector2(_skip.position.x - 320 - 60, _skip.position.y)
	yes.attention = true
	yes.pressed.connect(func() -> void:
		if not just_opened():
			_finish(0))
	add_child(yes)
	_nodes.append(yes)
	_asking = true
	visible = true
	_open = true
	_opened_at = Time.get_ticks_msec()
	PitchAudio.sfx("reward_popup", 1.0, -4.0)
	var i: int = await chosen
	_asking = false
	visible = false
	_open = false
	return i == 0


## The offer turns over onto the table one card after another, and the
## heading drops in (UI and game feel pass, 26 Dec 2026).
func _deal_in() -> void:
	_head_t = 0.0
	var k := 0
	for n in _nodes:
		if not (n is PitchCardView or n is PitchPanel):
			continue
		n.scale = Vector2(0.02, 1.0)
		n.modulate.a = 0.0
		var tw := n.create_tween().set_parallel(true)
		tw.tween_property(n, "scale", Vector2.ONE, 0.26).set_delay(0.12 + 0.08 * k).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(n, "modulate:a", 1.0, 0.12).set_delay(0.12 + 0.08 * k)
		tw.chain().tween_callback(func() -> void: PitchAudio.sfx("card_hover", 0.9 + 0.05 * k, -10.0))
		k += 1
	var th := create_tween()
	th.tween_property(self, "_head_t", 1.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func affordable(i: int) -> bool:
	return supplies < 0 or int(items[i].get("price", 0)) <= supplies


func _build() -> void:
	for n in _nodes:
		n.queue_free()
	_nodes.clear()
	var vs := get_viewport_rect().size
	size = vs
	var n := items.size()
	var w := 172.0
	var gap := 26.0
	var x0 := (vs.x - (n * w + (n - 1) * gap)) * 0.5
	for i in n:
		var it: Dictionary = items[i]
		var node: Control
		if it.kind == "card":
			var key := String(it.id)
			var v := PitchCardView.new().setup(PitchCardLibrary.from_key(key), str(i + 1)).with_chalk()
			v.pressed.connect(func(_v) -> void: _click(i))
			node = v
		elif it.kind == "service":
			node = _service_tile(i, str(i + 1))
		else:
			node = _gear_tile(StringName(it.id), str(i + 1))
		node.position = Vector2(x0 + i * (w + gap), vs.y * 0.5 - 130)
		if node is PitchCardView:
			(node as PitchCardView).home = node.position
			(node as PitchCardView).playable = affordable(i)
			(node as PitchCardView).zoom = 0.08
		else:
			UIFeel.attach(node, false)
		node.pivot_offset = PitchCardView.SIZE * 0.5
		if it.get("sale", false):
			# A SALE tag on the card's top edge, a child so it draws over the
			# card and lifts with it.
			var tag := Control.new()
			tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tag.position = Vector2(PitchCardView.SIZE.x * 0.5 - 34, -12)
			tag.size = Vector2(68, 24)
			tag.draw.connect(func() -> void:
				tag.draw_style_box(UIStyle.box(UIStyle.BAD, 6, UIStyle.CREAM, 2, 3), Rect2(Vector2.ZERO, tag.size))
				UIStyle.draw_text_centered(tag, UIStyle.display_font(800), tag.size * 0.5 + Vector2(0, 1), "SALE", 15, UIStyle.CREAM, 0))
			node.add_child(tag)
		add_child(node)
		_nodes.append(node)
	_skip = FeelButton.make(skip_text, FeelButton.Tone.SECONDARY, "S", Vector2(280, 54))
	_skip.position = Vector2(vs.x * 0.5 - 140, vs.y - 112)
	_deal_in()
	_skip.pressed.connect(func() -> void:
		if not just_opened():
			_finish(-1))
	add_child(_skip)
	_nodes.append(_skip)
	queue_redraw()


## Paints gear [param id] as a card-sized tile on [param ci] (also the end
## screen's unlock reveal); [param key] is the keycap ("" = none).
static func paint_gear(ci: Control, id: StringName, lit: bool = false, key: String = "") -> void:
	var g := PitchGear.get_gear(id)
	var r := Rect2(Vector2.ZERO, ci.size)
	ci.draw_style_box(UIStyle.box(UIStyle.EARTH_DEEP, 11, UIStyle.GOLD if lit else UIStyle.SANDSTONE, 4 if lit else 2, 6), r)
	UIStyle.draw_parchment(ci, r.grow(-6), 7)
	var tex := PitchCardView.gear_art(id)
	var art := Rect2(14, 42, r.size.x - 28, 84)
	if tex != null:
		PitchCardView.draw_cover(ci, tex, art, 3.0)
	else:
		UIStyle.draw_vgradient(ci, art, UIStyle.SANDSTONE_LIGHT, UIStyle.EARTH)
		HudIcon.paint(ci, HudIcon.Kind.MULTIPLIER if g.is_multiplier() else HudIcon.Kind.MOVE, art.get_center(), 44, UIStyle.CREAM)
	UIStyle.draw_text_centered(ci, UIStyle.display_font(800), Vector2(r.size.x * 0.5, 24), g.title, 17 if g.title.length() < 14 else 14, UIStyle.INK)
	UIStyle.draw_ribbon(ci, Rect2(8, art.end.y - 8, r.size.x - 16, 20), UIStyle.EARTH, 6.0)
	UIStyle.draw_text_centered(ci, UIStyle.body_heavy(), Vector2(r.size.x * 0.5, art.end.y + 3), "GEAR · %s" % String(g.rarity).to_upper(), 10, UIStyle.CREAM)
	ci.draw_multiline_string(UIStyle.body_bold(), Vector2(14, art.end.y + 34), g.text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 28, 13, 4, UIStyle.INK)
	if key != "":
		UIStyle.draw_keycap(ci, Rect2(Vector2(r.size.x - 34, r.size.y - 32), Vector2(24, 22)), key)


func _gear_tile(id: StringName, key: String) -> Control:
	var tile := PitchPanel.new()
	tile.size = PitchCardView.SIZE
	tile.mouse_filter = Control.MOUSE_FILTER_STOP
	var idx := items.size()
	for j in items.size():
		if StringName(items[j].id) == id and items[j].kind == "gear":
			idx = j
	tile.painter = func(ci: Control) -> void:
		paint_gear(ci, id, selected == idx, key)
	tile.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_click(idx))
	return tile


const SERVICE_TEXT := {
	&"remove": ["Lighten the pack", "Prue takes one card out of your deck for good."],
	&"rest": ["Rest", ""],
	&"train": ["Train", "Upgrade one card in your deck."],
}


func _service_tile(idx: int, key: String) -> Control:
	var it: Dictionary = items[idx]
	var words: Array = SERVICE_TEXT.get(StringName(it.id), ["", ""])
	var title := String(it.get("title", words[0]))
	var text := String(it.get("text", words[1]))
	var tile := PitchPanel.new()
	tile.size = PitchCardView.SIZE
	tile.mouse_filter = Control.MOUSE_FILTER_STOP
	tile.painter = func(ci: Control) -> void:
		var r := Rect2(Vector2.ZERO, ci.size)
		var lit := selected == idx
		ci.draw_style_box(UIStyle.box(UIStyle.EARTH_DEEP, 11, UIStyle.GOLD if lit else UIStyle.SANDSTONE, 4 if lit else 2, 6), r)
		UIStyle.draw_parchment(ci, r.grow(-6), 7)
		var art := Rect2(14, 42, r.size.x - 28, 84)
		var top := UIStyle.COOL if StringName(it.id) == &"rest" else (UIStyle.MOMENTUM if StringName(it.id) == &"train" else UIStyle.SANDSTONE_LIGHT)
		UIStyle.draw_vgradient(ci, art, top, UIStyle.EARTH)
		var icon := HudIcon.Kind.MOVE
		match StringName(it.id):
			&"rest":
				icon = HudIcon.Kind.GRIP
			&"train":
				icon = HudIcon.Kind.MULTIPLIER
			&"remove":
				icon = HudIcon.Kind.SUPPLIES
		HudIcon.paint(ci, icon, art.get_center(), 44, UIStyle.CREAM)
		UIStyle.draw_text_centered(ci, UIStyle.display_font(800), Vector2(r.size.x * 0.5, 24), title, 17 if title.length() < 14 else 14, UIStyle.INK)
		ci.draw_multiline_string(UIStyle.body_bold(), Vector2(14, art.end.y + 30), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 28, 14, 4, UIStyle.INK)
		UIStyle.draw_keycap(ci, Rect2(Vector2(r.size.x - 34, r.size.y - 32), Vector2(24, 22)), key)
	tile.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_click(idx))
	return tile


## True in the first moment, while the offer is still being dealt.
func just_opened() -> bool:
	return Time.get_ticks_msec() - _opened_at < OPEN_GUARD_MS


func _click(i: int) -> void:
	if not just_opened():
		_take(i)


func _take(i: int) -> void:
	if not _open or i < 0 or i >= items.size():
		return
	if not affordable(i):
		# Too dear: the item shakes its head and the Supplies line flashes.
		PitchAudio.sfx("ui_back", 1.0, -6.0)
		_shake_head(_nodes[i])
		_short_t = 1.0
		create_tween().tween_property(self, "_short_t", 0.0, 0.7)
		return
	PitchAudio.sfx("card_picked" if items[i].kind == "card" else "rope_clip", 1.0, -3.0)
	_finish(i)


func _shake_head(n: Control) -> void:
	if n is PitchCardView:
		(n as PitchCardView).deny()
		return
	var tw := n.create_tween()
	for k in 4:
		tw.tween_property(n, "rotation", deg_to_rad(4.0 if k % 2 == 0 else -4.0) * (1.0 - k * 0.2), 0.04)
	tw.tween_property(n, "rotation", 0.0, 0.05)


func _finish(i: int) -> void:
	if not _open:
		return
	chosen.emit(i)


func _unhandled_input(e: InputEvent) -> void:
	if not _open or not (e is InputEventKey and e.pressed and not e.echo):
		return
	# The Enter that left the result can't answer a question it opened.
	if _asking and just_opened() and e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		return
	var label := OS.get_keycode_string(e.keycode)
	var pick := -1
	if label.is_valid_int() and int(label) >= 1 and int(label) <= items.size():
		pick = int(label) - 1
	elif e.keycode in [KEY_LEFT, KEY_RIGHT] and not items.is_empty() and not _asking:
		# ← → (a controller's D-pad) step through the offer; Enter takes it.
		var step := -1 if e.keycode == KEY_LEFT else 1
		pick = posmod((selected if selected >= 0 else (items.size() if step < 0 else -1)) + step, items.size())
		if pick == selected:
			pick = -1
	if pick >= 0:
		var i := pick
		if selected == i:
			_take(i)
		else:
			selected = i
			for j in _nodes.size():
				if _nodes[j] is PitchCardView:
					(_nodes[j] as PitchCardView).selected = j == i
					(_nodes[j] as PitchCardView).set_lift(1.0 if j == i else 0.0)
				_nodes[j].queue_redraw()
		get_viewport().set_input_as_handled()
	elif e.keycode in [KEY_ENTER, KEY_KP_ENTER] and _asking:
		_finish(0)
		get_viewport().set_input_as_handled()
	elif e.keycode in [KEY_ENTER, KEY_KP_ENTER] and selected >= 0:
		_take(selected)
		get_viewport().set_input_as_handled()
	elif e.keycode in [KEY_S, KEY_ESCAPE]:
		if _skip != null:
			UIFeel.press(_skip)
		_finish(-1)
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if not _open:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.05, 0.9))
	# A warm pool of light under the offer, so the cards sit on something.
	var pool := Vector2(size.x * 0.5, size.y * 0.5 - 10)
	var half := Vector2(620.0, 250.0)
	draw_texture_rect(pool_light(), Rect2(pool - half, half * 2.0), false, Color(UIStyle.SANDSTONE, 0.2))
	var drop := (1.0 - _head_t) * -24.0
	var hw := UIStyle.display_font(900).get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x * 0.5 + 26.0
	UIStyle.draw_text_centered(self, UIStyle.display_font(900), Vector2(size.x * 0.5, size.y * 0.5 - 210 + drop), heading, 38, Color(UIStyle.GOLD, clampf(_head_t, 0.0, 1.0)), 6)
	UIStyle.draw_diamond(self, Vector2(size.x * 0.5 - hw * clampf(_head_t, 0.0, 1.0), size.y * 0.5 - 196 + drop), 4.0, UIStyle.SANDSTONE)
	UIStyle.draw_diamond(self, Vector2(size.x * 0.5 + hw * clampf(_head_t, 0.0, 1.0), size.y * 0.5 - 196 + drop), 4.0, UIStyle.SANDSTONE)
	UIStyle.draw_text_centered(self, UIStyle.body_bold(), Vector2(size.x * 0.5, size.y * 0.5 - 172), subheading, 17, Color(UIStyle.CREAM, clampf(_head_t, 0.0, 1.0)))
	for i in items.size():
		var p := int(items[i].get("price", 0))
		if p > 0 and i < _nodes.size():
			var c: Vector2 = _nodes[i].position + Vector2(PitchCardView.SIZE.x * 0.5, PitchCardView.SIZE.y + 24)
			var full := int(items[i].get("full", p)) if items[i].get("sale", false) else p
			_draw_price(c, p, full, affordable(i))
	if supplies >= 0:
		UIStyle.draw_text_centered(self, UIStyle.body_heavy(), Vector2(size.x * 0.5, size.y - 130), "You have %d Supplies" % supplies, int(15 + 3 * _short_t), UIStyle.CREAM_DIM.lerp(UIStyle.BAD, _short_t))


## A price in Supplies centred on [param c]. On sale the full price stands
## in front of it with a red line through the number: "50  25 Supplies"
## (Orange's playtest, 27 Dec 2026: "was 50" struck through underneath was
## too small to read and looked scribbled out).
func _draw_price(c: Vector2, price: int, full: int, can: bool) -> void:
	var f := UIStyle.display_font(800)
	var col := UIStyle.GOLD if can else UIStyle.BAD
	var now := "%d Supplies" % price
	if full <= price:
		UIStyle.draw_text_centered(self, f, c, now, 18, col, 4)
		return
	const OLD_PX := 18
	const NOW_PX := 18
	const BETWEEN := 13.0
	var old := str(full)
	var ow := f.get_string_size(old, HORIZONTAL_ALIGNMENT_LEFT, -1, OLD_PX).x
	var nw := f.get_string_size(now, HORIZONTAL_ALIGNMENT_LEFT, -1, NOW_PX).x
	var x := c.x - (ow + BETWEEN + nw) * 0.5
	# Both numbers stand on one line, where an unreduced price stands.
	var base := c.y + NOW_PX * 0.35
	draw_string_outline(f, Vector2(x, base), old, HORIZONTAL_ALIGNMENT_LEFT, -1, OLD_PX, 4, UIStyle.INK)
	draw_string(f, Vector2(x, base), old, HORIZONTAL_ALIGNMENT_LEFT, -1, OLD_PX, UIStyle.CREAM)
	var mid := base - OLD_PX * 0.33
	draw_line(Vector2(x - 4, mid + 3), Vector2(x + ow + 4, mid - 3), UIStyle.BAD, 1.6, true)
	x += ow + BETWEEN
	draw_string_outline(f, Vector2(x, base), now, HORIZONTAL_ALIGNMENT_LEFT, -1, NOW_PX, 4, UIStyle.INK)
	draw_string(f, Vector2(x, base), now, HORIZONTAL_ALIGNMENT_LEFT, -1, NOW_PX, col)


## A soft round light, white fading to nothing.
static func pool_light() -> GradientTexture2D:
	if _pool_light == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.5, Color(1, 1, 1, 0.38))
		_pool_light = GradientTexture2D.new()
		_pool_light.gradient = g
		_pool_light.fill = GradientTexture2D.FILL_RADIAL
		_pool_light.fill_from = Vector2(0.5, 0.5)
		_pool_light.fill_to = Vector2(1.0, 0.5)
		_pool_light.width = 256
		_pool_light.height = 256
	return _pool_light
