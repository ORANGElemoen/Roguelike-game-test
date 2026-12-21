@tool
class_name BoostNextMovementEffect
extends CardEffect
## The next movement's points are multiplied after its card pass (Last Push).

@export var points_factor: float = 2.0


func apply(ctx: TriggerContext) -> String:
	ctx.state.next_move_points_factor *= points_factor
	return "Next movement scores x%s points" % CardEffect.fmt(points_factor)
