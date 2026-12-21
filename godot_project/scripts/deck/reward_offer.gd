class_name RewardOffer
extends RefCounted
## What the player is offered after a section (decision 31): pick one of
## up to three cards, or take Supplies instead.

## Reward quality from the section's score (decision 17).
enum Tier {
	STEADY = 0,
	STRONG = 1,
	OUTSTANDING = 2,
}

var cards: Array[CardDefinition] = []
var supplies: int = 0
var tier: Tier = Tier.STEADY
var score_gained: int = 0


func tier_name() -> String:
	return RewardOffer.name_of_tier(tier)


static func name_of_tier(t: int) -> String:
	match t:
		Tier.STRONG:
			return "Strong climb"
		Tier.OUTSTANDING:
			return "Outstanding climb"
	return "Steady climb"


## Nothing to offer (a failed section, or an empty pool and no Supplies).
func is_empty() -> bool:
	return cards.is_empty() and supplies <= 0


func describe() -> String:
	var names: PackedStringArray = []
	for card in cards:
		names.append("%s (%s)" % [card.display_name, card.rarity_name()])
	return "%s, score %d: %s, or %d Supplies" % [tier_name(), score_gained, ", ".join(names) if not names.is_empty() else "no cards", supplies]
