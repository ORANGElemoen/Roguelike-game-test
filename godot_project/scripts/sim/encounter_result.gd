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
## The section's points target (0 = none, e.g. The Broken Ridge on its own).
## Reaching the top passes the section; missing the target there means a
## slip near the top that costs Grip (see "Points targets" in DESIGN_DECISIONS.md).
var target_points: int = 0
## Section points counted against the target (score gained, completion
## bonus included).
var target_score: int = 0
var target_met: bool = true
## Grip lost to the slip for a missed target (0 when met).
var slip_grip_lost: int = 0
## Grip the mountain gave back for meeting (or beating) the target ("the
## mountain leans in", Stage 1 of the builds plan, 24 Dec 2026).
var target_grip_back: int = 0
## True when any move of the section was a slip (a hazard hit). A section
## with no slip that meets its target keeps the streak going.
var slipped: bool = false
## Hand cards dropped for Stamina in this section (Stage 4).
var drops: int = 0
## The player raised the stakes before this climb (Stage 5): the target was
## STAKES_FACTOR higher, and meeting it earns a second reward pick.
var stakes_raised: bool = false
## The climb's points reached twice its target (Stage 6: SMASHED IT,
## EncounterRunner.SMASHED_TARGET_RATIO). Records only: no extra reward.
var smashed: bool = false
## True for an act's major challenge (its route has crux rules): its reward
## is one tier better (see "Major challenges" in DESIGN_DECISIONS.md).
var major_challenge: bool = false


## How the section did against its target: 0 none, < 1 missed, >= 1 met.
func target_ratio() -> float:
	if target_points <= 0:
		return 0.0
	return float(target_score) / float(target_points)


## True when the section keeps the streak going: topped out, met the
## target and never slipped.
func is_clean() -> bool:
	return completed and target_met and not slipped


func describe() -> String:
	if completed and target_points > 0 and not target_met:
		return "Section completed but missed the target (%d of %d points): slipped, -%d Grip. +%d score, peak multiplier x%.1f, %d card triggers." % [target_score, target_points, slip_grip_lost, score_gained, peak_multiplier, trigger_count]
	if completed:
		return "Section completed: +%d score (incl. %d for completion), peak multiplier x%.1f, %d card triggers." % [score_gained, completion_points_awarded, peak_multiplier, trigger_count]
	return "Section failed after %d beats: %s" % [beats_resolved, failure_reason]
