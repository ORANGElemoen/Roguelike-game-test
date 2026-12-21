@tool
class_name TriggerCondition
extends Resource
## Base class for card trigger conditions. Subclasses override is_met().


func is_met(_ctx: TriggerContext) -> bool:
	return true


func describe() -> String:
	return "always"
