@tool
class_name CardEffect
extends Resource
## Base class for reusable card effects. Subclasses override apply() and
## return a short description for the trigger log ("" if nothing changed).


func apply(_ctx: TriggerContext) -> String:
	push_error("CardEffect.apply() not overridden in %s" % resource_path)
	return ""
