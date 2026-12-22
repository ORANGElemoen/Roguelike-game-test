class_name LoreText
extends RefCounted
## The game's story in words (see documentation/LORE.md): Jeff Morrow climbs
## Old Tally, a mountain that keeps score, to bring back his Nana June's
## memories, one summit register page per grade.
##
## Every line of lore that a screen shows lives here, so the story reads the
## same everywhere and can be edited in one place. Presentation only: the
## simulation never reads any of it.

## Under the title on the main menu.
const TAGLINE := "A MOUNTAIN THAT KEEPS SCORE"

## Main menu subtitle for Progress.
const PROGRESS_SUBTITLE := "The tally board: unlocks and grades"

## The trader's screen.
const TRADER_TITLE := "PRUE AND BISCUIT"
const TRADER_GREETING := "Prue: \"Money's no use on a ledge, but a tin of beans is.\""
const MEAL_TITLE := "PRUE'S STEW"

## End screen titles.
const SUMMIT_TITLE := "SUMMIT REACHED"
const FALL_TITLE := "SENT DOWN"

## Why the run ended, in ExpeditionState.end_reason.
const SUMMIT_REASON := "You reached the top of Old Tally and signed the summit register."
const FALL_REASON := "Sent down from %s. %s"

## What Mags says when Jeff wakes on the inn's doorstep, by the act he
## fell in (index 0 to 2). One is picked by the run's seed.
const MAGS_FALL_LINES := [
	[
		"Mags: \"Morning. Everyone's first time on the Buttress goes like that. Tea's on.\"",
		"Mags: \"Loose rock? Have an answer for it before it gets there, love.\"",
		"Mags: \"Don't name anything up there. You'll get attached.\"",
	],
	[
		"Mags: \"Seracs?\" Jeff: \"Seracs.\" Mags pours the tea.",
		"Mags: \"Answer the Icefall as it comes, calmly. Arthur's words, not mine.\"",
		"Mags: \"The glacier lies. Always has. Drink your tea.\"",
	],
	[
		"Mags: \"So close you could see the register. Get some sleep.\"",
		"Mags: \"The ridge throws everyone off once. June too, if you can believe it.\"",
		"Mags: \"Thin air does that. You'll get there.\"",
	],
]

## On the end screen after a summit.
const SUMMIT_LINE := "Jeff: \"Hello, Nana.\""

## The toast when a new mountain starts.
const NEW_MOUNTAIN := "Old Tally moved in the night (seed %d). Choose your first route."

## One line for each act, shown when you make camp and look up at the next one.
const ACT_INTROS := [
	"The Lower Slopes: warm sandstone and pines, the part that pretends to be friendly.",
	"The Glacier: blue, white and very loud. The snow bridges lie.",
	"Summit Ridge: thin as a bread knife. The register is at the top.",
]

## The year June wrote each grade's page in the register (grade 0 to 8).
const PAGE_YEARS := [1966, 1968, 1971, 1974, 1977, 1984, 1987, 1989, 1990]

## Who gave each starting kit, under its description.
const KIT_ORIGINS := {
	&"starter": "Nana June's watch, and the pack Mags shoved at you on your first morning.",
	&"alpinist": "Dez's old light-and-fast rack, left for you after the Buttress.",
	&"traders_purse": "Prue put you on her loyalty scheme: less kit, more credit.",
	&"big_wall": "A heavy, safe rack from Kasia and the Apex lot, once they stopped laughing at your boots.",
}

## Who hands over each milestone's reward, added to its unlock message.
const MILESTONE_GIFTS := {
	&"clear_act_1": "Dez left you their old rack.",
	&"finish_3_runs": "Mags took a rope down from the inn's beams: \"You'll want this more than I do.\"",
	&"visit_5_traders": "Prue has put you on her loyalty scheme.",
	&"upgrade_a_card": "You found it written in the margin of the register's inside cover.",
	&"clear_act_2": "Hennie gave you a pair of Grandad Arthur's crampons. He never used them.",
	&"climb_25_sections": "Kasia and the Apex lot have stopped laughing at your boots.",
	&"score_goal": "The mountain left it on the tally board, in its own chalk.",
	&"summit": "It's how June climbed in 1966.",
	&"summit_grade_3": "June remembers enough to teach it again.",
}

## A line of story on cards that have one, shown in the card's tooltip.
## Keyed by the card's id; "+" versions and copies share their card's line.
const CARD_FLAVOUR := {
	&"summiteers_watch": "Nana's. Cracked glass. Still ticking.",
	&"calculated_risk": "\"Look up first. Have a plan before it gets there.\" June, to Jeff, aged nine.",
	&"chalk_up": "Kevin the chalk bag, doing his one job.",
	&"dynamic_climber": "The hum, part one: stop thinking.",
	&"flow_state": "The hum, part two: \"The mountain likes a climber who hums.\"",
	&"climbing_rhythm": "Like carrying a full cup of tea up the stairs without looking at it.",
	&"steady_breathing": "Hennie breathes like this when he chops wood. He never seems tired.",
	&"second_wind": "\"A slip's not a fall. A slip is just yours.\" June, 1977.",
	&"nerves_of_steel": "By Grade 8 Jeff is the same man. He's just stopped looking down.",
	&"hazard_reader": "The mountain asks a question. Answer it.",
	&"precision_footwork": "His foot found the edge without him looking.",
	&"quick_thinking": "Gerald is faster. Gerald is always faster.",
	&"bold_line": "Climb your own line. June would approve, probably.",
	&"unstoppable_pace": "How June climbed in 1966.",
	&"crux_master": "June remembers enough to teach it again.",
	&"emergency_supplies": "A dented tin with a juniper sprig on the lid.",
	&"adrenaline_rush": "\"No, no, I meant to do that.\"",
	&"last_push": "The mountain watches the last moves more closely than anything else.",
	&"chalk_pause": "\"Just going to sit here and be a person for a minute.\"",
	&"deep_breath": "Thin air or not, breathe.",
	&"rest_step": "One step, one breath. The pace Hennie walks to the woodpile.",
	&"brace": "Answer it as it comes, calmly. Grandad Arthur's advice.",
	&"bolt_anchor": "Somebody fixed this here years ago. Somebody with manners.",
	&"dyno": "Like riding a bicycle downhill with no hands.",
	&"read_the_rock": "The rock always tells you what's coming. Usually just in time.",
	&"warm_up": "A few laps on June's practice boulder.",
	&"big_reach": "Margaret the ice axe would like it noted that she helped.",
	&"crimp_focus": "Written in the margin of the register's inside cover.",
	&"all_in": "Left on the tally board, in the mountain's own chalk.",
	&"approach_shoes": "The walk always feels shorter when somebody's waiting at home.",
	&"chalk_bag": "Kevin's bigger cousin.",
	&"guide_rope": "From the beams of the Sent-Down Inn. \"You'll want this more than I do.\"",
	&"precision_crampons": "Grandad Arthur's. Never used.",
	&"sticky_gloves": "Not Arthur's. Arthur's were worse.",
	&"trail_rations": "Prue's. She charges for them even when she says they're free.",
}

## What Mags says after a fall in act [param act] (0 to 2), picked by [param seed].
static func mags_fall_line(act: int, seed: int) -> String:
	var lines: Array = MAGS_FALL_LINES[clampi(act, 0, MAGS_FALL_LINES.size() - 1)]
	return lines[posmod(seed, lines.size())]


## The line under the end screen's reason.
static func end_line(won: bool, act: int, seed: int) -> String:
	return SUMMIT_LINE if won else mags_fall_line(act, seed)


## "June's page, 1968" for [param grade].
static func page_label(grade: int) -> String:
	return "June's page, %d" % PAGE_YEARS[clampi(grade, 0, PAGE_YEARS.size() - 1)]


## The act intro for act [param act], or "" past the last act.
static func act_intro(act: int) -> String:
	return ACT_INTROS[act] if act >= 0 and act < ACT_INTROS.size() else ""


## Where a starting kit came from, or "".
static func kit_origin(kit_id: StringName) -> String:
	return KIT_ORIGINS.get(kit_id, "")


## Who hands over a milestone's reward, or "".
static func milestone_gift(milestone_id: StringName) -> String:
	return MILESTONE_GIFTS.get(milestone_id, "")


## The card's own id without the "+" or copy suffix ("brace_plus@2" -> brace).
static func base_card_id(id: StringName) -> StringName:
	var s := String(id)
	var at := s.find("@")
	if at >= 0:
		s = s.substr(0, at)
	if s.ends_with("_plus"):
		s = s.substr(0, s.length() - 5)
	return StringName(s)


## The story line on [param card], or "".
static func card_flavour(card: CardDefinition) -> String:
	if card == null:
		return ""
	return CARD_FLAVOUR.get(base_card_id(card.id), "")
