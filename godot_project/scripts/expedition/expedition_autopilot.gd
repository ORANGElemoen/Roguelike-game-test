class_name ExpeditionAutopilot
extends RefCounted
## Plays whole expeditions without a screen, for balancing and tests.
##
## Policies:
## - "careful" takes rest camps when low, plays Calculated Risk at a hazard
##   when it can and the safer route otherwise. It never misjudges a hazard,
##   so it is the best case, not a typical player.
## - "sloppy" plays like careful but answers one hazard in four by just
##   climbing on (a stand-in for a person who sometimes misreads a window).
## - "passive" makes no choices at all inside a section.
##
## Rewards ([enum RewardPick]): take the first card the deck accepts, a
## random one, or none (always the Supplies).

enum Policy {
	CAREFUL = 0,
	PASSIVE = 1,
	SLOPPY = 2,
}

enum RewardPick {
	NONE = 0,
	FIRST = 1,
	RANDOM = 2,
}

## Share of hazards the sloppy policy climbs straight into.
const SLOPPY_MISS_RATE := 0.25


## Plays one expedition to its end. Returns the finished state.
## [param rewards] true takes the first card after each completed section.
static func play(config: ExpeditionConfig, seed: int, policy: Policy = Policy.CAREFUL, rewards: bool = false) -> ExpeditionState:
	return play_with(config, seed, policy, RewardPick.FIRST if rewards else RewardPick.NONE)


## Plays one expedition with a policy and a way of picking rewards.
static func play_with(config: ExpeditionConfig, seed: int, policy: Policy, pick: RewardPick) -> ExpeditionState:
	var e := ExpeditionState.create(config, seed)
	var pool := CardPool.load_all() if pick != RewardPick.NONE else null
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "autopilot"])
	var guard := 0
	while e.status == ExpeditionState.Status.CLIMBING and guard < 200:
		guard += 1
		var options := e.reachable()
		if options.is_empty():
			break
		var node := e.enter(_choose(e, options).id)
		if node.is_climb():
			var result := climb(e, node, policy, rng)
			if pick != RewardPick.NONE and result.completed and e.status == ExpeditionState.Status.CLIMBING:
				if pick == RewardPick.FIRST:
					take_first_reward(e, node, result, pool)
				else:
					take_random_reward(e, node, result, pool, rng)
		elif node.kind == MapNode.Kind.SHOP:
			if pool == null:
				pool = CardPool.load_all()
			shop(e, e.trader_stock(node, pool))
		else:
			e.use_camp(node)
	return e


## Climbs [param node]'s section with the policy and feeds the result back.
static func climb(e: ExpeditionState, node: MapNode, policy: Policy, rng: RandomNumberGenerator = null) -> EncounterResult:
	var state := e.make_run_state()
	var cards := CardManager.new()
	for c in e.deck.build_cards():
		cards.add_card(c)
	var runner := EncounterRunner.new(state, node.route, cards, e.deck.active_cards())
	runner.target_points = node.target_points
	runner.target_slip_grip = node.slip_grip
	runner.start()
	while not runner.is_finished():
		if runner.has_open_window() and policy != Policy.PASSIVE and runner.window.kind == DecisionWindow.Kind.HAZARD:
			var miss := policy == Policy.SLOPPY and rng != null and rng.randf() < SLOPPY_MISS_RATE
			if not miss:
				var played := false
				for card in runner.active_cards:
					if card.id == &"calculated_risk" and runner.why_not_playable(card) == "":
						runner.play_active(card)
						played = true
				if not played:
					runner.take_safer_route()
		runner.continue_climb()
		if runner.has_next_beat():
			runner.step()
	e.finish_section(node, runner.result, state)
	if runner.result.target_points > 0:
		e.targets_tried += 1
		if not runner.result.target_met:
			e.targets_missed += 1
	return runner.result


## Takes the first offered card the deck accepts, else the Supplies.
static func take_first_reward(e: ExpeditionState, node: MapNode, result: EncounterResult, pool: CardPool) -> String:
	var offer := RewardGenerator.make_offer(e.deck, result, pool, hash([e.seed, node.id]))
	if not offer.cards.is_empty():
		RewardGenerator.apply_choice(e.deck, offer, offer.cards[0])
		return offer.cards[0].display_name
	RewardGenerator.apply_choice(e.deck, offer, null)
	return "Supplies"


## Takes one of the offered cards at random, or the Supplies (as one more
## option), like a player who doesn't know the cards yet.
static func take_random_reward(e: ExpeditionState, node: MapNode, result: EncounterResult, pool: CardPool, rng: RandomNumberGenerator) -> String:
	var offer := RewardGenerator.make_offer(e.deck, result, pool, hash([e.seed, node.id]))
	var i := rng.randi_range(0, offer.cards.size())
	if i < offer.cards.size():
		RewardGenerator.apply_choice(e.deck, offer, offer.cards[i])
		return offer.cards[i].display_name
	RewardGenerator.apply_choice(e.deck, offer, null)
	return "Supplies"


## At a trader: a hot meal when low, then the first card it can pay for.
static func shop(e: ExpeditionState, stock: TraderStock) -> String:
	var bought: PackedStringArray = []
	if (e.grip < 60 or e.stamina < 40) and stock.buy_meal(e) == "":
		bought.append("hot meal")
	var order: Array[int] = []
	if stock.sale_index >= 0:
		order.append(stock.sale_index)  # the sale first
	for i in stock.cards.size():
		if i != stock.sale_index:
			order.append(i)
	for i in order:
		if stock.buy_card(e.deck, i) == "":
			bought.append(stock.cards[i].display_name)
			break
	return ", ".join(bought) if not bought.is_empty() else "nothing"


static func _choose(e: ExpeditionState, options: Array[MapNode]) -> MapNode:
	var best: MapNode = options[0]
	var best_score := -INF
	var low := e.grip < 50 or e.stamina < 40
	for n in options:
		var s := 0.0
		match n.kind:
			MapNode.Kind.REST_CAMP:
				s = 10.0 if low else 1.0
			MapNode.Kind.SUPPLY_CACHE:
				s = 8.0 if low else 2.0
			MapNode.Kind.CLIMB:
				s = 3.0 if low else 6.0
			MapNode.Kind.TECHNICAL:
				s = 0.0 if low else 5.0
			MapNode.Kind.CRUX:
				s = 5.0
			MapNode.Kind.SHOP:
				s = 7.0 if e.deck.supplies >= TraderStock.CARD_PRICES[0] else 0.5
		s += float(n.id % 7) * 0.01  # stable tie-break
		if s > best_score:
			best_score = s
			best = n
	return best
