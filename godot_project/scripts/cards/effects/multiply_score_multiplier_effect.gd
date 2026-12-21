@tool
class_name MultiplyScoreMultiplierEffect
extends CardEffect
## Multiplies the run's score multiplier as it stands right now, so it also
## scales every "+multiplier" card to its left (Balatro's xMult).

@export var factor: float = 1.5


func apply(ctx: TriggerContext) -> String:
	var before := ctx.state.score_multiplier
	ctx.state.set_score_multiplier(before * factor)
	return "Multiplier x%s (x%.2f → x%.2f)" % [CardEffect.fmt(factor), before, ctx.state.score_multiplier]
