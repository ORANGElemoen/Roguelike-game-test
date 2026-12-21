@tool
class_name AddPendingMomentumEffect
extends CardEffect
## Adds Momentum to this movement's pending gain. Cards to the right see the
## new amount (e.g. a doubling card placed after this one doubles it too).

@export var amount: int = 10


func apply(ctx: TriggerContext) -> String:
	if ctx.resolution == null:
		return ""
	var before := ctx.resolution.pending_momentum
	ctx.resolution.pending_momentum += amount
	return "Momentum %+d (%d → %d)" % [amount, before, ctx.resolution.pending_momentum]
