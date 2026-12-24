class_name HazardPanel
extends InfoPanel
## Left-hand panel of a decision window: what's ahead. At a hazard it
## gives the hazard its own illustration, heading and one-sentence danger
## with its damage, then what doing nothing costs (from a real forecast).
## How each choice changes the outcome is in the OutcomePreview opposite.

const C := EncounterForecast.Choice

## 0 to 2: the act this climb is in, so a move shows that act's picture
## (canyon in Act I, glacier in Act II, summit ridge in Act III).
var act_index: int = 0


func show_window(runner: EncounterRunner, options: Array, forecasts: Dictionary) -> void:
	var w := runner.window
	var base: EncounterForecast = forecasts.get("continue")
	var beats := runner.route.beats
	var next: BeatDefinition = beats[w.next_beat_index] if w.next_beat_index < beats.size() else null
	kicker = "WHAT'S AHEAD"
	footer = ""
	match w.kind:
		DecisionWindow.Kind.HAZARD:
			art_id = &"hazard"
			# Painted hazard art, when saved as assets/ui/hazards/<name>.png
			# (e.g. hazards/snagged_rope.png): see NEW_CARD_ART_PROMPTS.md.
			var painted := StringName("hazard_" + next.hazard_name.to_lower().replace(" ", "_").replace("-", "_").replace("'", ""))
			if CardArt.image_for(painted) != null:
				art_id = painted
			accent = UIStyle.BAD
			title = next.hazard_name.to_upper()
			title_color = Color("ff9a7a")
			if next.hazard_keyword() != "":
				kicker = "WHAT'S AHEAD  ·  %s HAZARD" % next.hazard_keyword().to_upper()
			var damage := runner.hazard_damage_at(w.next_beat_index)
			sentence = "%s Unprepared, you %s. It's a slip: the combo resets." % [next.description.get_slice(".", 0) + ".", next.hit_text(damage)]
			if next.hazard_kind == BeatDefinition.HazardKind.GRIP:
				sentence = "%s Unprepared, you lose %d Grip and the combo." % [next.description.get_slice(".", 0) + ".", damage]
		DecisionWindow.Kind.REST:
			art_id = CardArt.pick(CardArt.act_art(&"map_rest", act_index), &"rest")
			accent = UIStyle.STAMINA
			title = "NEXT: %s" % next.display_name.to_upper() if next else ""
			title_color = UIStyle.COOL
			sentence = next.description if next else ""
		_:
			art_id = CardArt.pick(CardArt.act_art(&"map_climb", act_index), &"start")
			accent = UIStyle.BURNT
			title = "NEXT: %s" % next.display_name.to_upper() if next else ""
			title_color = UIStyle.SANDSTONE_LIGHT
			sentence = _route_sentence(runner.route)
	section_title = "WHAT HAPPENS NEXT" if w.acted else "IF YOU DO NOTHING"
	rows = _short_rows(base)
	refresh()


func _short_rows(f: EncounterForecast) -> Array:
	var out: Array = []
	if f == null or f.next_move == null:
		return out
	var nm := f.next_move
	var after := f.after_next()
	out.append([OutcomePreview.outcome_icon(nm), nm.beat.display_name, OutcomePreview.outcome_word(nm), OutcomePreview.outcome_color(nm), OutcomePreview.outcome_mark(nm)])
	out.append(OutcomePreview.delta_row(HudIcon.Kind.GRIP, "Grip", int(f.now.grip), int(after.grip)))
	out.append(OutcomePreview.combo_row(float(f.now.multiplier), float(after.multiplier)))
	out.append([HudIcon.Kind.SCORE, "Points", "+%d" % nm.points_awarded, UIStyle.GOOD if nm.points_awarded > 0 else UIStyle.CREAM_DIM])
	return out


static func _route_sentence(route: RouteDefinition) -> String:
	if route.is_major_challenge():
		var lines: PackedStringArray = []
		for rule in route.rules:
			lines.append(rule.line())
		return " ".join(lines)
	var hazards := 0
	var rests := 0
	for b in route.beats:
		if b.has_hazard():
			hazards += 1
		if b.is_rest():
			rests += 1
	return "%d moves, %d hazard%s, %d resting ledge%s. Plan your active cards." % [
		route.beat_count(), hazards, "" if hazards == 1 else "s", rests, "" if rests == 1 else "s"]
