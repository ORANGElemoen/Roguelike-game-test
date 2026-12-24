extends CanvasLayer
## Autoload: the keyword tooltip beside a card, explaining the game terms it
## uses (Grip, Momentum, slip...; CardKeywords finds them).
##
## A card asks for it when the mouse rests on it ([method hover], after a
## short wait) or when the keyboard or controller moves onto it
## ([method focus], at once). One tooltip shows at a time, follows its card
## as it lifts, and goes away when the card does.
##
## The mouse can move onto the tooltip (it stays a moment after leaving the
## card) to close it (×) or turn tooltips off ("Don't show tips", same as
## Card tooltips Off in Settings). A closed tooltip stays away until the
## card is left and come back to.

const HOVER_DELAY := 0.3
## How long the tooltip waits after the card lets go, so the mouse can reach it.
const LINGER := 0.3

var tip: KeywordTooltip
var _owner: Control
var _wait: float = 0.0
## The card let go; hide after LINGER unless the mouse is on the tooltip.
var _linger: float = -1.0
## The card whose tooltip was closed with × (until it lets go).
var _closed_for: Control
## Shown by keyboard or controller focus (goes when the mouse comes back).
var _from_focus: bool = false


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"input_device_listeners")
	tip = KeywordTooltip.new()
	add_child(tip)
	tip.close_pressed.connect(func() -> void:
		_closed_for = _owner
		_hide())
	tip.never_pressed.connect(func() -> void:
		GameSettings.set_card_tips(false)
		GameSettings.save_settings()
		_hide())


## The mouse rests on [param view]; the tooltip shows after HOVER_DELAY.
func hover(view: Control, card: CardDefinition) -> void:
	_show_for(view, card, HOVER_DELAY)


## The keyboard or controller moved onto [param view]: show it now.
func focus(view: Control, card: CardDefinition) -> void:
	_show_for(view, card, 0.0)


## [param view] no longer wants the tooltip (no effect if another card has it).
## A showing tooltip lingers a moment so the mouse can reach its buttons.
func release(view: Control) -> void:
	if view == _closed_for:
		_closed_for = null
	if view != _owner or _owner == null:
		return
	if tip.visible and InputMode.using_mouse():
		_linger = LINGER
	else:
		_hide()


func on_input_device_changed() -> void:
	if _from_focus and InputMode.using_mouse():
		_hide()


func _hide() -> void:
	_owner = null
	_linger = -1.0
	tip.visible = false


func owner_view() -> Control:
	return _owner


func is_showing() -> bool:
	return tip.visible and _owner != null


func _show_for(view: Control, card: CardDefinition, wait: float) -> void:
	if not GameSettings.card_tips or view == _closed_for:
		if _owner != null and _owner != view:
			_hide()
		return
	var keywords := CardKeywords.for_card(card)
	var flavour := LoreText.card_flavour(card)
	if keywords.is_empty() and flavour == "":
		_hide()
		return
	_linger = -1.0
	_owner = view
	_from_focus = wait <= 0.0
	_wait = wait
	tip.set_keywords(keywords, flavour)
	tip.visible = wait <= 0.0
	if tip.visible:
		_place()


func _process(delta: float) -> void:
	if _owner == null:
		return
	if not is_instance_valid(_owner) or not _owner.is_inside_tree() or not _owner.is_visible_in_tree() or not GameSettings.card_tips:
		_hide()
		return
	if _linger >= 0.0:
		if Rect2(Vector2.ZERO, tip.size).has_point(tip.get_local_mouse_position()):
			return  # the mouse is on the tooltip: keep it where it is
		_linger -= delta
		if _linger < 0.0:
			_hide()
		return
	if _wait > 0.0:
		_wait -= delta
		if _wait > 0.0:
			return
		tip.visible = true
	_place()


## Panels the tooltip must leave clear (What's ahead and the outcome
## preview in a pause): Controls in this group, while they show.
const AVOID_GROUP := &"card_tip_avoid"


## Above the card when there is room, otherwise beside it (right, then
## left), on screen, and never over a panel in [constant AVOID_GROUP]:
## above, it slides sideways into the gap between the panels; if no place
## is clear, the one that covers the least wins.
func _place() -> void:
	var rect := _screen_rect(_owner)
	var vs := _owner.get_viewport().get_visible_rect().size
	var s := tip.size
	var margin := 10.0
	var avoid: Array[Rect2] = []
	for n in get_tree().get_nodes_in_group(AVOID_GROUP):
		var c := n as Control
		if c != null and c.is_visible_in_tree():
			avoid.append(_screen_rect(c).grow(6.0))
	var above_y := rect.position.y - s.y - margin
	var candidates: Array[Vector2] = []
	if above_y >= 8.0:
		candidates.append(Vector2(rect.get_center().x - s.x * 0.5, above_y))
		# Slid along, just clear of each panel's edge.
		for a in avoid:
			candidates.append(Vector2(a.end.x, above_y))
			candidates.append(Vector2(a.position.x - s.x, above_y))
	candidates.append(Vector2(rect.end.x + margin, rect.position.y))
	candidates.append(Vector2(rect.position.x - margin - s.x, rect.position.y))
	var best := Vector2.ZERO
	var best_cover := INF
	for i in candidates.size():
		var pos := candidates[i]
		pos.x = clampf(pos.x, 8.0, maxf(8.0, vs.x - s.x - 8.0))
		pos.y = clampf(pos.y, 8.0, maxf(8.0, vs.y - s.y - 8.0))
		var r := Rect2(pos, s)
		var cover := r.intersection(rect).get_area()
		for a in avoid:
			cover += r.intersection(a).get_area()
		# Of the clear places, the first (closest to the card) wins.
		cover += i * 0.001
		if cover < best_cover:
			best_cover = cover
			best = pos
		if cover < 1.0:
			break
	tip.position = best.round()


static func _screen_rect(c: Control) -> Rect2:
	var xf := c.get_global_transform_with_canvas()
	return Rect2(xf.origin, c.size * xf.get_scale())
