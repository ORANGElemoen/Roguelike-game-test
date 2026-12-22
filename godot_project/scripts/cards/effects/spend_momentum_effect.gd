@tool
class_name SpendMomentumEffect
extends CardEffect
## Spends all your Momentum for something else (active cards):
## - GRIP: +[member amount] Grip for every [member step] Momentum (Dig Deep).
## - MULTIPLIER: +[member amount] score multiplier for every [member step]
##   Momentum (Send It).
## Momentum left over below one step is kept.

enum Into { GRIP = 0, MULTIPLIER = 1 }

@export var into: Into = Into.GRIP
## Grip per step (whole numbers) or score multiplier per step.
@export var amount: float = 2.0
@export var step: int = 4


func apply(ctx: TriggerContext) -> String:
	var s := ctx.state
	var steps := s.momentum / maxi(step, 1)
	if steps <= 0:
		return "Not enough Momentum to spend (%d)" % s.momentum
	var spent := steps * step
	var before_m := s.momentum
	s.change_momentum(-spent)
	ctx.raise(ClimbEvent.Type.MOMENTUM_CHANGED, {"delta": -spent, "value": s.momentum})
	if into == Into.MULTIPLIER:
		var before := s.score_multiplier
		s.set_score_multiplier(before + steps * amount)
		return "Spent %d Momentum (%d → %d): multiplier x%s → x%s" % [spent, before_m, s.momentum, CardEffect.fmt(before), CardEffect.fmt(s.score_multiplier)]
	var before_g := s.grip
	var gained := s.change_grip(roundi(steps * amount))
	if gained != 0:
		ctx.raise(ClimbEvent.Type.GRIP_CHANGED, {"delta": gained, "value": s.grip})
	return "Spent %d Momentum (%d → %d): Grip %+d (%d → %d)" % [spent, before_m, s.momentum, gained, before_g, s.grip]
