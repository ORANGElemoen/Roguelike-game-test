@tool
class_name MultiplyPendingPointsEffect
extends CardEffect
## Multiplies this movement's points as they stand right now (before the
## score multiplier). Only scales what cards to its left have added.

@export var factor: float = 2.0


func apply(ctx: TriggerContext) -> String:
	if ctx.resolution == null:
		return ""
	var before := ctx.resolution.pending_points
	ctx.resolution.pending_points = roundi(before * factor)
	return "Points x%s (%d → %d)" % [CardEffect.fmt(factor), before, ctx.resolution.pending_points]
