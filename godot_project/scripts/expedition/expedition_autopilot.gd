class_name ExpeditionAutopilot
extends RefCounted
## Plays whole expeditions without a screen, for balancing and tests.
##
## Policies: "careful" takes rest camps when low, plays Calculated Risk at a
## hazard when it can and the safer route otherwise. "passive" makes no
## choices at all inside a section. With [code]rewards[/code] on, it takes
## the first card it can after each completed section (otherwise Supplies).

enum Policy {
	CAREFUL = 0,
	PASSIVE = 1,
}


## Plays one expedition to its end. Returns the finished state.
static func play(config: ExpeditionConfig, seed: int, policy: Policy = Policy.CAREFUL, rewards: bool = false) -> ExpeditionState:
	var e := ExpeditionState.create(config, seed)
	var pool := CardPool.load_all() if rewards else null
	var guard := 0
	while e.status == ExpeditionState.Status.CLIMBING and guard < 200:
		guard += 1
		var options := e.reachable()
		if options.is_empty():
			break
		var node := e.enter(_choose(e, options).id)
		if node.is_climb():
			var result := climb(e, node, policy)
			if rewards and result.completed and e.status == ExpeditionState.Status.CLIMBING:
				take_first_reward(e, node, result, pool)
		else:
			e.use_camp(node)
	return e


## Climbs [param node]'s section with the policy and feeds the result back.
static func climb(e: ExpeditionState, node: MapNode, policy: Policy) -> EncounterResult:
	var state := e.make_run_state()
	var cards := CardManager.new()
	for c in e.deck.build_cards():
		cards.add_card(c)
	var runner := EncounterRunner.new(state, node.route, cards, e.deck.active_cards())
	runner.start()
	while not runner.is_finished():
		if runner.has_open_window() and policy == Policy.CAREFUL and runner.window.kind == DecisionWindow.Kind.HAZARD:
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
	return runner.result


## Takes the first offered card the deck accepts, else the Supplies.
static func take_first_reward(e: ExpeditionState, node: MapNode, result: EncounterResult, pool: CardPool) -> String:
	var offer := RewardGenerator.make_offer(e.deck, result, pool, hash([e.seed, node.id]))
	if not offer.cards.is_empty():
		RewardGenerator.apply_choice(e.deck, offer, offer.cards[0])
		return offer.cards[0].display_name
	RewardGenerator.apply_choice(e.deck, offer, null)
	return "Supplies"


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
		s += float(n.id % 7) * 0.01  # stable tie-break
		if s > best_score:
			best_score = s
			best = n
	return best
