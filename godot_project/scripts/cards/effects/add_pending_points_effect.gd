@tool
class_name AddPendingPointsEffect
extends CardEffect
## Adds points to this beat before the score multiplier is applied.

@export var amount: int = 10


func apply(ctx: TriggerContext) -> String:
	if ctx.resolution == null:
		return ""
	ctx.resolution.pending_points += amount
	return "+%d points" % amount
