class_name EncounterReport
extends RefCounted
## Turns an EncounterRunner's records into readable debug text: beat,
## events, resource changes, cards triggered, trigger order, score
## calculation and the success/failure reason. Used by the debug panel and
## the headless --autorun mode.


static func format_beat(r: BeatResolution, state_after: Dictionary = {}) -> PackedStringArray:
	var lines: PackedStringArray = []
	lines.append("Beat %d: %s -> %s" % [r.beat_index + 1, r.beat.display_name, r.outcome_name().to_upper()])
	lines.append("  Reason: %s" % r.reason)
	var event_names: PackedStringArray = []
	for e in r.events:
		event_names.append(e.type_name())
	lines.append("  Events: %s" % ", ".join(event_names))
	lines.append("  Changes: Grip %+d, Stamina %+d, Momentum %+d" % [r.grip_delta, r.stamina_delta, r.momentum_gained])
	if r.is_success():
		lines.append("  Score: %d pts x%.1f = %d" % [r.pending_points, r.multiplier_used, r.points_awarded])
	if r.triggers.is_empty():
		lines.append("  Cards: none")
	else:
		lines.append("  Trigger order: %s" % r.trigger_chain())
		for t in r.triggers:
			lines.append("    %d. %s" % [t.sequence, t.describe()])
	if not state_after.is_empty():
		lines.append("  Now: Grip %d, Stamina %d, Momentum %d, Score %d, Multiplier x%.1f, Chain %d" % [
			state_after.grip, state_after.stamina, state_after.momentum,
			state_after.score, state_after.multiplier, state_after.consecutive])
	return lines


static func format_encounter(runner: EncounterRunner) -> PackedStringArray:
	var lines: PackedStringArray = []
	lines.append_array(runner.route.preview_lines())
	var card_names: PackedStringArray = []
	for card in runner.cards.cards:
		card_names.append(card.display_name)
	lines.append("Build: %s" % (", ".join(card_names) if not card_names.is_empty() else "no cards"))
	lines.append("")
	for r in runner.resolutions:
		lines.append_array(format_beat(r))
	if runner.result != null:
		lines.append("")
		lines.append(runner.result.describe())
		var s: Dictionary = runner.result.final_state
		lines.append("Final: Grip %d, Stamina %d, Momentum %d, Score %d" % [s.grip, s.stamina, s.momentum, s.score])
	return lines
