@tool
class_name ChangeMomentumEffect
extends CardEffect
## Gains or loses banked Momentum right away (for active cards and events
## outside a movement). Raises a momentum_changed follow-up.

@export var amount: int = 20


func apply(ctx: TriggerContext) -> String:
	var before := ctx.state.momentum
	var applied := ctx.state.change_momentum(amount)
	if applied == 0:
		return "Momentum unchanged (%d)" % before
	ctx.raise(ClimbEvent.Type.MOMENTUM_CHANGED, {"delta": applied, "value": ctx.state.momentum})
	return "Momentum %+d (%d → %d)" % [applied, before, ctx.state.momentum]
