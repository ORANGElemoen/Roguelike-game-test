class_name ChoiceTile
extends Control
## Base for decision-window choices that are not cards (the safer route
## signpost, the continue seal): hover lift, selection pulse, disabled state.
## Mirrors CardView's interface so the decision panel treats all options
## alike.

signal hover_changed(tile: ChoiceTile, hovered: bool)
signal pressed(tile: ChoiceTile)

var key_text: String = ""
var home: Vector2 = Vector2.ZERO:
	set(v):
		home = v
		_apply_lift()
var playable: bool = true
var reason: String = ""
var selected: bool = false:
	set(v):
		selected = v
		_retarget()
		queue_redraw()
var lift: float = 0.0:
	set(v):
		lift = v
		_apply_lift()
		queue_redraw()
var lift_height: float = 20.0
var flash_amount: float = 0.0:
	set(v):
		flash_amount = v
		queue_redraw()

var _hovered: bool = false
var _time: float = 0.0
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pivot_offset = Vector2(size.x * 0.5, size.y)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))


func set_state(p_playable: bool, p_reason: String) -> void:
	playable = p_playable
	reason = p_reason
	modulate = Color.WHITE if playable else Color(0.62, 0.58, 0.55)
	queue_redraw()


func is_hovered() -> bool:
	return _hovered


func force_hover(on: bool) -> void:
	_on_hover(on)


func flash() -> void:
	flash_amount = 1.0
	create_tween().tween_property(self, "flash_amount", 0.0, 0.6)


func _on_hover(on: bool) -> void:
	if _hovered == on:
		return
	_hovered = on
	_retarget()
	hover_changed.emit(self, on)


func _retarget() -> void:
	if not is_inside_tree():
		return
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "lift", 1.0 if (_hovered or selected) else 0.0, 0.16).set_trans(Tween.TRANS_CUBIC)
	z_index = 20 if (_hovered or selected) else 0


func _apply_lift() -> void:
	position = home + Vector2(0, -lift * lift_height)
	scale = Vector2.ONE * (1.0 + lift * 0.06)


func _process(delta: float) -> void:
	if selected:
		_time += delta
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit(self)
		accept_event()


## Pulsing outline used by subclasses when selected.
func _selection_pulse() -> float:
	return 0.55 + 0.45 * sin(_time * 5.0)
