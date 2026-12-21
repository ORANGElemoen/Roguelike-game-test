@tool
class_name AddHazardWardEffect
extends CardEffect
## The next hazard is cancelled completely (Calculated Risk, decision 29).

@export var wards: int = 1


func apply(ctx: TriggerContext) -> String:
	ctx.state.hazard_wards += wards
	return "Next hazard cancelled" if wards == 1 else "Next %d hazards cancelled" % wards
