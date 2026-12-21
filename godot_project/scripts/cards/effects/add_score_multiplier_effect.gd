@tool
class_name AddScoreMultiplierEffect
extends CardEffect
## Raises the run's score multiplier. It stays raised until the combo chain
## breaks (see RunState.reset_chain).

@export var amount: float = 0.5


func apply(ctx: TriggerContext) -> String:
	var new_value := ctx.state.score_multiplier + amount
	ctx.state.set_score_multiplier(new_value)
	return "Score multiplier +%.1f (now x%.1f)" % [amount, ctx.state.score_multiplier]
