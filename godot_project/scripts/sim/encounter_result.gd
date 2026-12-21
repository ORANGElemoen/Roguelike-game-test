class_name EncounterResult
extends RefCounted
## Summary of a finished encounter, for the result/reward screen.

var completed: bool = false
var failure_reason: String = ""
var beats_resolved: int = 0
var score_gained: int = 0
var completion_points_awarded: int = 0
var peak_multiplier: float = 1.0
var final_state: Dictionary = {}
var trigger_count: int = 0


func describe() -> String:
	if completed:
		return "Section completed: +%d score (incl. %d for completion), peak multiplier x%.1f, %d card triggers." % [score_gained, completion_points_awarded, peak_multiplier, trigger_count]
	return "Section failed after %d beats: %s" % [beats_resolved, failure_reason]
