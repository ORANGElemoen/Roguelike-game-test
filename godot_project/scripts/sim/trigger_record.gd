class_name TriggerRecord
extends RefCounted
## One entry in the trigger log: which card reacted to which event, in what
## order, and what it changed. Kept so the player can see WHY a card fired.

## Position in the encounter's log, from 1. Set by TriggerLog.add().
var sequence: int = 0
var beat_index: int
var beat_name: String
var event_type: int
var card_id: StringName
var card_name: String
var effect_text: String
## 0 = reacting to the simulation's own event; 1+ = a follow-up.
var depth: int = 0
## True for a note that a chain was cut short by a safeguard.
var is_limit_note: bool = false
## The card's place in the build (0 = leftmost; -1 = unknown), so the HUD
## nudges the right copy when a build holds the same card twice.
var card_index: int = -1
## What the card did to the move's score, for the chips over the build row
## (ScoreNudge dictionaries, in the order its effects applied).
var nudges: Array[Dictionary] = []


func _init(p_beat_index: int, p_beat_name: String, p_event_type: int, p_card_id: StringName, p_card_name: String, p_effect_text: String, p_depth: int = 0) -> void:
	beat_index = p_beat_index
	beat_name = p_beat_name
	event_type = p_event_type
	card_id = p_card_id
	card_name = p_card_name
	effect_text = p_effect_text
	depth = p_depth


func describe() -> String:
	if is_limit_note:
		return "Chain stopped: %s" % effect_text
	var follow := "" if depth == 0 else " (follow-up %d)" % depth
	return "%s on %s%s: %s" % [card_name, ClimbEvent.type_to_name(event_type), follow, effect_text]
