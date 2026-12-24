class_name PassiveCardRow
extends Control
## The passive build as a compact card row at the bottom of the screen.
##
## Cards sit in their real resolution order, numbered 1..n with arrows
## between them, because order changes the result (strict left-to-right).
## Hover inspects a card. Reordering (drag, or 1-9 then ← →) is allowed
## only between encounters: before the first move and after the section
## ends. While climbing, the row shows a lock.

signal reorder_requested(from: int, to: int)
signal card_clicked(index: int)

const GAP := 30.0
const HEADER_H := 34.0
const PAD := 18.0
## Widest the row may get. Bigger builds (up to 8 techniques plus three
## pieces of equipment) overlap their cards to fit, like a fanned hand.
const MAX_W := 1240.0

var views: Array[CardView] = []
var locked: bool = false
var _selected: int = -1
var _collapsed: float = 0.0
var _tip: PanelContainer
var _tip_title: Label
var _tip_body: Label
var _tip_order: Label
var _lock_text: String = ""
## Resting y position, set by the HUD layout.
var _base_y: float = 0.0


func place_at(pos: Vector2) -> void:
	_base_y = pos.y
	position = Vector2(pos.x, pos.y + _collapsed * size.y)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip = PanelContainer.new()
	var sb := UIStyle.box(UIStyle.CHARCOAL, 8, UIStyle.SANDSTONE.darkened(0.2), 2, 8)
	sb = sb.duplicate()
	sb.set_content_margin_all(10)
	_tip.add_theme_stylebox_override("panel", sb)
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.z_index = 50
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	_tip.add_child(box)
	_tip_title = UIStyle.label(box, "", 15, UIStyle.SANDSTONE_LIGHT, UIStyle.display_font(800))
	_tip_body = UIStyle.label(box, "", 15, UIStyle.CREAM, UIStyle.body_bold(), 0, 250)
	_tip_order = UIStyle.label(box, "", 13, UIStyle.CREAM_DIM, UIStyle.body_font(), 0, 250)
	add_child(_tip)
	_tip.visible = false


func setup(cards: Array[CardDefinition]) -> void:
	for v in views:
		v.queue_free()
	views.clear()
	for i in cards.size():
		var v := CardView.new()
		v.setup(cards[i], CardView.Layout.COMPACT, i)
		v.lift_height = 34.0
		v.hover_scale = 0.18
		v.hover_changed.connect(_on_hover)
		v.pressed.connect(func(view: CardView) -> void: card_clicked.emit(view.index))
		v.reorder_requested.connect(func(from: int, to: int) -> void: reorder_requested.emit(from, to))
		add_child(v)
		views.append(v)
	move_child(_tip, -1)
	var n := cards.size()
	var row_w := CardView.COMPACT_SIZE.x + maxf(n - 1, 0) * _step() + PAD * 2
	custom_minimum_size = Vector2(maxf(row_w, 320), HEADER_H + CardView.COMPACT_SIZE.y + 40)
	size = custom_minimum_size
	_place()
	set_locked(locked, _lock_text)


func set_locked(p_locked: bool, text: String = "") -> void:
	locked = p_locked
	_lock_text = text
	for v in views:
		v.reorder_enabled = not locked
		v.mouse_default_cursor_shape = Control.CURSOR_HELP if locked else Control.CURSOR_DRAG
	queue_redraw()


func set_selected(index: int) -> void:
	_selected = index
	for v in views:
		v.selected = v.index == index
	queue_redraw()


## Slides the row down so only its header shows (decision windows).
func collapse(on: bool) -> void:
	var t := create_tween()
	t.tween_method(_set_collapse, _collapsed, 1.0 if on else 0.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_collapse(v: float) -> void:
	_collapsed = v
	modulate.a = 1.0 - v
	position.y = _base_y + v * size.y
	visible = v < 0.99


## Flashes a card and its order number. Returns the card's screen centre.
func flash(card_id: StringName) -> Vector2:
	for v in views:
		if v.card.id == card_id:
			v.flash()
			return v.global_position + v.size * 0.5 * v.scale
	return Vector2(-1, -1)


## The view for the card at [param index] in the build (falling back to the
## first with [param card_id] when the index doesn't match), or null.
func view_for(index: int, card_id: StringName) -> CardView:
	if index >= 0 and index < views.size() and views[index].card != null and views[index].card.id == card_id:
		return views[index]
	for v in views:
		if v.card != null and v.card.id == card_id:
			return v
	return null


## A scoring card's nudge (Stage 6): it flashes and, with [param bump],
## hops up a little. Returns the screen point just above the card's top
## centre, where its chip rises from ((-1, -1) when it isn't in the row).
func nudge(index: int, card_id: StringName, bump: bool = true) -> Vector2:
	var v := view_for(index, card_id)
	if v == null or not visible:
		return Vector2(-1, -1)
	if bump:
		v.bump()
	else:
		v.flash()
	return v.global_position + Vector2(v.size.x * 0.5 * v.scale.x, -6.0)


func _place() -> void:
	var drop := 0.0
	for i in views.size():
		var v := views[i]
		v.home = Vector2(PAD + i * _step(), HEADER_H + 14 + drop)
	queue_redraw()


## Distance between card left edges: the normal gap, or less when the build
## is too long for MAX_W.
func _step() -> float:
	var n := views.size()
	var normal := CardView.COMPACT_SIZE.x + GAP
	if n <= 1:
		return normal
	return minf(normal, (MAX_W - PAD * 2 - CardView.COMPACT_SIZE.x) / float(n - 1))


func _on_hover(view: CardView, on: bool) -> void:
	if not on:
		_tip.visible = false
		return
	var n := views.size()
	_tip_title.text = view.card.display_name
	_tip_body.text = view.card.description
	var where := "Resolves %d of %d" % [view.index + 1, n]
	if view.index > 0:
		where += ", after %s" % views[view.index - 1].card.display_name
	if view.index < n - 1:
		where += ("," if view.index > 0 else ",") + " before %s" % views[view.index + 1].card.display_name
	where += "."
	if locked:
		where += "\nThe build is locked while climbing."
	else:
		where += "\nDrag to move it, or press %d then ← →." % (view.index + 1)
	_tip_order.text = where
	_tip.reset_size()
	_tip.visible = true
	var tip_size := _tip.get_combined_minimum_size()
	var x := clampf(view.home.x + CardView.COMPACT_SIZE.x * 0.5 - tip_size.x * 0.5, -40, size.x - tip_size.x + 40)
	_tip.position = Vector2(x, view.home.y - tip_size.y - 60)


func _draw() -> void:
	var n := views.size()
	if n == 0:
		return
	var drop := 0.0
	# Tray: a carved ledge the cards rest on.
	var tray := Rect2(0, HEADER_H - 4 + drop, size.x, size.y - HEADER_H + 30)
	UIStyle.draw_panel(self, tray, 12, UIStyle.CHARCOAL, false)
	# Header plaque.
	var head_text := "YOUR BUILD  ·  RESOLVES LEFT  ▸  RIGHT"
	var f := UIStyle.display_font(800)
	var hw := f.get_string_size(head_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var plaque := Rect2(size.x * 0.5 - hw * 0.5 - 40, drop, hw + 80, 28)
	UIStyle.draw_ribbon(self, plaque, UIStyle.EARTH, 10)
	draw_string(f, Vector2(plaque.position.x + 40, drop + 19), head_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.CREAM)
	HudIcon.paint(self, HudIcon.Kind.LOCK if locked else HudIcon.Kind.UNLOCK, Vector2(plaque.position.x + 24, drop + 14), 15, UIStyle.SANDSTONE_LIGHT if locked else UIStyle.GOOD)
	if _lock_text != "":
		var lw := UIStyle.body_bold().get_string_size(_lock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var lr := Rect2(size.x * 0.5 - lw * 0.5 - 10, size.y - 4, lw + 20, 0)
		draw_string(UIStyle.body_bold(), Vector2(lr.position.x + 10, lr.position.y), _lock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.CREAM_DIM)
	# Order medallions and arrows between cards.
	for i in n:
		var v := views[i]
		var top := Vector2(v.home.x + CardView.COMPACT_SIZE.x * 0.5, v.home.y - 7)
		if i < n - 1 and _step() >= CardView.COMPACT_SIZE.x + 14:
			var ax := v.home.x + (CardView.COMPACT_SIZE.x + _step()) * 0.5
			var ay := v.home.y + CardView.COMPACT_SIZE.y * 0.5
			draw_colored_polygon(PackedVector2Array([Vector2(ax - 6, ay - 9), Vector2(ax + 7, ay), Vector2(ax - 6, ay + 9)]), UIStyle.SANDSTONE.darkened(0.1))
		if true:
			var mc := top
			draw_circle(mc, 13, UIStyle.INK)
			draw_circle(mc, 11, UIStyle.BURNT if v.flash_amount > 0.05 else UIStyle.EARTH)
			draw_arc(mc, 11, 0, TAU, 24, UIStyle.SANDSTONE, 1.5, true)
			UIStyle.draw_text_centered(self, UIStyle.display_font(900), mc + Vector2(0, -1), str(i + 1), 13, UIStyle.CREAM)


func _process(_delta: float) -> void:
	# Medallions follow the cards' flash.
	for v in views:
		if v.flash_amount > 0.0:
			queue_redraw()
			return
