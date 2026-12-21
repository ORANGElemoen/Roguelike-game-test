class_name TriggerRecord
extends RefCounted
## One entry in the trigger log: which card reacted to which event, and what
## it changed. Kept so the player can see WHY a card activated.

var beat_index: int
var beat_name: String
var event_type: int
var card_id: StringName
var card_name: String
var effect_text: String


func _init(p_beat_index: int, p_beat_name: String, p_event_type: int, p_card_id: StringName, p_card_name: String, p_effect_text: String) -> void:
	beat_index = p_beat_index
	beat_name = p_beat_name
	event_type = p_event_type
	card_id = p_card_id
	card_name = p_card_name
	effect_text = p_effect_text


func describe() -> String:
	return "%s on %s: %s" % [card_name, ClimbEvent.type_to_name(event_type), effect_text]
