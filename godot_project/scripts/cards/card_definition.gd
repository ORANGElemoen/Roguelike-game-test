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

## Which of the three equipment slots an EQUIPMENT card fills (decision 27).
## Saved in .tres files: never renumber.
enum EquipmentSlot {
	NONE = 0,
	HANDS = 1,
	FEET = 2,
	PACK = 3,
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
## Equipment only: Hands (gloves, chalk, ice axes), Feet (shoes, crampons,
## traction) or Pack (supplies, rope, emergency gear). One item per slot.
@export var equipment_slot: EquipmentSlot = EquipmentSlot.NONE
## Passive behaviour: reactions to events, resolved left to right.
@export var triggers: Array[CardTrigger] = []
## Mirror Move: this card has no triggers of its own and copies the card to
## its left in the passive row, firing in its own place (see CardManager).
## The "+" version copies the "+" version of that card.
@export var copies_left: bool = false

@export_group("Active play")
## Bit flags for where an ACTIVE card can be played (DecisionWindow.Kind).
@export_flags("Before climb", "Hazard", "Resting ledge") var play_windows: int = 0
@export var cost_momentum: int = 0
@export var cost_stamina: int = 0
## Grip paid to play it (the builds plan's Iron Grip and On the Edge cards).
## It can't take your last Grip: you need more than this to play it.
@export var cost_grip: int = 0
## What happens when the card is played, in order.
@export var play_effects: Array[CardEffect] = []
@export_group("")
## Free-text note on how this card should upgrade (upgrades are generated
## by CardUpgrades; see "Card upgrades" in DESIGN_DECISIONS.md).
@export_multiline var upgrade_notes: String = ""

## Set on cards made by CardUpgrades, never saved in .tres files:
## [member is_plus] for an upgraded "+" card, [member base_card] the card it
## was made from (the original for a "+" card, the source for a copy).
var is_plus: bool = false
var base_card: CardDefinition = null


## The id of the card this one is a copy or upgrade of (its own id for an
## original). Art, colours and "do you already have it" go by this.
func family_id() -> StringName:
	return CardUpgrades.family_id(id)


func is_active() -> bool:
	return category == Category.ACTIVE


func is_equipment() -> bool:
	return category == Category.EQUIPMENT


## Techniques: passive cards that are not equipment or relics.
func is_technique() -> bool:
	return category == Category.PASSIVE or category == Category.SPECIAL


func slot_name() -> String:
	return CardDefinition.equipment_slot_name(equipment_slot)


static func equipment_slot_name(slot: int) -> String:
	match slot:
		EquipmentSlot.HANDS:
			return "Hands"
		EquipmentSlot.FEET:
			return "Feet"
		EquipmentSlot.PACK:
			return "Pack"
	return ""


func rarity_name() -> String:
	var keys: Array = Rarity.keys()
	return String(keys[rarity]).capitalize()


func cost_text() -> String:
	var parts: PackedStringArray = []
	if cost_momentum > 0:
		parts.append("%d Momentum" % cost_momentum)
	if cost_stamina > 0:
		parts.append("%d Stamina" % cost_stamina)
	if cost_grip > 0:
		parts.append("%d Grip" % cost_grip)
	return "free" if parts.is_empty() else " + ".join(parts)


func category_name() -> String:
	var keys: Array = Category.keys()
	return String(keys[category]).capitalize()
