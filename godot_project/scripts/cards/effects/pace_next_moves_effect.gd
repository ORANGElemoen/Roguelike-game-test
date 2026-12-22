@tool
class_name PaceNextMovesEffect
extends CardEffect
## Paced: the next [member moves] movements each cost [member amount] less
## Stamina (Pace Yourself). Playing it again restarts the count.

@export var amount: int = 4
@export var moves: int = 3


func apply(ctx: TriggerContext) -> String:
	ctx.state.paced_moves = maxi(ctx.state.paced_moves, moves)
	ctx.state.paced_stamina = maxi(ctx.state.paced_stamina, amount)
	return "Paced: next %d moves -%d Stamina" % [ctx.state.paced_moves, ctx.state.paced_stamina]
