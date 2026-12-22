@tool
class_name ClearNumbEffect
extends CardEffect
## Clears Numb right away (Warm Hands).


func apply(ctx: TriggerContext) -> String:
	if not ctx.state.is_numb():
		return ""
	var moves := ctx.state.numb_moves
	ctx.state.clear_numb()
	return "No longer Numb (%d move%s left)" % [moves, "" if moves == 1 else "s"]
