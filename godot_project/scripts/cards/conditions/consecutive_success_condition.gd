@tool
class_name ConsecutiveSuccessCondition
extends TriggerCondition
## Passes when the consecutive-success count is at least [member min_count]
## and (if [member every_nth] > 0) is a multiple of it.
## Flow State uses every_nth = 3; Summiteer's Watch uses min_count = 2.

@export var min_count: int = 1
@export var every_nth: int = 0


func is_met(ctx: TriggerContext) -> bool:
	var count := ctx.state.consecutive_successes
	if count < maxi(min_count, 1):
		return false
	if every_nth > 0 and count % every_nth != 0:
		return false
	return true


func describe() -> String:
	if every_nth > 0:
		return "every %dth consecutive success" % every_nth
	return "%d+ consecutive successes" % min_count
