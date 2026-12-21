class_name BeatResolution
extends RefCounted
## Everything that happened while resolving one beat: outcome, pending and
## final gains, events and card triggers. Presentation (animation, UI)
## reads this after the fact; it never feeds back into the result.

enum Outcome {
	SUCCESS = 0,
	PERFECT = 1,
	## Survived but did not succeed cleanly (e.g. a hazard hit). Breaks the chain.
	SLIP = 2,
	## Grip reached 0. The section fails.
	FALL = 3,
	REST = 4,
}

var beat_index: int
var beat: BeatDefinition
var outcome: Outcome = Outcome.SUCCESS
## Plain-language reason for the outcome (shown in the debug panel).
var reason: String = ""

## Momentum collected during the beat before the modifier window.
var pending_momentum: int = 0
## Multiplier applied to pending_momentum in the modifier window.
var momentum_factor: float = 1.0
## Points collected during the beat before the score multiplier.
var pending_points: int = 0

var momentum_gained: int = 0
var points_awarded: int = 0
var multiplier_used: float = 1.0
var grip_delta: int = 0
var stamina_delta: int = 0
var hazard_avoided: bool = false
## RunState.snapshot() right after this beat resolved. Presentation shows
## these values once the beat's animation has played.
var state_after: Dictionary = {}

var events: Array[ClimbEvent] = []
var triggers: Array[TriggerRecord] = []


func _init(p_beat_index: int, p_beat: BeatDefinition) -> void:
	beat_index = p_beat_index
	beat = p_beat


func outcome_name() -> String:
	var keys: Array = Outcome.keys()
	return String(keys[outcome]).to_lower()


func is_success() -> bool:
	return outcome == Outcome.SUCCESS or outcome == Outcome.PERFECT


## Card names that triggered during this beat, in order.
func trigger_chain() -> String:
	var names: PackedStringArray = []
	for record in triggers:
		names.append(record.card_name)
	return " → ".join(names)
