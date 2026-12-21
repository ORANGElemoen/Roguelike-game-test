@tool
class_name MultiplyPendingMomentumEffect
extends CardEffect
## Multiplies this beat's Momentum gain. Listen for momentum_resolving so
## every additive gain is already counted.

@export var factor: float = 2.0


func apply(ctx: TriggerContext) -> String:
	if ctx.resolution == null:
		return ""
	var before := roundi(ctx.resolution.pending_momentum * ctx.resolution.momentum_factor)
	ctx.resolution.momentum_factor *= factor
	var after := roundi(ctx.resolution.pending_momentum * ctx.resolution.momentum_factor)
	return "Momentum gain x%s (%d → %d)" % [_fmt(factor), before, after]


func _fmt(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.2f" % value
