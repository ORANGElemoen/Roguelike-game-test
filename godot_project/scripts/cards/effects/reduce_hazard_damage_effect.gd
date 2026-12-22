@tool
class_name ReduceHazardDamageEffect
extends CardEffect
## On hazard_hit: the hazard that is hitting you does [member amount] less
## damage (never below 0). The damage then lands as its kind says.

@export var amount: int = 6


func apply(ctx: TriggerContext) -> String:
	var r := ctx.resolution
	if r == null or r.hazard_damage <= 0:
		return ""
	var before := r.hazard_damage
	r.hazard_damage = maxi(before - amount, 0)
	return "Hazard damage -%d (%d → %d)" % [before - r.hazard_damage, before, r.hazard_damage]
