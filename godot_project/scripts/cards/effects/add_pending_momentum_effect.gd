@tool
class_name AddPendingMomentumEffect
extends CardEffect
## Adds Momentum to this beat's pending gain (so later multipliers in the
## Momentum window can scale it). Only works during a beat.

@export var amount: int = 10


func apply(ctx: TriggerContext) -> String:
	if ctx.resolution == null:
		return ""
	ctx.resolution.pending_momentum += amount
	return "+%d Momentum" % amount
