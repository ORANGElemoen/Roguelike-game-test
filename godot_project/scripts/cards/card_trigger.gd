@tool
class_name CardTrigger
extends Resource
## "When <event> happens and <all conditions> hold, apply <effects>."

@export var event_type: ClimbEvent.Type = ClimbEvent.Type.MOVEMENT_SUCCEEDED
## Every condition must pass. Empty = always triggers on the event.
@export var conditions: Array[TriggerCondition] = []
## Applied in order.
@export var effects: Array[CardEffect] = []


func conditions_met(ctx: TriggerContext) -> bool:
	for condition in conditions:
		if condition != null and not condition.is_met(ctx):
			return false
	return true
