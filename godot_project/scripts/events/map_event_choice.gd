@tool
class_name MapEventChoice
extends Resource
## One answer to a map event: a label, what it costs or needs, and its
## outcome. With [member chance] below 1 it's a gamble: [member outcome] on
## success, [member fail_outcome] otherwise (rolled from the expedition's
## seed, so the same mountain always rolls the same way).

@export var label: String = ""
## Supplies the choice needs (and spends: put the cost in the outcome too).
@export var needs_supplies: int = 0
@export_range(0.0, 1.0) var chance: float = 1.0
@export var outcome: MapEventOutcome
## What happens when the gamble fails.
@export var fail_outcome: MapEventOutcome
## Shown after choosing. {gain}, {upgrade}, {lose} and {upgraded} become card names.
@export_multiline var result_text: String = ""
@export_multiline var fail_text: String = ""


func is_gamble() -> bool:
	return chance < 1.0


static func make(p_label: String, p_outcome: Dictionary, p_text: String, p_needs_supplies: int = 0) -> MapEventChoice:
	var c := MapEventChoice.new()
	c.label = p_label
	c.outcome = MapEventOutcome.make(p_outcome)
	c.result_text = p_text
	c.needs_supplies = p_needs_supplies
	return c


static func gamble(p_label: String, p_chance: float, win: Dictionary, win_text: String, lose: Dictionary, lose_text: String) -> MapEventChoice:
	var c := make(p_label, win, win_text)
	c.chance = p_chance
	c.fail_outcome = MapEventOutcome.make(lose)
	c.fail_text = lose_text
	return c
