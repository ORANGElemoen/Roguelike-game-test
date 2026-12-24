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
	## Takes the card that fits best and swaps it into the build over a
	## weaker card (rarity), like a player who reads the offer.
	BEST = 3,
	RANDOM = 2,
}

## Share of hazards the sloppy policy climbs straight into.
const SLOPPY_MISS_RATE := 0.25


## Plays one expedition to its end. Returns the finished state.
## [param rewards] true takes the first card after each completed section.
static func play(config: ExpeditionConfig, seed: int, policy: Policy = Policy.CAREFUL, rewards: bool = false) -> ExpeditionState:
	return play_with(config, seed, policy, RewardPick.FIRST if rewards else RewardPick.NONE)


## Plays one expedition with a policy and a way of picking rewards.
## [param grade] and [param kit] set up the run as the run setup screen would.
static func play_with(config: ExpeditionConfig, seed: int, policy: Policy, pick: RewardPick, grade: int = 0, kit: StringName = &"starter") -> ExpeditionState:
	return play_from(RunSetup.make(config, seed, grade, kit), policy, pick)


## Plays expedition [param e] (already set up, e.g. a Daily Climb or a
## challenge route from SpecialRuns) to its end. [param pool]: the cards
## rewards and traders offer (null = every card).
static func play_from(e: ExpeditionState, policy: Policy, pick: RewardPick, p_pool: CardPool = null, rng_seed: int = -1) -> ExpeditionState:
	var seed := e.seed
	var pool := p_pool
	if pool == null and pick != RewardPick.NONE:
		pool = CardPool.load_all()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "autopilot"]) if rng_seed < 0 else hash([rng_seed, "autopilot"])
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
				elif pick == RewardPick.BEST:
					take_best_reward(e, node, result, pool)
				else:
					take_random_reward(e, node, result, pool, rng)
		elif node.kind == MapNode.Kind.SHOP:
			if pool == null:
				pool = p_pool if p_pool != null else CardPool.load_all()
			shop(e, e.trader_stock(node, pool))
			if pick == RewardPick.BEST:
				_upgrade_build(e.deck)
		elif node.kind == MapNode.Kind.EVENT:
			if pool == null:
				pool = p_pool if p_pool != null else CardPool.load_all()
			event(e, e.event_visit(node, pool), policy == Policy.PASSIVE)
			if pick == RewardPick.BEST:
				_upgrade_build(e.deck)
		else:
			e.use_camp(node)
	return e


## Climbs [param node]'s section with the policy and feeds the result back.
static func climb(e: ExpeditionState, node: MapNode, policy: Policy, rng: RandomNumberGenerator = null) -> EncounterResult:
	var state := e.make_run_state()
	var cards := CardManager.new()
	for c in e.deck.build_cards():
		cards.add_card(c)
	var runner := EncounterRunner.new(state, node.route, cards, e.deck.draw_hand(hand_seed(e, node)))
	runner.target_points = node.target_points
	runner.target_slip_grip = node.slip_grip
	runner.start()
	while not runner.is_finished():
		if runner.has_open_window() and policy != Policy.PASSIVE:
			if runner.window.kind == DecisionWindow.Kind.HAZARD:
				var miss := policy == Policy.SLOPPY and rng != null and rng.randf() < SLOPPY_MISS_RATE
				if not miss:
					# Any card in hand that cancels the hazard (Calculated Risk,
					# Brace, Read the Rock), else the safer route.
					var warded := false
					for card in runner.active_cards:
						if not warded and _cancels_hazard(card) and runner.why_not_playable(card) == "":
							runner.play_active(card)
							warded = true
					if warded:
						_play_recovery(runner, DecisionWindow.MAX_PLAYS)
					else:
						# Keep one play free: the safer route ends the window.
						_play_recovery(runner, DecisionWindow.MAX_PLAYS - 1)
						runner.take_safer_route()
				else:
					_play_recovery(runner, DecisionWindow.MAX_PLAYS)
			else:
				_play_recovery(runner, DecisionWindow.MAX_PLAYS)
		runner.continue_climb()
		if runner.has_next_beat():
			runner.step()
	e.finish_section(node, runner.result, state)
	if runner.result.target_points > 0:
		e.targets_tried += 1
		if not runner.result.target_met:
			e.targets_missed += 1
	return runner.result


## The seed that deals [param node]'s hand, shared by the game and the
## autopilot so both deal the same cards.
static func hand_seed(e: ExpeditionState, node: MapNode) -> int:
	return absi(hash([e.seed, node.id, "hand"]))


## Plays Grip and Stamina cards from the hand when they wouldn't be wasted
## (the resource is low enough to take the whole amount), up to
## [param max_plays] plays in this window. Keeps 10 Momentum back for a
## hazard card while one is still in the hand.
static func _play_recovery(runner: EncounterRunner, max_plays: int) -> void:
	var s := runner.state
	for card in runner.active_cards:
		if runner.window == null or runner.window.plays >= max_plays or runner.window.acted:
			return
		if runner.why_not_playable(card) != "" or _cancels_hazard(card):
			continue
		var grip := 0
		var stamina := 0
		for effect in card.play_effects:
			if effect is ChangeGripEffect:
				grip += effect.amount
			elif effect is ChangeStaminaEffect:
				stamina += effect.amount
			elif effect is SpendMomentumEffect and effect.into == SpendMomentumEffect.Into.GRIP:
				grip += roundi(s.momentum / maxi(effect.step, 1) * effect.amount)
			elif effect is PaceNextMovesEffect:
				stamina += effect.amount * effect.moves
		var useful := (grip > 0 and s.grip <= s.max_grip - grip) or (stamina > 0 and s.stamina <= s.max_stamina - stamina and s.stamina < 50)
		if not useful:
			continue
		if card.cost_momentum > 0 and s.momentum - card.cost_momentum < 10 and _ward_left(runner):
			continue
		if _spends_all_momentum(card) and (_ward_left(runner) or grip < 10):
			continue
		runner.play_active(card)


static func _spends_all_momentum(card: CardDefinition) -> bool:
	for effect in card.play_effects:
		if effect is SpendMomentumEffect:
			return true
	return false


static func _ward_left(runner: EncounterRunner) -> bool:
	for card in runner.active_cards:
		if _cancels_hazard(card) and not runner.is_active_used(card):
			return true
	return false


static func _cancels_hazard(card: CardDefinition) -> bool:
	for effect in card.play_effects:
		if effect is AddHazardWardEffect:
			return true
	return false


## Takes the rarest offered card (techniques and equipment first), then
## swaps it into the build over a weaker card.
static func take_best_reward(e: ExpeditionState, node: MapNode, result: EncounterResult, pool: CardPool) -> String:
	var offer := RewardGenerator.make_offer(e.deck, result, pool, hash([e.seed, node.id]))
	if offer.cards.is_empty():
		RewardGenerator.apply_choice(e.deck, offer, null)
		return "Supplies"
	var best: CardDefinition = offer.cards[0]
	for c in offer.cards:
		if _card_rank(e.deck, c) > _card_rank(e.deck, best):
			best = c
	RewardGenerator.apply_choice(e.deck, offer, best, true)
	_upgrade_build(e.deck)
	return best.display_name


## Rarer first, techniques and equipment over active cards; a card that
## upgrades one already in the loadout beats a new one of the same rarity.
static func _card_rank(deck: PlayerDeck, c: CardDefinition) -> int:
	var rank := c.rarity * 10 + (2 if not c.is_active() else 0)
	var target := deck.merge_target(c)
	if target != null and deck.place_of(target) != PlayerDeck.Place.BENCH:
		rank += 5
	elif deck.owns_family(c):
		rank -= 5  # only a second copy
	return rank


## How strong a card is for swapping into the build: rarity, then "+".
static func _power(c: CardDefinition) -> int:
	return c.rarity * 2 + (1 if c.is_plus else 0)


## Moves better cards from the bench into the build: a technique over the
## lowest-rarity technique, equipment over a lower-rarity item in its slot.
static func _upgrade_build(deck: PlayerDeck) -> void:
	for card in deck.bench():
		if card.is_active():
			continue
		if deck.take(card) == "":
			continue
		var worst: CardDefinition = null
		for b in deck.build:
			var same_kind := (b.is_equipment() and card.is_equipment() and b.equipment_slot == card.equipment_slot) or (not b.is_equipment() and not card.is_equipment())
			if same_kind and _power(b) < _power(card) and (worst == null or _power(b) < _power(worst)):
				worst = b
		if worst != null:
			deck.bench_card(worst)
			deck.take(card)


## Takes the first offered card the deck accepts, else the Supplies.
static func take_first_reward(e: ExpeditionState, node: MapNode, result: EncounterResult, pool: CardPool) -> String:
	var offer := RewardGenerator.make_offer(e.deck, result, pool, hash([e.seed, node.id]))
	if not offer.cards.is_empty():
		# The first card that would go straight into the loadout, else the first.
		var pick := offer.cards[0]
		for c in offer.cards:
			if not e.deck.add_preview(c).contains("bench"):
				pick = c
				break
		RewardGenerator.apply_choice(e.deck, offer, pick, true)
		return pick.display_name
	RewardGenerator.apply_choice(e.deck, offer, null)
	return "Supplies"


## Takes one of the offered cards at random, or the Supplies (as one more
## option), like a player who doesn't know the cards yet.
static func take_random_reward(e: ExpeditionState, node: MapNode, result: EncounterResult, pool: CardPool, rng: RandomNumberGenerator) -> String:
	var offer := RewardGenerator.make_offer(e.deck, result, pool, hash([e.seed, node.id]))
	var i := rng.randi_range(0, offer.cards.size())
	if i < offer.cards.size():
		RewardGenerator.apply_choice(e.deck, offer, offer.cards[i], true)
		return offer.cards[i].display_name
	RewardGenerator.apply_choice(e.deck, offer, null)
	return "Supplies"


## At a trader: a hot meal when low, then the first card it can pay for,
## then a sharpened card when 60 Supplies are left (TraderStock.SHARPEN_PRICE).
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
		if stock.buy_card(e.deck, i, true) == "":
			bought.append(stock.cards[i].display_name)
			break
	# Supplies to spare: have Prue sharpen the best card in the loadout.
	var sharp := best_to_sharpen(e, stock)
	if sharp != null and stock.sharpen_card(e, sharp) == "":
		bought.append("sharpened %s" % sharp.display_name)
	return ", ".join(bought) if not bought.is_empty() else "nothing"


## The loadout card most worth sharpening (rarest, the passive row before
## the climbing deck), or null when Prue can't sharpen one now.
static func best_to_sharpen(e: ExpeditionState, stock: TraderStock) -> CardDefinition:
	if stock.why_not_sharpen(e) != "":
		return null
	var best: CardDefinition = null
	var best_rank := -1
	var loadout: Array[CardDefinition] = []
	loadout.append_array(e.deck.build)
	loadout.append_array(e.deck.actives)
	for c in loadout:
		if stock.why_not_sharpen_card(e, c) != "":
			continue
		var rank := c.rarity * 10 + (2 if not c.is_active() else 0)
		if rank > best_rank:
			best = c
			best_rank = rank
	return best


## At a map event: the choice worth most right now (a gamble counts both
## sides by their chance). [param walk_on] takes the last choice instead,
## usually the one that changes least (the passive policy).
static func event(e: ExpeditionState, visit: MapEventVisit, walk_on: bool = false) -> String:
	if visit.event == null:
		return "no event"
	var best := -1
	var best_value := -INF
	for i in visit.choice_count():
		if visit.why_not(i, e) != "":
			continue
		var c: MapEventChoice = visit.event.choices[i]
		var v := event_value(e, visit, c.outcome, visit.gains[i])
		if c.is_gamble():
			v = c.chance * v + (1.0 - c.chance) * event_value(e, visit, c.fail_outcome, visit.fail_gains[i])
		if walk_on:
			v = float(i)
		if v > best_value:
			best_value = v
			best = i
	if best < 0:
		return "nothing it could take"
	var out := visit.choose(best, e)
	return "%s: %s (%s)" % [visit.event.title, visit.event.choices[best].label, ", ".join(out.get("changes", PackedStringArray())) if not out.is_empty() else "-"]


## How much an event outcome is worth to the autopilot: Grip most (more
## when low), then cards, Stamina, Supplies and points.
static func event_value(e: ExpeditionState, visit: MapEventVisit, o: MapEventOutcome, gain: CardDefinition) -> float:
	if o == null:
		return 0.0
	var v := 0.0
	var grip_w := 1.6 if e.grip < 50 else 0.9
	var grip_d := clampi(o.grip, 1 - e.grip, e.max_grip + o.max_grip - e.grip)
	v += grip_w * grip_d
	v += 2.0 * o.max_grip
	var stam_d := clampi(o.stamina, -e.stamina, e.max_stamina - e.stamina)
	v += (0.8 if e.stamina < 40 else 0.45) * stam_d
	if o.stamina < 0 and e.stamina + o.stamina < 0:
		v -= 0.8 * float(-(e.stamina + o.stamina))  # Stamina it doesn't have
	v += 0.35 * o.supplies
	v += 0.01 * o.score
	if gain != null:
		v += [15.0, 25.0, 40.0][gain.rarity]
	if o.upgrade_card and visit.upgrade_target != null:
		v += 25.0
	if o.lose_card and visit.lose_target != null:
		v -= [12.0, 20.0, 32.0][visit.lose_target.rarity]
	return v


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
			MapNode.Kind.EVENT:
				s = 4.0 if low else 5.5
		s += float(n.id % 7) * 0.01  # stable tie-break
		if s > best_score:
			best_score = s
			best = n
	return best
