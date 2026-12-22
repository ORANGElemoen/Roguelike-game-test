extends CanvasLayer
## Autoload: the keyword tooltip beside a card, explaining the game terms it
## uses (Grip, Momentum, slip...; CardKeywords finds them).
##
## A card asks for it when the mouse rests on it ([method hover], after a
## short wait) or when the keyboard or controller moves onto it
## ([method focus], at once). One tooltip shows at a time, follows its card
## as it lifts, and goes away when the card does.

const HOVER_DELAY := 0.3

var tip: KeywordTooltip
var _owner: Control
var _wait: float = 0.0


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	tip = KeywordTooltip.new()
	add_child(tip)


## The mouse rests on [param view]; the tooltip shows after HOVER_DELAY.
func hover(view: Control, card: CardDefinition) -> void:
	_show_for(view, card, HOVER_DELAY)


## The keyboard or controller moved onto [param view]: show it now.
func focus(view: Control, card: CardDefinition) -> void:
	_show_for(view, card, 0.0)


## [param view] no longer wants the tooltip (no effect if another card has it).
func release(view: Control) -> void:
	if view == _owner:
		_owner = null
		tip.visible = false


func owner_view() -> Control:
	return _owner


func is_showing() -> bool:
	return tip.visible and _owner != null


func _show_for(view: Control, card: CardDefinition, wait: float) -> void:
	var keywords := CardKeywords.for_card(card)
	if keywords.is_empty():
		release(_owner)
		return
	_owner = view
	_wait = wait
	tip.set_keywords(keywords)
	tip.visible = wait <= 0.0
	if tip.visible:
		_place()


func _process(delta: float) -> void:
	if _owner == null:
		return
	if not is_instance_valid(_owner) or not _owner.is_inside_tree() or not _owner.is_visible_in_tree():
		_owner = null
		tip.visible = false
		return
	if _wait > 0.0:
		_wait -= delta
		if _wait > 0.0:
			return
		tip.visible = true
	_place()


## Above the card when there is room, otherwise beside it (right, then left).
func _place() -> void:
	var xf := _owner.get_global_transform_with_canvas()
	var rect := Rect2(xf.origin, _owner.size * xf.get_scale())
	var vs := _owner.get_viewport().get_visible_rect().size
	var s := tip.size
	var margin := 10.0
	var pos: Vector2
	if rect.position.y - s.y - margin >= 8.0:
		pos = Vector2(rect.get_center().x - s.x * 0.5, rect.position.y - s.y - margin)
	elif rect.end.x + margin + s.x <= vs.x - 8.0:
		pos = Vector2(rect.end.x + margin, rect.position.y)
	else:
		pos = Vector2(rect.position.x - margin - s.x, rect.position.y)
	pos.x = clampf(pos.x, 8.0, maxf(8.0, vs.x - s.x - 8.0))
	pos.y = clampf(pos.y, 8.0, maxf(8.0, vs.y - s.y - 8.0))
	tip.position = pos.round()
