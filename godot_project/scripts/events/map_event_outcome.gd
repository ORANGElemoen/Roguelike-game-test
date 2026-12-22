@tool
class_name MapEventOutcome
extends Resource
## What one result of a map event choice does (see "Map events" in
## DESIGN_DECISIONS.md). Every field is optional; zeros do nothing.
## Grip at an event never drops below 1: an event can hurt, but it can't
## make you fall (MapEventVisit applies this).

enum CardKind {
	ANY = 0,
	ACTIVE = 1,
	TECHNIQUE = 2,
	EQUIPMENT = 3,
}

@export var grip: int = 0
@export var stamina: int = 0
@export var supplies: int = 0
## Changes the maximum Grip for the rest of the expedition (Grip moves with it).
@export var max_grip: int = 0
@export var score: int = 0
## -1 = no card. 0 common, 1 uncommon, 2 rare: gain one card of that rarity,
## picked when the event opens so its name can be shown before choosing.
@export_range(-1, 2) var gain_card_rarity: int = -1
@export var gain_card_kind: CardKind = CardKind.ANY
## Upgrades one card in your loadout to its "+" version (techniques first).
@export var upgrade_card: bool = false
## Gives away one card from your climbing deck (picked when the event opens).
@export var lose_card: bool = false


func is_empty() -> bool:
	return grip == 0 and stamina == 0 and supplies == 0 and max_grip == 0 and score == 0 \
			and gain_card_rarity < 0 and not upgrade_card and not lose_card


static func make(fields: Dictionary) -> MapEventOutcome:
	var o := MapEventOutcome.new()
	for k in fields:
		o.set(k, fields[k])
	return o
