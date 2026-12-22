@tool
class_name KeepMomentumEffect
extends CardEffect
## On hazard_hit: a Rattling hazard that hits you can't take your Momentum.


func apply(ctx: TriggerContext) -> String:
	var r := ctx.resolution
	if r == null or r.beat.hazard_kind != BeatDefinition.HazardKind.RATTLING or r.hazard_momentum_kept:
		return ""
	r.hazard_momentum_kept = true
	return "Momentum kept (%d)" % ctx.state.momentum
