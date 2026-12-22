@tool
class_name HazardKindCondition
extends TriggerCondition
## Passes when the current beat's hazard is one of the ticked kinds.
## Use on hazard_hit, hazard_avoided or safer_route_taken.

@export_flags("Grip", "Draining", "Rattling", "Numbing") var kinds: int = 0


func is_met(ctx: TriggerContext) -> bool:
	var r := ctx.resolution
	if r == null or r.beat == null or not r.beat.has_hazard():
		return false
	return (kinds & (1 << int(r.beat.hazard_kind))) != 0


func describe() -> String:
	var names: PackedStringArray = []
	for k in 4:
		if kinds & (1 << k):
			names.append(BeatDefinition.hazard_kind_keyword(k) if k > 0 else "Grip")
	return "hazard is " + " or ".join(names)
