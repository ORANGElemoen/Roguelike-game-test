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
	## The safer route around a hazard: no hazard damage, half points, no
	## Momentum, chain kept (neither broken nor extended).
	SAFE = 5,
}

var beat_index: int
var beat: BeatDefinition
var outcome: Outcome = Outcome.SUCCESS
## Plain-language reason for the outcome (shown in the debug panel).
var reason: String = ""

## Momentum this movement will earn. Starts at the beat's base gain; cards
## change it left to right during the scoring pass, then it is committed.
var pending_momentum: int = 0
## Points this movement will earn before the score multiplier. Cards change
## it left to right; awarded = pending_points × multiplier after the pass.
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


## True when points were awarded (a success or the safer route).
func scored() -> bool:
	return is_success() or outcome == Outcome.SAFE


## Card names that triggered during this beat, in order.
func trigger_chain() -> String:
	var names: PackedStringArray = []
	for record in triggers:
		if not record.is_limit_note:
			names.append(record.card_name)
	return " → ".join(names)
