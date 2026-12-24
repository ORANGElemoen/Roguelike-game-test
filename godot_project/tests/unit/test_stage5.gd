extends "res://tests/test_case.gd"
## Stage 5, risk you choose (24 Dec 2026): rarity pity, a rare card for a
## technical climb's met target, and raising the stakes before a climb.


func _done(target: int = 0, got: int = 0) -> EncounterResult:
	var r := EncounterResult.new()
	r.completed = true
	r.score_gained = got
	r.target_points = target
	r.target_score = got
	r.target_met = got >= target
	return r


func _rares(offer: RewardOffer) -> int:
	var n := 0
	for c in offer.cards:
		if c.rarity == CardDefinition.Rarity.RARE:
			n += 1
	return n


func test_pity_grows_with_commons_and_resets_on_a_rare() -> void:
	var pool := CardPool.load_all()
	var common: Array[CardDefinition] = []
	var rare: CardDefinition = null
	for c in pool.cards:
		if c.rarity == CardDefinition.Rarity.COMMON and common.size() < 3:
			common.append(c)
		elif c.rarity == CardDefinition.Rarity.RARE and rare == null:
			rare = c
	var offer := RewardOffer.new()
	offer.cards = common
	assert_eq(RewardGenerator.next_pity(0, offer), 3 * RewardGenerator.PITY_STEP)
	assert_eq(RewardGenerator.next_pity(RewardGenerator.PITY_MAX - 1, offer), RewardGenerator.PITY_MAX, "capped")
	offer.cards = [common[0], rare] as Array[CardDefinition]
	assert_eq(RewardGenerator.next_pity(20, offer), 0, "a rare resets it")


func test_pity_makes_rares_more_likely() -> void:
	var pool := CardPool.load_all()
	var deck := PlayerDeck.from_preset(load(ExpeditionState.STARTER_DECK))
	var plain := 0
	var pitied := 0
	for seed in 200:
		plain += _rares(RewardGenerator.make_offer(deck, _done(500, 520), pool, seed))
		pitied += _rares(RewardGenerator.make_offer(deck, _done(500, 520), pool, seed, RewardGenerator.PITY_MAX))
	assert_true(pitied > plain + 20, "rares %d with pity, %d without" % [pitied, plain])


func test_a_technical_climb_offers_a_rare() -> void:
	var pool := CardPool.load_all()
	var deck := PlayerDeck.from_preset(load(ExpeditionState.STARTER_DECK))
	for seed in 50:
		var offer := RewardGenerator.make_offer(deck, _done(800, 810), pool, seed, 0, true)
		assert_eq(offer.tier, RewardOffer.Tier.OUTSTANDING)
		assert_true(_rares(offer) >= 1, "seed %d has a rare" % seed)


func test_raising_the_stakes_before_the_climb() -> void:
	var state := RunState.new()
	var r := EncounterRunner.new(state, load("res://resources/encounters/broken_ridge.tres"), CardManager.new(), [] as Array[CardDefinition])
	r.target_points = 700
	r.start()
	assert_true(r.has_open_window() and r.window.kind == DecisionWindow.Kind.BEFORE_CLIMB, "the climb opens on its first pause")
	assert_eq(r.why_not_raise_stakes(), "")
	assert_eq(r.raised_target(), 880, "700 x 1.25, to the nearest 10")
	assert_true(r.raise_stakes())
	assert_eq(r.target_points, 880)
	assert_true(r.why_not_raise_stakes().begins_with("The stakes are already"), "once")
	assert_true(r.fork().stakes_raised, "a fork keeps it")
	r.continue_climb()
	var result := r.run_to_end()
	assert_true(result.stakes_raised, "the result knows")


func test_the_stakes_need_a_target_and_not_a_major_challenge_or_the_guided_climb() -> void:
	var r := EncounterRunner.new(RunState.new(), load("res://resources/encounters/broken_ridge.tres"), CardManager.new(), [] as Array[CardDefinition])
	r.start()
	assert_true(r.why_not_raise_stakes().contains("no points target"))
	r.target_points = 500
	r.stakes_allowed = false
	assert_true(r.why_not_raise_stakes().contains("guided"))
	r.stakes_allowed = true
	r.continue_climb()
	while r.has_next_beat() and not r.has_open_window():
		r.step()
	if r.has_open_window():
		assert_true(r.why_not_raise_stakes().contains("before the first move"), "only before the climb")
