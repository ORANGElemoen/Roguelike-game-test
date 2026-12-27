class_name PitchResult
extends RefCounted
## How a pitch ended, for the run, the reward and the result panel.

var topped: bool = false
var fell: bool = false
var metres: float = 0.0
var height: float = 0.0
var overshoot: float = 0.0
var turns: int = 0
var grip_before: int = 0
var grip_after: int = 0
var fingertips_used: bool = false
var biggest_move: float = 0.0
var sent_supplies: int = 0
var cards_played: int = 0
## How often each card was played this pitch: deck key ("id" or "id+") -> plays.
var plays: Dictionary = {}


func grip_lost() -> int:
	return maxi(0, grip_before - grip_after)


## Supplies a topped pitch pays: 15, plus up to 20 for climbing well past
## the top, plus the Summit Flag's share.
func supplies() -> int:
	if not topped:
		return 0
	return 15 + int(minf(overshoot, height) / maxf(1.0, height) * 20.0) + sent_supplies
