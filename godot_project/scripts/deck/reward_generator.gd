class_name RewardGenerator
extends RefCounted
## Builds the reward after a section: three cards to choose from, or
## Supplies instead (decision 31). The section's score sets the reward tier,
## which improves the rarity odds and the Supplies (decision 17).
##
## Seeded, so the same seed, deck and result always give the same offer
## (tests, replays, and the map can pass its own run seed).
##
## PROPOSALS (placeholder numbers for balancing):
## - Tier from score gained: under 400 Steady, 400 to 799 Strong, 800+
##   Outstanding.
## - Rarity weights (common / uncommon / rare): Steady 70/25/5, Strong
##   55/35/10, Outstanding 40/40/20; Outstanding always shows at least one
##   uncommon or rare when the pool has one.
## - Never offers the same card twice. Cards you already have can come up:
##   take one to merge it into its "+" version or keep both (Card upgrades).
## - At most one technique, one piece of equipment and two active cards per
##   offer (when the pool allows), because you play more cards than sit in
##   the passive row (Orange's playtest, 21 Dec 2026).
## - Supplies: 15 + 1 per 25 points scored, +10 Strong, +25 Outstanding.
## - A failed section offers nothing (a fall ends the expedition).
## - Builds (Stage 3 of the builds plan, 24 Dec 2026): once you own a build's
##   key card, the first card of every offer comes from that build
##   (CardBuilds.leading), so a build you start is one you can grow.
## - An act's major challenge gives one tier better (Steady -> Strong ->
##   Outstanding), like a boss's loot.

const CARDS_OFFERED := 3
const STRONG_SCORE := 400
const OUTSTANDING_SCORE := 800
const RARITY_WEIGHTS := {
	RewardOffer.Tier.STEADY: [70, 25, 5],
	RewardOffer.Tier.STRONG: [55, 35, 10],
	RewardOffer.Tier.OUTSTANDING: [40, 40, 20],
}
const SUPPLIES_BASE := 15
const SUPPLIES_SCORE_STEP := 25
const SUPPLIES_TIER_BONUS := {
	RewardOffer.Tier.STEADY: 0,
	RewardOffer.Tier.STRONG: 10,
	RewardOffer.Tier.OUTSTANDING: 25,
}
## Rarity pity (Stage 5, 24 Dec 2026, from Slay the Spire's card rewards):
## every common card offered without a rare adds this much to the rare
## weight of the next offers (taken from the commons), up to PITY_MAX; an
## offer with a rare in it resets it (ExpeditionState.rare_pity).
const PITY_STEP := 2
const PITY_MAX := 30
## Most cards of each kind in one offer: technique, active, equipment
## (indexed by _kind()). Falls back to any card when the pool runs short.
const MAX_PER_KIND := [1, 2, 1]
## Kept for older code: the most of any one kind.
const MAX_SAME_KIND := 2


static func tier_for_score(score: int) -> RewardOffer.Tier:
	if score >= OUTSTANDING_SCORE:
		return RewardOffer.Tier.OUTSTANDING
	if score >= STRONG_SCORE:
		return RewardOffer.Tier.STRONG
	return RewardOffer.Tier.STEADY


## Points target rule: with a points target the tier comes from how well the
## section beat it (missed: Steady, met: Strong, beaten by a quarter or
## more: Outstanding). Without one, from the score as before.
const OUTSTANDING_TARGET_RATIO := 1.25


static func tier_for_result(result: EncounterResult) -> RewardOffer.Tier:
	var tier := _base_tier(result)
	# A major challenge is the act's boss: its reward is one tier better.
	if result.major_challenge and tier != RewardOffer.Tier.OUTSTANDING:
		tier = RewardOffer.Tier.OUTSTANDING if tier == RewardOffer.Tier.STRONG else RewardOffer.Tier.STRONG
	return tier


static func _base_tier(result: EncounterResult) -> RewardOffer.Tier:
	if result.target_points <= 0:
		return tier_for_score(result.score_gained)
	var ratio := result.target_ratio()
	if ratio >= OUTSTANDING_TARGET_RATIO:
		return RewardOffer.Tier.OUTSTANDING
	if ratio >= 1.0:
		return RewardOffer.Tier.STRONG
	return RewardOffer.Tier.STEADY


static func supplies_for(score: int, tier: RewardOffer.Tier) -> int:
	return SUPPLIES_BASE + maxi(score, 0) / SUPPLIES_SCORE_STEP + int(SUPPLIES_TIER_BONUS[tier])


## The offer for [param result], drawn from [param pool] minus what
## [param deck] already owns.
## [param pity]: the rare weight added by rarity pity. [param rare_pick]:
## a technical climb that met its target (Stage 5): the best tier and at
## least one rare card.
static func make_offer(deck: PlayerDeck, result: EncounterResult, pool: CardPool, seed: int, pity: int = 0, rare_pick: bool = false) -> RewardOffer:
	var offer := RewardOffer.new()
	if result == null or not result.completed:
		return offer
	offer.score_gained = result.score_gained
	offer.tier = RewardOffer.Tier.OUTSTANDING if rare_pick else tier_for_result(result)
	offer.supplies = supplies_for(result.score_gained, offer.tier)
	offer.cards = draw_cards(deck, pool, offer.tier, seed, CardBuilds.leading(deck), pity, rare_pick)
	return offer


## The rarity pity after [param offer] was shown, from [param pity] before.
static func next_pity(pity: int, offer: RewardOffer) -> int:
	if offer == null or offer.cards.is_empty():
		return pity
	var commons := 0
	for c in offer.cards:
		if c.rarity == CardDefinition.Rarity.RARE:
			return 0
		if c.rarity == CardDefinition.Rarity.COMMON:
			commons += 1
	return mini(pity + PITY_STEP * commons, PITY_MAX)


## [param lean]: a build (CardBuilds) the first card is drawn from, when the
## pool has one of its cards; &"" draws them all freely.
static func draw_cards(deck: PlayerDeck, pool: CardPool, tier: RewardOffer.Tier, seed: int, lean: StringName = &"", pity: int = 0, want_rare: bool = false) -> Array[CardDefinition]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var candidates: Array[CardDefinition] = []
	for card in pool.cards:
		if card.category == CardDefinition.Category.RELIC:
			continue  # relics come from their own rewards later
		candidates.append(card)
	var picked: Array[CardDefinition] = []
	var weights: Array = (RARITY_WEIGHTS[tier] as Array).duplicate()
	if pity > 0:
		var add := mini(pity, int(weights[0]))
		weights[0] = int(weights[0]) - add
		weights[2] = int(weights[2]) + add
	while picked.size() < CARDS_OFFERED:
		var allowed := candidates.filter(func(c: CardDefinition) -> bool:
			return not picked.has(c) and _kind_count(picked, c) < int(MAX_PER_KIND[_kind(c)]))
		if allowed.is_empty():
			allowed = candidates.filter(func(c: CardDefinition) -> bool: return not picked.has(c))
		if allowed.is_empty():
			break
		if picked.is_empty() and lean != &"":
			var of_build := allowed.filter(func(c: CardDefinition) -> bool: return CardBuilds.in_build(c, lean))
			if not of_build.is_empty():
				allowed = of_build
		var need_better := tier == RewardOffer.Tier.OUTSTANDING and picked.size() == CARDS_OFFERED - 1 \
				and picked.all(func(c: CardDefinition) -> bool: return c.rarity == CardDefinition.Rarity.COMMON)
		if need_better:
			var better := allowed.filter(func(c: CardDefinition) -> bool: return c.rarity != CardDefinition.Rarity.COMMON)
			if not better.is_empty():
				allowed = better
		if want_rare and picked.size() == CARDS_OFFERED - 1 \
				and not picked.any(func(c: CardDefinition) -> bool: return c.rarity == CardDefinition.Rarity.RARE):
			var rares := allowed.filter(func(c: CardDefinition) -> bool: return c.rarity == CardDefinition.Rarity.RARE)
			if not rares.is_empty():
				allowed = rares
		var rarity := _roll_rarity(rng, weights, allowed)
		var of_rarity := allowed.filter(func(c: CardDefinition) -> bool: return c.rarity == rarity)
		picked.append(of_rarity[rng.randi_range(0, of_rarity.size() - 1)])
	return picked


## Rolls a rarity, re-weighted to the rarities [param allowed] actually has.
static func _roll_rarity(rng: RandomNumberGenerator, weights: Array, allowed: Array) -> int:
	var present := [false, false, false]
	for c in allowed:
		present[c.rarity] = true
	var total := 0
	for r in 3:
		if present[r]:
			total += int(weights[r])
	if total <= 0:
		return allowed[0].rarity
	var roll := rng.randi_range(1, total)
	for r in 3:
		if not present[r]:
			continue
		roll -= int(weights[r])
		if roll <= 0:
			return r
	return allowed[0].rarity


static func _kind(card: CardDefinition) -> int:
	if card.is_active():
		return 1
	if card.is_equipment():
		return 2
	return 0


static func _kind_count(list: Array[CardDefinition], card: CardDefinition) -> int:
	var k := _kind(card)
	var n := 0
	for c in list:
		if _kind(c) == k:
			n += 1
	return n


## Applies the player's pick. [param card] null = take the Supplies.
## [param merge]: a card you already have merges into its "+" version
## (otherwise you keep both). Returns where the card went
## (PlayerDeck.Place), or NOT_OWNED for Supplies.
static func apply_choice(deck: PlayerDeck, offer: RewardOffer, card: CardDefinition, merge: bool = false) -> PlayerDeck.Place:
	if card == null:
		deck.add_supplies(offer.supplies)
		return PlayerDeck.Place.NOT_OWNED
	assert(offer.cards.has(card), "Card isn't part of this offer")
	return deck.place_of(deck.gain_card(card, merge))
