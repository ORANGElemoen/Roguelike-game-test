class_name OutcomePreview
extends InfoPanel
## Right-hand panel of a decision window: exactly what the hovered or
## selected option changes, before you confirm. Every number comes from an
## EncounterForecast (the real simulation run on a copy), never a guess.
##
## Rows: the cost paid now, the next move's outcome, Grip, Stamina,
## Momentum, points, combo, the rest of the section with no more choices,
## and how the option compares with doing nothing.

const C := EncounterForecast.Choice


## Summary when nothing is focused: how each option plays out on the next
## move. [param options] are DecisionWindowUI option dictionaries.
func show_summary(options: Array, forecasts: Dictionary, acted: bool) -> void:
	var base: EncounterForecast = forecasts.get("continue")
	kicker = "OUTCOME PREVIEW"
	accent = UIStyle.GOLD
	title_color = UIStyle.CREAM
	bottom_space = 0.0
	footer_color = UIStyle.CREAM_DIM
	if acted:
		title = "READY TO CLIMB"
		section_title = "AFTER YOUR CHOICE"
		rows = rows_for(base, null, false)
		footer = "Press Enter or click Climb on."
	else:
		title = "CHOOSE YOUR MOVE"
		section_title = "HOW EACH CHOICE PLAYS OUT"
		rows = []
		for opt in options:
			var f: EncounterForecast = forecasts.get(opt.id)
			var label := "%s  %s" % [opt.key, option_name(opt)]
			var icon := HudIcon.Kind.ARROW_UP
			if opt.card != null:
				var oc := opt.card as CardDefinition
				icon = HudIcon.Kind.GRIP if oc.cost_grip > 0 else (HudIcon.Kind.STAMINA if oc.cost_stamina > 0 else HudIcon.Kind.MOMENTUM)
			elif int(opt.choice) == C.SAFER_ROUTE:
				icon = HudIcon.Kind.FLAG
			if f == null or not f.is_possible() or (int(opt.choice) != C.CONTINUE and not bool(opt.view.get("playable"))):
				rows.append([icon, label, "can't now", Color(UIStyle.CREAM_DIM, 0.8)])
			elif f.next_move != null:
				var g := int(f.after_next().grip) - int(f.now.grip)
				rows.append([icon, label, "%s, %s Grip" % [outcome_word(f.next_move), UIStyle.signed(g)], outcome_color(f.next_move), outcome_mark(f.next_move)])
		footer = "Next move only. Hover an option for its full outcome, cost and score."
	refresh()


## The forecast for one option, compared with doing nothing.
func show_option(opt: Dictionary, f: EncounterForecast, base: EncounterForecast, is_selected: bool, acted: bool) -> void:
	kicker = "SELECTED" if is_selected else "OUTCOME PREVIEW"
	title_color = UIStyle.CREAM
	bottom_space = 0.0
	footer = ""
	footer_color = UIStyle.CREAM_DIM
	match int(opt.choice):
		C.ACTIVE_CARD:
			title = "PLAY %s" % (opt.card as CardDefinition).display_name.to_upper()
			accent = UIStyle.card_accent((opt.card as CardDefinition).family_id())
		C.SAFER_ROUTE:
			title = "TAKE THE SAFER ROUTE"
			accent = UIStyle.card_accent(&"safer_route")
		_:
			title = "CLIMB ON" if acted else "CONTINUE"
			accent = UIStyle.GOLD
	var possible := f != null and f.is_possible() and (int(opt.choice) == C.CONTINUE or bool(opt.view.get("playable")))
	if not possible:
		section_title = "CAN'T BE PLAYED NOW"
		rows = []
		footer = f.why_not if f != null and f.why_not != "" else str(opt.view.get("reason"))
		footer_color = Color("ff9a7a")
	else:
		section_title = "IF YOU CONFIRM"
		rows = rows_for(f, base if int(opt.choice) != C.CONTINUE else null, true)
		if is_selected and int(opt.choice) != C.CONTINUE:
			bottom_space = 48.0
		elif int(opt.choice) != C.CONTINUE:
			footer = "Click or press %s to select." % opt.key
	refresh()


## Rows describing a forecast. With [param base], a last row compares the
## choice with doing nothing.
static func rows_for(f: EncounterForecast, base: EncounterForecast, with_cost: bool) -> Array:
	var out: Array = []
	if f == null:
		return out
	if with_cost:
		match int(f.choice):
			C.ACTIVE_CARD:
				if f.card.cost_momentum > 0:
					out.append([HudIcon.Kind.MOMENTUM, "Cost, paid now", "-%d Momentum" % f.card.cost_momentum, UIStyle.MOMENTUM])
				if f.card.cost_stamina > 0:
					out.append([HudIcon.Kind.STAMINA, "Cost, paid now", "-%d Stamina" % f.card.cost_stamina, UIStyle.STAMINA])
				if f.card.cost_grip > 0:
					out.append([HudIcon.Kind.GRIP, "Cost, paid now", "-%d Grip" % f.card.cost_grip, UIStyle.GRIP])
			C.SAFER_ROUTE:
				out.append([HudIcon.Kind.FLAG, "Cost", "free", UIStyle.GOOD])
	var nm := f.next_move
	if nm == null:
		out.append([-1, "No moves left", "", UIStyle.CREAM])
		return out
	out.append([outcome_icon(nm), nm.beat.display_name, outcome_word(nm), outcome_color(nm), outcome_mark(nm)])
	var now := f.now
	var after := f.after_next()
	out.append(delta_row(HudIcon.Kind.GRIP, "Grip", int(now.grip), int(after.grip)))
	out.append(delta_row(HudIcon.Kind.STAMINA, "Stamina", int(now.stamina), int(after.stamina)))
	out.append(delta_row(HudIcon.Kind.MOMENTUM, "Momentum", int(now.momentum), int(after.momentum)))
	out.append([HudIcon.Kind.SCORE, "Points", "+%d" % nm.points_awarded, UIStyle.GOOD if nm.points_awarded > 0 else UIStyle.CREAM_DIM])
	out.append(combo_row(float(now.multiplier), float(after.multiplier)))
	if f.section_completed:
		out.append([HudIcon.Kind.FLAG, "Section, no more choices", "+%s pts" % UIStyle.thousands(f.section_score_gained), UIStyle.GOLD])
	else:
		out.append([HudIcon.Kind.HAZARD, "Section, no more choices", "fall at %s" % f.fall_beat_name, UIStyle.BAD])
	if base != null and base.next_move != null:
		var parts: PackedStringArray = []
		var b_after := base.after_next()
		var dg := int(after.grip) - int(b_after.grip)
		var dm := int(after.momentum) - int(b_after.momentum)
		var ds := f.section_score_gained - base.section_score_gained
		if dg != 0:
			parts.append("%s Grip" % UIStyle.signed(dg))
		if dm != 0:
			parts.append("%s Mom." % UIStyle.signed(dm))
		if ds != 0:
			parts.append("%s pts" % UIStyle.signed(ds))
		if not parts.is_empty():
			var good := ds > 0 or (ds == 0 and dg > 0)
			out.append([-1, "vs. doing nothing", ", ".join(parts), UIStyle.GOOD if good else Color("ffb08f")])
	return out


static func option_name(opt: Dictionary) -> String:
	match int(opt.choice):
		C.ACTIVE_CARD:
			return (opt.card as CardDefinition).display_name
		C.SAFER_ROUTE:
			return "Safer route"
	return "Continue"


static func delta_row(icon: HudIcon.Kind, name: String, a: int, b: int) -> Array:
	var d := b - a
	var text := "%d → %d" % [a, b] if d != 0 else "%d" % a
	var col := UIStyle.CREAM
	if d > 0:
		col = UIStyle.GOOD
	elif d < 0:
		col = UIStyle.BAD if (icon == HudIcon.Kind.GRIP and d <= -15) else Color("ffb08f")
	return [icon, name, text, col]


static func combo_row(m0: float, m1: float) -> Array:
	if m1 < m0 - 0.001:
		return [HudIcon.Kind.MULTIPLIER, "Combo", "breaks: x%.1f → x%.1f" % [m0, m1], UIStyle.BAD]
	if m1 > m0 + 0.001:
		return [HudIcon.Kind.MULTIPLIER, "Combo", "x%.1f → x%.1f" % [m0, m1], UIStyle.GOOD]
	return [HudIcon.Kind.MULTIPLIER, "Combo", "x%.1f kept" % m1, UIStyle.CREAM]


static func outcome_word(r: BeatResolution) -> String:
	match r.outcome:
		BeatResolution.Outcome.PERFECT:
			return "PERFECT"
		BeatResolution.Outcome.SUCCESS:
			return "success"
		BeatResolution.Outcome.SLIP:
			return "SLIP"
		BeatResolution.Outcome.FALL:
			return "FALL"
		BeatResolution.Outcome.REST:
			return "rest"
		BeatResolution.Outcome.SAFE:
			return "safe, half points"
	return ""


## The outcome's shape for colour-blind help (ColourMarks).
static func outcome_mark(r: BeatResolution) -> int:
	return ColourMarks.for_outcome(r.outcome)


static func outcome_color(r: BeatResolution) -> Color:
	match r.outcome:
		BeatResolution.Outcome.PERFECT:
			return UIStyle.GOLD
		BeatResolution.Outcome.SUCCESS:
			return UIStyle.GOOD
		BeatResolution.Outcome.SLIP, BeatResolution.Outcome.FALL:
			return UIStyle.BAD
	return UIStyle.COOL


static func outcome_icon(r: BeatResolution) -> int:
	if r.beat.has_hazard():
		return HudIcon.Kind.WARD if r.hazard_avoided else HudIcon.Kind.HAZARD
	if r.beat.is_rest():
		return HudIcon.Kind.REST
	return HudIcon.Kind.DIFFICULT if r.beat.is_difficult else HudIcon.Kind.MOVE
