@tool
class_name PreventNumbEffect
extends CardEffect
## On hazard_hit: a Numbing hazard that hits you can't make you Numb.


func apply(ctx: TriggerContext) -> String:
	var r := ctx.resolution
	if r == null or r.beat.hazard_kind != BeatDefinition.HazardKind.NUMBING or r.hazard_numb_prevented:
		return ""
	r.hazard_numb_prevented = true
	return "Won't go Numb"
