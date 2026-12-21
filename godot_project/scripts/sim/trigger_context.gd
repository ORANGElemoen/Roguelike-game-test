class_name TriggerContext
extends RefCounted
## What a card's conditions and effects can see when it reacts to an event.
## Effects change the game only through this object.
##
## Values are live: an effect reads what the cards to its left have already
## done to them, and later cards read what it leaves behind.

var state: RunState
var event: ClimbEvent
## The beat being resolved, or null for section-level events.
var resolution: BeatResolution
var card: CardDefinition
## 0 for the event the simulation emitted; +1 for each follow-up step.
var depth: int = 0

var _raised: Array[ClimbEvent] = []


func _init(p_state: RunState, p_event: ClimbEvent, p_resolution: BeatResolution, p_card: CardDefinition, p_depth: int = 0) -> void:
	state = p_state
	event = p_event
	resolution = p_resolution
	card = p_card
	depth = p_depth


## Queues a follow-up event caused by this card (e.g. grip_changed after a
## card restores Grip). It resolves after every card has had its turn on
## the current event, with its own left-to-right pass.
func raise(type: ClimbEvent.Type, data: Dictionary = {}) -> void:
	var d := data.duplicate()
	d["source"] = String(card.id) if card else ""
	var beat_index := event.beat_index if event else -1
	_raised.append(ClimbEvent.new(type, beat_index, d))


func take_raised() -> Array[ClimbEvent]:
	var out := _raised
	_raised = []
	return out
