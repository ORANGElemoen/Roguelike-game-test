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
@export var triggers: Array[CardTrigger] = []
## Free-text note until upgrades are designed (open question).
@export_multiline var upgrade_notes: String = ""


func category_name() -> String:
	var keys: Array = Category.keys()
	return String(keys[category]).capitalize()
