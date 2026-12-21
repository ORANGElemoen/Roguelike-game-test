@tool
class_name CardDefinition
extends Resource
## Data for one card, piece of equipment or relic. Behaviour comes from its
## [member triggers] (event + conditions + effects), not from code, so new
## cards are made in the Inspector by combining reusable effect resources.

## Saved in .tres files: never renumber.
enum Category {
	PASSIVE = 0,
	ACTIVE = 1,
	SPECIAL = 2,
	EQUIPMENT = 3,
	RELIC = 4,
}

## Saved in .tres files: never renumber.
enum Rarity {
	COMMON = 0,
	UNCOMMON = 1,
	RARE = 2,
}

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var category: Category = Category.PASSIVE
@export var rarity: Rarity = Rarity.COMMON
## Passive behaviour: reactions to events, resolved left to right.
@export var triggers: Array[CardTrigger] = []

@export_group("Active play")
## Bit flags for where an ACTIVE card can be played (DecisionWindow.Kind).
@export_flags("Before climb", "Hazard", "Resting ledge") var play_windows: int = 0
@export var cost_momentum: int = 0
@export var cost_stamina: int = 0
## What happens when the card is played, in order.
@export var play_effects: Array[CardEffect] = []
@export_group("")
## Free-text note until upgrades are designed (open question).
@export_multiline var upgrade_notes: String = ""


func is_active() -> bool:
	return category == Category.ACTIVE


func cost_text() -> String:
	var parts: PackedStringArray = []
	if cost_momentum > 0:
		parts.append("%d Momentum" % cost_momentum)
	if cost_stamina > 0:
		parts.append("%d Stamina" % cost_stamina)
	return "free" if parts.is_empty() else " + ".join(parts)


func category_name() -> String:
	var keys: Array = Category.keys()
	return String(keys[category]).capitalize()
