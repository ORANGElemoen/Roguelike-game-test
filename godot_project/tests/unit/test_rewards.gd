extends "res://tests/test_case.gd"
## Rewards after a section (decisions 17 and 31).

const STARTER := "res://resources/decks/starter_deck.tres"
const T := RewardOffer.Tier


func _result(score: int, completed: bool = true) -> EncounterResult:
	var r := EncounterResult.new()
	r.completed = completed
	r.score_gained = score
	return r


func _deck() -> PlayerDeck:
	return PlayerDeck.from_preset(load(STARTER))


func test_tiers_and_supplies_follow_the_score() -> void:
	assert_eq(RewardGenerator.tier_for_score(385), T.STEADY)
	assert_eq(RewardGenerator.tier_for_score(400), T.STRONG)
	assert_eq(RewardGenerator.tier_for_score(960), T.OUTSTANDING)
	assert_eq(RewardGenerator.supplies_for(385, T.STEADY), 15 + 15)
	assert_eq(RewardGenerator.supplies_for(960, T.OUTSTANDING), 15 + 38 + 25)


func test_offer_is_three_distinct_cards() -> void:
	var pool := CardPool.load_all()
	var deck := _deck()
	for seed in 40:
		var offer := RewardGenerator.make_offer(deck, _result(600), pool, seed)
		assert_eq(offer.cards.size(), 3, "seed %d" % seed)
		var ids := {}
		for c in offer.cards:
			assert_false(c.is_plus, "seed %d offered an upgraded card" % seed)
			assert_false(ids.has(c.id), "seed %d repeated %s" % [seed, c.id])
			ids[c.id] = true


func test_offer_mixes_kinds() -> void:
	var pool := CardPool.load_all()
	for seed in 40:
		var offer := RewardGenerator.make_offer(_deck(), _result(300), pool, seed)
		var kinds := {}
		for c in offer.cards:
			var k := RewardGenerator._kind(c)
			kinds[k] = int(kinds.get(k, 0)) + 1
		for k in kinds:
			assert_true(int(kinds[k]) <= int(RewardGenerator.MAX_PER_KIND[k]), "seed %d kind %d" % [seed, k])


func test_same_seed_same_offer() -> void:
	var pool := CardPool.load_all()
	var a := RewardGenerator.make_offer(_deck(), _result(700), pool, 1234)
	var b := RewardGenerator.make_offer(_deck(), _result(700), pool, 1234)
	assert_eq(a.describe(), b.describe())


func test_better_score_means_rarer_cards() -> void:
	var pool := CardPool.load_all()
	var low := 0
	var high := 0
	for seed in 200:
		for c in RewardGenerator.make_offer(_deck(), _result(100), pool, seed).cards:
			if c.rarity != CardDefinition.Rarity.COMMON:
				low += 1
		for c in RewardGenerator.make_offer(_deck(), _result(1000), pool, seed).cards:
			if c.rarity != CardDefinition.Rarity.COMMON:
				high += 1
	assert_true(high > low, "%d vs %d" % [high, low])


func test_outstanding_always_has_an_uncommon_or_rare() -> void:
	var pool := CardPool.load_all()
	for seed in 60:
		var offer := RewardGenerator.make_offer(_deck(), _result(900), pool, seed)
		assert_true(offer.cards.any(func(c: CardDefinition) -> bool: return c.rarity != CardDefinition.Rarity.COMMON), "seed %d" % seed)


func test_failed_section_offers_nothing() -> void:
	var offer := RewardGenerator.make_offer(_deck(), _result(500, false), CardPool.load_all(), 1)
	assert_true(offer.is_empty())


func test_owning_everything_still_offers_cards_to_upgrade() -> void:
	var pool := CardPool.load_all()
	var deck := PlayerDeck.new()
	for c in pool.cards:
		deck.owned.append(c)
	var offer := RewardGenerator.make_offer(deck, _result(500), pool, 7)
	assert_eq(offer.cards.size(), 3)
	for c in offer.cards:
		assert_true(deck.can_merge(c), "%s can merge into its + card" % c.id)
	assert_true(offer.supplies > 0)


func test_apply_choice() -> void:
	var pool := CardPool.load_all()
	var deck := _deck()
	var offer := RewardGenerator.make_offer(deck, _result(500), pool, 99)
	var card := offer.cards[0]
	var place := RewardGenerator.apply_choice(deck, offer, card)
	assert_true(deck.owns(card))
	assert_true(place != PlayerDeck.Place.NOT_OWNED)
	var supplies_before := deck.supplies
	RewardGenerator.apply_choice(deck, offer, null)
	assert_eq(deck.supplies, supplies_before + offer.supplies)
