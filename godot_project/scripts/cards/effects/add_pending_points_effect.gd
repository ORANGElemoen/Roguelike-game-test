@tool
class_name AddPendingPointsEffect
extends CardEffect
## Adds points to this movement before the score multiplier is applied.

@export var amount: int = 10


func apply(ctx: TriggerContext) -> String:
	if ctx.resolution == null:
		return ""
	var before := ctx.resolution.pending_points
	ctx.resolution.pending_points += amount
	return "Points %+d (%d → %d)" % [amount, before, ctx.resolution.pending_points]
