class_name EncounterForecast
extends RefCounted
## "What happens if I choose this?" for a decision window.
##
## Forks the encounter (EncounterRunner.fork), applies one choice, then plays
## the next movement and the rest of the section with no further choices.
## The simulation is deterministic, so the forecast is exact, not an
## estimate. The real encounter is never touched.
##
## The UI compares a choice's forecast with the "do nothing" forecast to show
## Grip lost or kept, Stamina spent, Momentum gained or spent and the score
## change before the player confirms.

enum Choice {
	CONTINUE = 0,
	ACTIVE_CARD = 1,
	SAFER_ROUTE = 2,
}

var choice: Choice = Choice.CONTINUE
var card: CardDefinition
## Why the choice can't be made now ("" = it can).
var why_not: String = ""

## Resources right now, before choosing.
var now: Dictionary = {}
## Resources right after the choice (costs paid, instant effects applied).
var after_choice: Dictionary = {}
## The next beat resolved with this choice, or null if no beat is left.
var next_move: BeatResolution
## The rest of the section, making no further choices.
var section_completed: bool = false
var section_end: Dictionary = {}
## Score from now to the end of the section (completion points included).
var section_score_gained: int = 0
var fall_beat_name: String = ""


static func make(runner: EncounterRunner, p_choice: Choice, p_card: CardDefinition = null) -> EncounterForecast:
	var f := EncounterForecast.new()
	f.choice = p_choice
	f.card = p_card
	f.now = runner.state.snapshot()
	var sim := runner.fork()
	match p_choice:
		Choice.ACTIVE_CARD:
			f.why_not = sim.play_active(p_card)
		Choice.SAFER_ROUTE:
			if not sim.take_safer_route():
				f.why_not = sim.why_no_safer_route()
				if f.why_not == "":
					f.why_not = "The safer route is only offered at a hazard."
	f.after_choice = sim.state.snapshot()
	if f.why_not != "":
		return f
	sim.continue_climb()
	if sim.has_next_beat():
		f.next_move = sim.step()
	while sim.has_next_beat():
		sim.step()
	if sim.result != null:
		f.section_completed = sim.result.completed
		f.section_end = sim.result.final_state
		if not sim.result.completed and not sim.resolutions.is_empty():
			f.fall_beat_name = sim.resolutions[-1].beat.display_name
	else:
		f.section_end = sim.state.snapshot()
	f.section_score_gained = int(f.section_end.get("score", f.now.score)) - int(f.now.score)
	return f


func is_possible() -> bool:
	return why_not == ""


## Points the next movement earns (0 if none).
func next_points() -> int:
	return next_move.points_awarded if next_move != null else 0


## Grip / Stamina / Momentum / score after the next movement.
func after_next() -> Dictionary:
	return next_move.state_after if next_move != null else after_choice


func title() -> String:
	match choice:
		Choice.ACTIVE_CARD:
			return card.display_name if card else "Active card"
		Choice.SAFER_ROUTE:
			return "Safer route"
	return "Continue"
