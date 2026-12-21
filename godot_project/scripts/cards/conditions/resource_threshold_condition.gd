@tool
class_name ResourceThresholdCondition
extends TriggerCondition
## Passes when a resource is below (or at/above) a threshold, read live.

enum Resource_ { GRIP = 0, STAMINA = 1, MOMENTUM = 2 }

@export var resource: Resource_ = Resource_.GRIP
@export var threshold: int = 20
## True = passes when the value is below the threshold.
@export var below: bool = true


func is_met(ctx: TriggerContext) -> bool:
	var value := _value(ctx.state)
	return value < threshold if below else value >= threshold


func _value(state: RunState) -> int:
	match resource:
		Resource_.STAMINA:
			return state.stamina
		Resource_.MOMENTUM:
			return state.momentum
	return state.grip


func describe() -> String:
	var names: Array = Resource_.keys()
	return "%s %s %d" % [String(names[resource]).capitalize(), "below" if below else "at least", threshold]
