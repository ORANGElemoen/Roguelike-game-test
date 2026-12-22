@tool
class_name AddPointsPerResourceEffect
extends CardEffect
## Adds [member amount] points to this movement for every [member step] of a
## live value: missing Grip, Momentum, Stamina or successes in a row.
## Read when the card resolves, so cards to its left count.

enum Source { MISSING_GRIP = 0, MOMENTUM = 1, STAMINA = 2, CONSECUTIVE = 3 }

@export var source: Source = Source.MISSING_GRIP
@export var amount: int = 2
@export var step: int = 5


func apply(ctx: TriggerContext) -> String:
	if ctx.resolution == null:
		return ""
	var steps := value_of(ctx.state) / maxi(step, 1)
	var add := steps * amount
	if add <= 0:
		return ""
	var before := ctx.resolution.pending_points
	ctx.resolution.pending_points += add
	return "Points %+d (%d → %d)" % [add, before, ctx.resolution.pending_points]


func value_of(state: RunState) -> int:
	match source:
		Source.MOMENTUM:
			return state.momentum
		Source.STAMINA:
			return state.stamina
		Source.CONSECUTIVE:
			return state.consecutive_successes
	return state.max_grip - state.grip
