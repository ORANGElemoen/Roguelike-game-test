@tool
class_name BeatFlagCondition
extends TriggerCondition
## Passes when the current movement has every flag that is ticked here.
## Unticked flags are ignored. Use on movement_succeeded.

@export var require_difficult: bool = false
@export var require_dangerous: bool = false
@export var require_perfect: bool = false
@export var require_hazard_avoided: bool = false


func is_met(ctx: TriggerContext) -> bool:
	var r := ctx.resolution
	if r == null:
		return false
	if require_difficult and not r.beat.is_difficult:
		return false
	if require_dangerous and not r.beat.is_dangerous:
		return false
	if require_perfect and r.outcome != BeatResolution.Outcome.PERFECT:
		return false
	if require_hazard_avoided and not r.hazard_avoided:
		return false
	return true


func describe() -> String:
	var parts: PackedStringArray = []
	if require_difficult:
		parts.append("difficult")
	if require_dangerous:
		parts.append("dangerous")
	if require_perfect:
		parts.append("perfect")
	if require_hazard_avoided:
		parts.append("hazard avoided")
	return "movement is " + (" and ".join(parts) if not parts.is_empty() else "any")
