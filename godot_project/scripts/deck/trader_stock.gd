class_name TraderStock
extends RefCounted
## What a travelling trader on the mountain sells for Supplies (see
## "Traders" in DESIGN_DECISIONS.md): six cards, two of each kind
## (techniques, equipment, active cards) where the pool allows, one of them
## on sale, and a hot meal. Cards you already have can be on offer: buying
## one merges it into the "+" version or keeps both (Card upgrades). Seeded, so the same point always has the same
## stock. Each card can be bought once; the meal once per visit.
##
## PROPOSALS (placeholder numbers for balancing):
## - Card prices by rarity: common 50, uncommon 75, rare 110 Supplies.
## - One card per trader is on sale at 30, 40 or 50% off (rounded to 5).
## - Hot meal: 40 Supplies for +25 Grip and +40 Stamina (capped).
## - Rarity per card is drawn like a Strong reward (55/35/10).
## - Lighten your pack (Stage 3 of the builds plan, 24 Dec 2026): Prue takes
##   one card off you per visit, for 50 Supplies, +25 for each card already
##   removed this run. A thinner deck draws its best cards more often. The
##   climbing deck keeps at least a full hand (PlayerDeck.HAND_SIZE).
## - Sharpen a card (v0.2, 24 Dec 2026): Prue upgrades one card you own to
##   its "+" version (CardUpgrades), for 60 Supplies, once per visit. A
##   place to spend the Supplies that playtests ended runs with.

const CARD_PRICES := [50, 75, 110]
const PER_KIND := 2
const SALE_DISCOUNTS := [30, 40, 50]
const MEAL_PRICE := 40
const MEAL_GRIP := 25
const MEAL_STAMINA := 40
const REMOVE_PRICE := 50
const REMOVE_STEP := 25
const SHARPEN_PRICE := 60

var cards: Array[CardDefinition] = []
var sold: Array[bool] = []
## Which card is on sale (-1 = none) and its discount in percent.
var sale_index: int = -1
var sale_percent: int = 0
var meal_eaten: bool = false
## Prue took a card off you at this stall (one per visit).
var card_removed: bool = false
## Prue sharpened a card at this stall (one per visit).
var card_sharpened: bool = false


static func make(deck: PlayerDeck, pool: CardPool, seed: int) -> TraderStock:
	var t := TraderStock.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var weights: Array = RewardGenerator.RARITY_WEIGHTS[RewardOffer.Tier.STRONG]
	var candidates: Array[CardDefinition] = []
	for card in pool.cards:
		if card.category == CardDefinition.Category.RELIC:
			continue
		candidates.append(card)  # cards you have too: buy one to upgrade it
	# Two of each kind: techniques (0), active cards (1), equipment (2).
	for kind in [0, 2, 1]:
		for k in PER_KIND:
			var allowed := candidates.filter(func(c: CardDefinition) -> bool:
				return RewardGenerator._kind(c) == kind and not t.cards.has(c))
			if allowed.is_empty():
				break
			var rarity := RewardGenerator._roll_rarity(rng, weights, allowed)
			var of_rarity := allowed.filter(func(c: CardDefinition) -> bool: return c.rarity == rarity)
			t.cards.append(of_rarity[rng.randi_range(0, of_rarity.size() - 1)])
	# Fill up from any kind when one ran out (a big deck owns most of it).
	while t.cards.size() < PER_KIND * 3:
		var rest := candidates.filter(func(c: CardDefinition) -> bool: return not t.cards.has(c))
		if rest.is_empty():
			break
		t.cards.append(rest[rng.randi_range(0, rest.size() - 1)])
	for c in t.cards:
		t.sold.append(false)
	if not t.cards.is_empty():
		t.sale_index = rng.randi_range(0, t.cards.size() - 1)
		t.sale_percent = SALE_DISCOUNTS[rng.randi_range(0, SALE_DISCOUNTS.size() - 1)]
	return t


## The full price of [param card] by rarity.
static func price_of(card: CardDefinition) -> int:
	return CARD_PRICES[clampi(card.rarity, 0, CARD_PRICES.size() - 1)]


## What card [param i] costs here, the sale included.
func price_at(i: int) -> int:
	var price := price_of(cards[i])
	if i == sale_index:
		price = maxi(roundi(price * (100 - sale_percent) / 500.0) * 5, 5)
	return price


func is_on_sale(i: int) -> bool:
	return i == sale_index


## Why card [param i] can't be bought now, or "" if it can.
func why_not_card(deck: PlayerDeck, i: int) -> String:
	if i < 0 or i >= cards.size():
		return "Nothing there."
	if sold[i]:
		return "Already bought."
	var price := price_at(i)
	if deck.supplies < price:
		return "Needs %d Supplies (you have %d)." % [price, deck.supplies]
	return ""


## Buys card [param i]: pays its price and adds it to the deck (build, hand
## or bench, like a reward). A card you already have merges into its "+"
## version when [param merge] is true, else you keep both. Returns "" or
## why it couldn't.
func buy_card(deck: PlayerDeck, i: int, merge: bool = false) -> String:
	var why := why_not_card(deck, i)
	if why != "":
		return why
	deck.add_supplies(-price_at(i))
	deck.gain_card(cards[i], merge)
	sold[i] = true
	return ""


## What lightening your pack costs here (it rises with each card removed).
static func remove_price(e: ExpeditionState) -> int:
	return REMOVE_PRICE + REMOVE_STEP * e.cards_removed


## Why Prue can't take a card now (before picking one), or "".
func why_not_remove(e: ExpeditionState) -> String:
	if card_removed:
		return "Prue takes one card a visit."
	var price := remove_price(e)
	if e.deck.supplies < price:
		return "Needs %d Supplies (you have %d)." % [price, e.deck.supplies]
	return ""


## Why [param card] can't go, or "".
func why_not_remove_card(e: ExpeditionState, card: CardDefinition) -> String:
	var why := why_not_remove(e)
	if why != "":
		return why
	if card == null or not e.deck.owns(card):
		return "That card isn't in your pack."
	if e.deck.actives.has(card) and e.deck.actives.size() <= PlayerDeck.HAND_SIZE:
		return "Your climbing deck needs at least %d cards." % PlayerDeck.HAND_SIZE
	return ""


## Removes [param card] from the run for its price. Returns "" or why not.
func remove_card(e: ExpeditionState, card: CardDefinition) -> String:
	var why := why_not_remove_card(e, card)
	if why != "":
		return why
	e.deck.add_supplies(-remove_price(e))
	e.deck.remove_card(card)
	e.cards_removed += 1
	card_removed = true
	e.changed.emit()
	return ""


## Why Prue can't sharpen a card now (before picking one), or "".
func why_not_sharpen(e: ExpeditionState) -> String:
	if card_sharpened:
		return "Prue sharpens one card a visit."
	if e.deck.supplies < SHARPEN_PRICE:
		return "Needs %d Supplies (you have %d)." % [SHARPEN_PRICE, e.deck.supplies]
	return ""


## Why [param card] can't be sharpened, or "".
func why_not_sharpen_card(e: ExpeditionState, card: CardDefinition) -> String:
	if card == null or not e.deck.owns(card):
		return "That card isn't in your pack."
	if card.is_plus:
		return "%s is already sharpened." % card.display_name
	if card.category == CardDefinition.Category.RELIC:
		return "Relics can't be sharpened."
	return why_not_sharpen(e)


## Upgrades [param card] to its "+" version where it sits, for
## SHARPEN_PRICE. Returns "" or why not.
func sharpen_card(e: ExpeditionState, card: CardDefinition) -> String:
	var why := why_not_sharpen_card(e, card)
	if why != "":
		return why
	if e.deck.upgrade_card(card) == null:
		return "Prue can't sharpen that one."
	e.deck.add_supplies(-SHARPEN_PRICE)
	card_sharpened = true
	e.cards_sharpened += 1
	e.changed.emit()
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
