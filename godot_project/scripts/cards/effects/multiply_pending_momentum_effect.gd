@tool
class_name MultiplyPendingMomentumEffect
extends CardEffect
## Multiplies this movement's pending Momentum as it stands right now: it
## only scales what cards to its LEFT have already added.

@export var factor: float = 2.0


func apply(ctx: TriggerContext) -> String:
	if ctx.resolution == null:
		return ""
	var before := ctx.resolution.pending_momentum
	ctx.resolution.pending_momentum = roundi(before * factor)
	return "Momentum x%s (%d → %d)" % [CardEffect.fmt(factor), before, ctx.resolution.pending_momentum]
