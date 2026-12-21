@tool
class_name ChangeGripEffect
extends CardEffect
## Gains or loses Grip right away. Raises a grip_changed follow-up event, so
## other cards can react to it (with the chain safeguards in CardManager).

@export var amount: int = 5


func apply(ctx: TriggerContext) -> String:
	var before := ctx.state.grip
	var applied := ctx.state.change_grip(amount)
	if applied == 0:
		return "Grip unchanged (%d)" % before
	if ctx.resolution != null:
		ctx.resolution.grip_delta += applied
	ctx.raise(ClimbEvent.Type.GRIP_CHANGED, {"delta": applied, "value": ctx.state.grip})
	return "Grip %+d (%d → %d)" % [applied, before, ctx.state.grip]
