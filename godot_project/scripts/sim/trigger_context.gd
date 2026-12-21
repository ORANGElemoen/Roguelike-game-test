class_name TriggerContext
extends RefCounted
## What a card's conditions and effects can see when it reacts to an event.
## Effects change the game only through this object.

var state: RunState
var event: ClimbEvent
## The beat being resolved, or null for section-level events.
var resolution: BeatResolution
var card: CardDefinition


func _init(p_state: RunState, p_event: ClimbEvent, p_resolution: BeatResolution, p_card: CardDefinition) -> void:
	state = p_state
	event = p_event
	resolution = p_resolution
	card = p_card
