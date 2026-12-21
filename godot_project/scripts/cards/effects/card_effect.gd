@tool
class_name CardEffect
extends Resource
## Base class for reusable card effects. Subclasses override apply(), change
## the game only through the TriggerContext, and return a short description
## for the trigger log ("" if nothing changed). Show before → after values
## so players can follow left-to-right combos.


func apply(_ctx: TriggerContext) -> String:
	push_error("CardEffect.apply() not overridden in %s" % resource_path)
	return ""


## Formats a factor without trailing zeros: 2.0 → "2", 1.5 → "1.5".
static func fmt(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return str(snappedf(value, 0.01))
