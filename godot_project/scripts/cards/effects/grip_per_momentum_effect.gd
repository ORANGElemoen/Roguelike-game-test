@tool
class_name GripPerMomentumEffect
extends CardEffect
## +[member amount] Grip for every [member step] Momentum you hold, without
## spending it (Ride It Out, the Hum build's way to stay on the wall: when
## you top out, the Momentum you didn't spend comes back as Grip).

@export var amount: int = 2
@export var step: int = 8


func apply(ctx: TriggerContext) -> String:
	var s := ctx.state
	var steps := s.momentum / maxi(step, 1)
	if steps <= 0:
		return ""
	var before := s.grip
	var applied := s.change_grip(steps * amount)
	if applied <= 0:
		return "Grip already full"
	if ctx.resolution != null:
		ctx.resolution.grip_delta += applied
	ctx.raise(ClimbEvent.Type.GRIP_CHANGED, {"delta": applied, "value": s.grip})
	return "Grip %+d from %d Momentum (%d → %d)" % [applied, s.momentum, before, s.grip]
