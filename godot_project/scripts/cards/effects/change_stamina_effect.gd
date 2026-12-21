@tool
class_name ChangeStaminaEffect
extends CardEffect
## Gains or loses Stamina right away. Raises a stamina_changed follow-up.

@export var amount: int = 5


func apply(ctx: TriggerContext) -> String:
	var before := ctx.state.stamina
	var applied := ctx.state.change_stamina(amount)
	if applied == 0:
		return "Stamina unchanged (%d)" % before
	if ctx.resolution != null:
		ctx.resolution.stamina_delta += applied
	ctx.raise(ClimbEvent.Type.STAMINA_CHANGED, {"delta": applied, "value": ctx.state.stamina})
	return "Stamina %+d (%d → %d)" % [applied, before, ctx.state.stamina]
