@tool
class_name AddScoreMultiplierEffect
extends CardEffect
## Adds to the run's score multiplier. It stays raised until the combo chain
## breaks (see RunState.reset_chain).

@export var amount: float = 0.5


func apply(ctx: TriggerContext) -> String:
	var before := ctx.state.score_multiplier
	ctx.state.set_score_multiplier(before + amount)
	return "Multiplier %+.1f (x%.1f → x%.1f)" % [amount, before, ctx.state.score_multiplier]
