class_name ActiveCard
extends CardView
## An active card in the decision-window hand: full-size illustrated card
## with its cost gem, effect, play windows, keyboard shortcut and whether
## it can be afforded right now. All drawing and interaction lives in
## CardView, which the passive row reuses at compact size.
##
## Drag to play: with [member play_drag_enabled] the card can be dragged
## out of the hand and dropped on the climb (DecisionWindowUI's drop zone)
## to play it. The card in the hand fades while it's being dragged.

signal play_drag_started(view: ActiveCard)
signal play_drag_ended(view: ActiveCard, dropped: bool)

var play_drag_enabled: bool = false
## The option id the decision window knows this card by ("q", "w", ...).
var option_id: String = ""
var _dragging: bool = false


func setup_active(p_card: CardDefinition, p_index: int, p_key: String) -> void:
	setup(p_card, CardView.Layout.FULL, p_index, p_key)


func is_dragging() -> bool:
	return _dragging


func _get_drag_data(at: Vector2) -> Variant:
	if not play_drag_enabled:
		return super._get_drag_data(at)
	var ghost := CardView.new()
	ghost.tips_enabled = false
	ghost.setup(card, CardView.Layout.FULL, index, key_text)
	ghost.set_state(playable, reason, used)
	ghost.rotation = -0.06
	ghost.scale = Vector2.ONE * 1.05
	var holder := Control.new()
	holder.add_child(ghost)
	ghost.position = -at
	set_drag_preview(holder)
	var tips := get_node_or_null(^"/root/CardTips")
	if tips != null:
		tips.release(self)
	_dragging = true
	modulate.a = 0.3
	play_drag_started.emit(self)
	return {"play_option": option_id}


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _dragging:
		_dragging = false
		modulate.a = 1.0
		play_drag_ended.emit(self, get_viewport().gui_is_drag_successful())
