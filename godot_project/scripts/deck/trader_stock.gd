class_name TraderStock
extends RefCounted
## What a trader on the mountain sells for Supplies (see "Traders" in DESIGN_DECISIONS.md): three
## cards and a hot meal. Seeded, so the same point always has the same
## stock. Each card can be bought once; the meal once per visit.
##
## PROPOSALS (placeholder numbers for balancing):
## - Card prices by rarity: common 50, uncommon 75, rare 110 Supplies.
## - Hot meal: 40 Supplies for +25 Grip and +40 Stamina (capped).
## - Stock is drawn like a Strong reward (rarity 55/35/10).

const CARD_PRICES := [50, 75, 110]
const MEAL_PRICE := 40
const MEAL_GRIP := 25
const MEAL_STAMINA := 40

var cards: Array[CardDefinition] = []
var sold: Array[bool] = []
var meal_eaten: bool = false


static func make(deck: PlayerDeck, pool: CardPool, seed: int) -> TraderStock:
	var t := TraderStock.new()
	t.cards = RewardGenerator.draw_cards(deck, pool, RewardOffer.Tier.STRONG, seed)
	for c in t.cards:
		t.sold.append(false)
	return t


static func price_of(card: CardDefinition) -> int:
	return CARD_PRICES[clampi(card.rarity, 0, CARD_PRICES.size() - 1)]


## Why card [param i] can't be bought now, or "" if it can.
func why_not_card(deck: PlayerDeck, i: int) -> String:
	if i < 0 or i >= cards.size():
		return "Nothing there."
	if sold[i]:
		return "Already bought."
	var price := price_of(cards[i])
	if deck.supplies < price:
		return "Needs %d Supplies (you have %d)." % [price, deck.supplies]
	return ""


## Buys card [param i]: pays its price and adds it to the deck (build, hand
## or bench, like a reward). Returns "" or why it couldn't.
func buy_card(deck: PlayerDeck, i: int) -> String:
	var why := why_not_card(deck, i)
	if why != "":
		return why
	deck.add_supplies(-price_of(cards[i]))
	deck.add_card(cards[i])
	sold[i] = true
	return ""


func why_not_meal(e: ExpeditionState) -> String:
	if meal_eaten:
		return "You've already eaten."
	if e.deck.supplies < MEAL_PRICE:
		return "Needs %d Supplies (you have %d)." % [MEAL_PRICE, e.deck.supplies]
	if e.grip >= e.max_grip and e.stamina >= e.max_stamina:
		return "You're already full of Grip and Stamina."
	return ""


## Buys the hot meal. Returns "" or why it couldn't.
func buy_meal(e: ExpeditionState) -> String:
	var why := why_not_meal(e)
	if why != "":
		return why
	e.deck.add_supplies(-MEAL_PRICE)
	e.grip = mini(e.grip + MEAL_GRIP, e.max_grip)
	e.stamina = mini(e.stamina + MEAL_STAMINA, e.max_stamina)
	meal_eaten = true
	e.changed.emit()
	return ""
