class_name ExpeditionState
extends RefCounted
## One expedition up the mountain: the map, where the climber is, the
## resources that carry over between sections, the score and the build.
##
## Carry-over rules (design decisions 11, 14, 19): Grip and Stamina carry
## from section to section; Momentum, the score multiplier and the combo
## chain start fresh in every section. The score is the expedition's total.
## A fall ends the expedition (decision 6). Completing the last act's
## major challenge reaches the summit and wins (decision 35).

signal changed

enum Status {
	CLIMBING = 0,
	WON = 1,
	LOST = 2,
}

var config: ExpeditionConfig
var map: MountainMap
var seed: int = 0
var status: Status = Status.CLIMBING
## The route point the climber is on (-1 = base camp, below Act I).
var current_id: int = -1
## The route point whose climb has started but not finished (-1: none).
## Not saved: a save is only ever made on the map, between climbs.
var climbing_id: int = -1
var visited: Array[int] = []
var max_grip: int = 100
var max_stamina: int = 100
var grip: int = 100
var stamina: int = 100
var score: int = 0
var sections_climbed: int = 0
## The player's cards: build order, hand, bench and Supplies (PlayerDeck).
## Rewards and the deck editor change it between sections.
var deck: PlayerDeck
## Stamina the last walk between route points restored (for the map's feedback).
var last_trail_stamina: int = 0
## Grip the last walk gave back in a v0.3 run (Long Light).
var last_trail_grip: int = 0
## What the camp after the last major challenge restored ({} if none).
var last_act_camp: Dictionary = {}
## How the expedition ended (for the end screen).
var end_reason: String = ""
## Sections climbed with a points target, and how many missed it (stats).
var targets_tried: int = 0
var targets_missed: int = 0
## The streak (Stage 2 of the builds plan, Orange's pick, 24 Dec 2026):
## clean sections in a row (topped out, target met, no slip). The next
## section's multiplier starts at STREAK_FACTOR to the power of the streak,
## so a good run's numbers keep climbing. A slip or a missed target ends it.
var streak: int = 0
## Longest streak this expedition (stats).
var best_streak: int = 0
## The streak before the last section ended it (0 if the last section kept
## it going), for the result and the map's toast.
var streak_lost: int = 0
## PROPOSAL: each clean section multiplies the next one's starting
## multiplier by this.
const STREAK_FACTOR := 1.2
## The streak's multiplier stops growing after this many clean climbs
## (x2.07). Orange's yes, 24 Dec 2026: the v0.2 playtest found runs
## reaching Act III at about x3, which made Act III easier than Act II.
const STREAK_CAP := 4
## Map events met on this expedition (stats).
var events_seen: int = 0
## Cards Prue took off you this run (the next one costs more).
var cards_removed: int = 0
## Cards Prue sharpened this run (Stage 7: Mags's guidebook counts them).
var cards_sharpened: int = 0
## Fingertips (Stage 4 of the fun plan, Orange's pick, 24 Dec 2026): the
## first time Grip runs out in a run, the climber hangs on instead of
## falling, back on the mountain with FINGERTIPS_GRIP Grip. The climb
## still counts as failed (no reward, the streak ends), and a major
## challenge must be climbed again. Study: comebacks from low Grip went
## from 15% to 52% of runs and sudden falls from 24% to 7%.
var fingertips_used: bool = false
## True right after the last section was saved by Fingertips (for the map's
## toast and the climb's result panel; not saved).
var fingertips_just_now: bool = false
const FINGERTIPS_GRIP := 5
## One line per climb, oldest first, for the run-end screen's "why you
## fell" and the run log: {title, act, kind, grip_before, grip_after,
## hazard_grip, slip, grip_back, target, got, completed, fingertips}, and
## (Stage 7, for Mags's guidebook) technical, stakes and peak (the climb's
## highest multiplier).
var climb_log: Array = []
## Rarity pity (Stage 5): rare weight added to the next reward offers
## (RewardGenerator.next_pity). Saved with the run.
var rare_pity: int = 0
## Reward offers this run: {act, offered: [card ids], picked: id or ""}.
var offers: Array = []
## Each trader's stock by route point id, made on the first visit.
var _traders := {}
## The run's grade (DifficultyGrades: 0 = standard; config already has its
## rules) and starting kit (Unlocks.KITS). Saved with the run.
var grade: int = 0
var kit: StringName = &"starter"
## The name the player gave this run on the Saved runs screen ("" = "Run N").
var run_name: String = ""
## Stage 9 (SpecialRuns): "" for a run from Choose your climb, &"daily" for
## the Daily Climb, or a challenge route's id. Saved with the run, so its
## rules are rebuilt on load. daily_date: the Daily Climb's date
## ("YYYY-MM-DD"), so a run started before midnight counts for its own day.
var special: StringName = &""
var daily_date: String = ""
## The config before the grade's rules (null = config itself).
var base_config: ExpeditionConfig = null
## Each map event as met, by route point id (not saved: the run saves at the
## stop before, and the same seed makes the same visit again).
var _events := {}


const STARTER_DECK := "res://resources/decks/starter_deck.tres"

# ---- v0.3: the turn-based pitch (documentation/V0_3_PITCH.md) ----------------
## True when this run climbs turn-based pitches (v0.3). Runs saved before
## v0.3 keep the automatic climb.
var pitch_mode: bool = false
## The v0.3 deck: card keys ("id" or "id+" for an upgraded card).
var climb_deck: Array[String] = []
## Gear on the rack, left to right (PitchGear ids).
var gear: Array[StringName] = []
var pitches_topped: int = 0
## Every metre climbed this run (the tally), and the biggest single move.
var metres: float = 0.0
var best_move: float = 0.0
## Above the summit (v0.3 endless): after the summit you may climb on, one
## pitch after another, each harder, until you fall. The summit still counts;
## the metres above it add to the score. Ids of these pitches start here.
const ABOVE_BASE := 100000
## Each pitch above the summit hits this much harder than the one before,
## and is this much taller (balance step 12).
const ABOVE_DMG := 0.1
const ABOVE_HEIGHT := 0.04
## A camp every this many pitches above the summit, giving back this share
## of your most Grip.
const ABOVE_CAMP_EVERY := 4
const ABOVE_CAMP_HEAL := 0.3
const ABOVE_NAMES := ["The Juniper Ledge", "June's Traverse", "The Sent-Up Slab", "Kevin's Chimney", "The Tally Stone", "The Long Spine", "Biscuit's Gully", "The Quiet Arete", "Mags's Window", "The Last Mark"]
## Pitches topped above the summit, their metres, and whether the run ended
## with a fall up there.
var above: int = 0
var above_metres: float = 0.0
var above_fell: bool = false
## True from the rest at the summit register until the climb above ends, so a
## save made up there loads straight back above the summit.
var climbing_above: bool = false
## v0.3 Grip: smaller numbers than v0.2's 100.
const PITCH_MAX_GRIP := 60
## Rest camp heals this share of max Grip; a supply cache a little.
const PITCH_CAMP_HEAL := 0.3
const PITCH_CACHE_HEAL := 0.1
## The camp above each act's crux gives back this share of the Grip you're missing.
const PITCH_ACT_CAMP_SHARE := 0.75
## The build each kit's deck leans to (v0.3 starter decks).
const KIT_BUILDS := {&"starter": &"", &"alpinist": &"hum", &"big_wall": &"haul", &"traders_purse": &""}
const TRADERS_PURSE_SUPPLIES := 60
## v0.3 gear and cards the player hasn't opened yet (Unlocks.locked_gear,
## Unlocks.pitch_locked_cards): rewards and Prue don't offer them. Set by
## GameShell from the profile for the run it starts; empty (all open) in
## tests and the balance tools.
static var locked_gear: Array[StringName] = []
static var locked_cards: Array[StringName] = []


## A new expedition on the mountain for [param p_seed]. Without a deck it
## starts from the starter deck.
static func create(p_config: ExpeditionConfig, p_seed: int, p_deck: PlayerDeck = null) -> ExpeditionState:
	var e := ExpeditionState.new()
	e.config = p_config
	e.seed = p_seed
	e.map = MountainMapGenerator.generate(p_config, p_seed)
	e.max_grip = p_config.start_grip
	e.max_stamina = p_config.start_stamina
	e.grip = e.max_grip
	e.stamina = e.max_stamina
	e.deck = p_deck if p_deck != null else PlayerDeck.from_preset(load(STARTER_DECK))
	return e


## Switches a fresh run to the v0.3 climb: Grip 60, the kit's v0.3 deck.
func begin_pitch_run() -> void:
	pitch_mode = true
	var rules := pitch_rules()
	max_grip = PITCH_MAX_GRIP - int(rules.grip_loss) + int(rules.max_grip_add)
	if int(rules.max_grip_fixed) > 0:
		max_grip = int(rules.max_grip_fixed)
	grip = clampi(max_grip + int(rules.start_grip_add), 1, max_grip)
	climb_deck = PitchCardLibrary.starter_deck(KIT_BUILDS.get(kit, &""))
	if StringName(rules.gift) != &"":
		climb_deck.append(String(rules.gift))
	gear.clear()
	if kit == &"traders_purse" and deck != null:
		deck.supplies = maxi(deck.supplies, TRADERS_PURSE_SUPPLIES)


## The pitch at a map stop: its height by act and row, storm for a
## technical climb, the act's crux for a major challenge. Same seed, same
## pitch, so a reload or a retry plays it the same way.
## Before the first pitch above the summit: a rest by the summit register,
## like the camp above each crux. Returns the Grip it gave back.
func begin_above() -> int:
	climbing_above = true
	var g := int(round((max_grip - grip) * float(pitch_rules().act_camp)))
	grip += g
	last_act_camp = {"grip": g, "stamina": 0}
	return g


func is_above(node: MapNode) -> bool:
	return node != null and node.id >= ABOVE_BASE


## The [param n]th pitch above the summit (0 = the first): a storm pitch every
## third, a crux-hard one every fifth.
func above_node(n: int) -> MapNode:
	var node := MapNode.new()
	node.id = ABOVE_BASE + n
	node.act = maxi(0, map.act_count() - 1) if map != null else 2
	node.row = 3
	node.kind = MapNode.Kind.CRUX if (n + 1) % 5 == 0 else (MapNode.Kind.TECHNICAL if (n + 1) % 3 == 0 else MapNode.Kind.CLIMB)
	node.label = ABOVE_NAMES[n % ABOVE_NAMES.size()] + ("" if n < ABOVE_NAMES.size() else " %d" % (n / ABOVE_NAMES.size() + 1))
	return node


func make_pitch(node: MapNode) -> PitchDefinition:
	var storm := node.kind == MapNode.Kind.TECHNICAL
	var crux := node.kind == MapNode.Kind.CRUX
	var rules := pitch_rules()
	var h := PitchRunSim.crux_height(node.act) if crux else PitchRunSim.pitch_height(node.act, node.row, storm)
	h = roundf(h * float(rules.height))
	var depth := node.id - ABOVE_BASE + 1 if is_above(node) else 0
	if depth > 0:
		h = roundf(h * (1.0 + ABOVE_HEIGHT * depth))
	var p := PitchDefinition.make(h, node.act, hash([seed, node.id, "pitch"]), crux, storm)
	p.title = node.title()
	p.grade_dmg = float(rules.dmg) * (1.0 + ABOVE_DMG * depth)
	p.hit_add = int(rules.hit_add)
	p.start_pace = int(rules.start_pace)
	p.escalate += float(rules.escalate_add)
	return p


## The v0.3 numbers for this run: the grade's (DifficultyGrades.pitch_rules)
## with a Daily Climb's twists or a challenge route's rule on top
## (SpecialRuns.pitch_rules_on). Worked out from the grade and the special
## each time, so a loaded run plays by the same rules.
func pitch_rules() -> Dictionary:
	var r := DifficultyGrades.pitch_rules(grade)
	r.merge({"max_grip_add": 0, "max_grip_fixed": 0, "start_grip_add": 0, "trail_grip": 0, "no_gear": false, "gift": &"", "start_pace": 0})
	return SpecialRuns.pitch_rules_on(r, special, daily_date)


## The share of your most Grip a rest camp or supply cache gives back.
func pitch_camp_share(kind: MapNode.Kind) -> float:
	var r := pitch_rules()
	return float(r.camp_heal) if kind == MapNode.Kind.REST_CAMP else float(r.cache_heal)


## Supplies a supply cache gives in a v0.3 run.
func pitch_cache_supplies() -> int:
	return roundi(config.supply_cache_supplies * float(pitch_rules().cache_supplies))


## Takes a pitch's result back into the run (v0.3). Fingertips already
## happened inside the pitch, so a fall here ends the run.
func finish_pitch(node: MapNode, result: PitchResult) -> void:
	last_act_camp = {}
	fingertips_just_now = result.fingertips_used and not fingertips_used
	if result.fingertips_used:
		fingertips_used = true
	climb_log.append({
		"title": node.title(),
		"act": node.act,
		"kind": "crux" if node.kind == MapNode.Kind.CRUX else "climb",
		"grip_before": grip,
		"grip_after": result.grip_after,
		"slip": 0, "grip_back": 0, "target": 0, "got": 0, "drops": 0, "streak": 0, "stakes": false, "peak": 0.0, "smashed": false,
		"completed": result.topped,
		"reason": "" if result.topped else "Grip ran out",
		"fingertips": result.fingertips_used,
		"technical": node.kind == MapNode.Kind.TECHNICAL,
		"height": result.height, "metres": result.metres, "turns": result.turns, "overshoot": result.overshoot,
	})
	grip = result.grip_after
	metres += result.metres
	best_move = maxf(best_move, result.biggest_move)
	score = int(metres)
	climbing_id = -1
	if is_above(node):
		if result.topped:
			pitches_topped += 1
			above += 1
			above_metres += result.metres
			if deck != null:
				deck.add_supplies(result.supplies())
			if above % ABOVE_CAMP_EVERY == 0:
				last_act_camp = {"grip": mini(int(round(max_grip * ABOVE_CAMP_HEAL)), max_grip - grip), "stamina": 0}
				grip += int(last_act_camp.grip)
		else:
			above_fell = true
			climbing_above = false
			end_reason = LoreText.SUMMIT_REASON
		changed.emit()
		return
	if result.topped:
		pitches_topped += 1
		sections_climbed += 1
		if deck != null:
			deck.add_supplies(result.supplies())
		if node.kind == MapNode.Kind.CRUX and node.act == map.act_count() - 1:
			status = Status.WON
			end_reason = LoreText.SUMMIT_REASON
		elif node.kind == MapNode.Kind.CRUX:
			last_act_camp = {"grip": int(round((max_grip - grip) * float(pitch_rules().act_camp))), "stamina": 0}
			grip += int(last_act_camp.grip)
	else:
		status = Status.LOST
		end_reason = LoreText.FALL_REASON % [node.title(), "Grip ran out."]
	changed.emit()


## Rarity weights for v0.3 card picks (rare odds rise after a storm or crux,
## and with the run's rarity pity).
func pitch_card_offer(node: MapNode, rare_bonus: int) -> Array[StringName]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, node.id, "pitch_reward"])
	var pool := PitchCardLibrary.reward_pool().filter(func(id: StringName) -> bool: return id not in locked_cards)
	var w := {&"common": 60, &"uncommon": 30, &"rare": 10 + rare_bonus + rare_pity}
	var out: Array[StringName] = []
	var guard := 0
	while out.size() < 3 and guard < 200:
		guard += 1
		var total := 0
		for id in pool:
			total += int(w[PitchCardLibrary.rows()[id].rarity])
		var roll := rng.randi_range(0, total - 1)
		for id in pool:
			roll -= int(w[PitchCardLibrary.rows()[id].rarity])
			if roll < 0:
				if id not in out:
					out.append(id)
				break
	var had_rare := false
	for id in out:
		had_rare = had_rare or PitchCardLibrary.rows()[id].rarity == &"rare"
	rare_pity = 0 if had_rare else mini(30, rare_pity + 2)
	return out


func pitch_gear_offer(node: MapNode, n: int = 3) -> Array[StringName]:
	if bool(pitch_rules().no_gear):
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, node.id, "pitch_gear"])
	var ids: Array = PitchGear.all().keys().filter(func(g) -> bool: return g not in gear and g not in locked_gear)
	var out: Array[StringName] = []
	while out.size() < n and not ids.is_empty():
		out.append(ids.pop_at(rng.randi() % ids.size()))
	return out


## What a card on sale at Prue's stall costs: half, rounded to 5 Supplies.
static func sale_price(full: int) -> int:
	return int(round(full * PRUE_SALE / 5.0)) * 5


## Prue's stall in a v0.3 run: three cards (one on sale) and two gear, prices by rarity.
func prue_stock(node: MapNode) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, node.id, "prue"])
	var items: Array = []
	var pool := PitchCardLibrary.reward_pool().filter(func(id: StringName) -> bool: return id not in locked_cards)
	while items.size() < 3 and not pool.is_empty():
		var id: StringName = pool.pop_at(rng.randi() % pool.size())
		items.append({"kind": "card", "id": id, "price": PitchCardLibrary.PRUE_PRICES[PitchCardLibrary.rows()[id].rarity]})
	# One card is on sale ("she'll tell you it's a mistake"): half price, so
	# a first stall after two pitches has something you can buy.
	if not items.is_empty():
		var it: Dictionary = items[rng.randi() % items.size()]
		it.full = it.price
		it.price = sale_price(int(it.price))
		it.sale = true
	for g in pitch_gear_offer(node, 2):
		items.append({"kind": "gear", "id": g, "price": PitchGear.PRUE_PRICES[PitchGear.get_gear(g).rarity]})
	if climb_deck.size() > MIN_DECK:
		items.append({"kind": "service", "id": &"remove", "price": REMOVE_PRICE})
	return items


## Adds a card to the v0.3 deck (a duplicate of a card not yet upgraded
## upgrades it instead, like v0.2's merge).
func add_climb_card(id: StringName) -> String:
	var key := String(id)
	if key in climb_deck and PitchCardLibrary.rows()[id].rarity != &"basic":
		climb_deck[climb_deck.find(key)] = key + "+"
		return "%s+ (upgraded)" % PitchCardLibrary.make(id).title
	climb_deck.append(key)
	return PitchCardLibrary.make(id).title


## Camps and Prue's stall (v0.3, 25 Dec 2026; BALANCE_V0_3.md step 13).
## A rest camp offers Rest (heal) or Train (upgrade one card); Prue will
## take a card out of the deck for Supplies.
const TRAIN_CHOICES := 6
const REMOVE_PRICE := 60
## The share of the full price a card on sale costs at Prue's stall.
const PRUE_SALE := 0.5
## Prue won't thin a deck below this many cards.
const MIN_DECK := 6


## Up to six different cards in the deck that can still be upgraded, the
## build's own cards first, then the starter cards.
func train_options() -> Array[String]:
	var out: Array[String] = []
	var basics: Array[String] = []
	for key in climb_deck:
		if key.ends_with("+") or key in out or key in basics:
			continue
		if PitchCardLibrary.rows()[StringName(key)].rarity == &"basic":
			basics.append(key)
		else:
			out.append(key)
	out.append_array(basics)
	return out.slice(0, TRAIN_CHOICES)


## Upgrades one copy of [param key] (the camp's Train). Returns its new name.
func train_card(key: String) -> String:
	var i := climb_deck.find(key)
	if i < 0 or key.ends_with("+"):
		return ""
	climb_deck[i] = key + "+"
	changed.emit()
	return PitchCardLibrary.from_key(key + "+").display_title()


## Up to six different cards Prue could take out, starter cards first
## (they are what a deck outgrows). Empty when the deck is at its smallest.
func remove_options() -> Array[String]:
	if climb_deck.size() <= MIN_DECK:
		return []
	var basics: Array[String] = []
	var others: Array[String] = []
	for key in climb_deck:
		if key in basics or key in others:
			continue
		if PitchCardLibrary.rows()[StringName(key.trim_suffix("+"))].rarity == &"basic":
			basics.append(key)
		else:
			others.append(key)
	basics.append_array(others)
	return basics.slice(0, TRAIN_CHOICES)


func remove_card(key: String) -> bool:
	if climb_deck.size() <= MIN_DECK or not key in climb_deck:
		return false
	climb_deck.erase(key)
	changed.emit()
	return true


func add_gear(id: StringName) -> bool:
	if gear.size() >= PitchGear.RACK_SIZE or id in gear:
		return false
	gear.append(id)
	changed.emit()
	return true


## True when the rack has no room for another piece.
func rack_full() -> bool:
	return gear.size() >= PitchGear.RACK_SIZE


## Swaps the piece in rack slot [param slot] for [param id], in the same
## place (a full rack: the new piece takes the old one's spot in the order).
func replace_gear(slot: int, id: StringName) -> bool:
	if slot < 0 or slot >= gear.size() or id in gear:
		return false
	gear[slot] = id
	changed.emit()
	return true


## Moves the piece in rack slot [param from] to slot [param to] (the rack
## fires left to right, so order matters). False if either is off the rack.
func move_gear(from: int, to: int) -> bool:
	if from < 0 or from >= gear.size() or to < 0 or to >= gear.size() or from == to:
		return false
	var g := gear[from]
	gear.remove_at(from)
	gear.insert(to, g)
	changed.emit()
	return true


## The config without the grade's rules (for the rules' own text).
func config_base() -> ExpeditionConfig:
	return base_config if base_config != null else config


func current() -> MapNode:
	return map.node(current_id)


## The act the climber is in (or about to start).
func current_act() -> int:
	var n := current()
	if n == null:
		return 0
	# Above a cleared major challenge the climber is in the next act; on the
	# way up it (chosen, not yet climbed) they are still in its own act.
	if n.kind == MapNode.Kind.CRUX and n.act < map.act_count() - 1 and n.id != climbing_id:
		return n.act + 1
	return n.act


## Route points the climber can go to next.
func reachable() -> Array[MapNode]:
	if status != Status.CLIMBING:
		return []
	var n := current()
	if n == null:
		return map.start_nodes()
	var out: Array[MapNode] = []
	for id in n.next:
		out.append(map.node(id))
	out.sort_custom(func(a: MapNode, b: MapNode) -> bool: return a.x < b.x)
	return out


func can_enter(id: int) -> bool:
	for n in reachable():
		if n.id == id:
			return true
	return false


## Moves the climber onto [param id]. Returns the node, or null if it
## can't be reached from here.
func enter(id: int) -> MapNode:
	if not can_enter(id):
		return null
	last_trail_stamina = 0
	last_trail_grip = 0
	if current_id >= 0 and pitch_mode:
		# Long Light (a Daily Climb twist): the walk gives some Grip back.
		last_trail_grip = mini(int(pitch_rules().trail_grip), max_grip - grip)
		grip += last_trail_grip
	if current_id >= 0 and not pitch_mode:
		# PROPOSAL: the walk between route points restores some Stamina.
		last_trail_stamina = mini(config.trail_stamina, max_stamina - stamina)
		stamina += last_trail_stamina
	current_id = id
	visited.append(id)
	var entered := current()
	climbing_id = id if entered != null and entered.kind == MapNode.Kind.CRUX else -1
	changed.emit()
	return current()


## A fresh RunState for the next section: carried Grip and Stamina, the
## expedition score, Momentum 0 and multiplier x1.
func make_run_state() -> RunState:
	var s := RunState.new(max_grip, max_stamina)
	s.grip = grip
	s.stamina = stamina
	s.score = score
	s.score_multiplier = streak_multiplier()
	s.peak_multiplier = s.score_multiplier
	return s


## The multiplier the next section starts at (x1 with no streak).
func streak_multiplier() -> float:
	return streak_multiplier_for(streak)


## The starting multiplier a streak of [param p_streak] clean climbs gives.
static func streak_multiplier_for(p_streak: int) -> float:
	return snappedf(pow(STREAK_FACTOR, clampi(p_streak, 0, STREAK_CAP)), 0.01)


## The streak after a section: one more for a clean climb, else back to 0.
func _update_streak(result: EncounterResult) -> void:
	streak_lost = 0
	if result.is_clean():
		streak += 1
		best_streak = maxi(best_streak, streak)
	else:
		streak_lost = streak
		streak = 0


## Takes the section's result back into the expedition.
func finish_section(node: MapNode, result: EncounterResult, run_state: RunState) -> void:
	last_act_camp = {}
	fingertips_just_now = false
	_log_climb(node, result, run_state)
	if result.completed:
		climbing_id = -1
	elif not fingertips_used:
		_hang_on(node, result, run_state)
		return
	grip = run_state.grip
	stamina = run_state.stamina
	score = run_state.score
	_update_streak(result)
	if result.completed:
		sections_climbed += 1
		if node.kind == MapNode.Kind.CRUX and node.act == map.act_count() - 1:
			status = Status.WON
			end_reason = LoreText.SUMMIT_REASON
		elif node.kind == MapNode.Kind.CRUX:
			# PROPOSAL: above each act's major challenge the expedition makes
			# camp before the next act, like a rest camp with full Stamina.
			last_act_camp = {"grip": mini(config.rest_camp_grip, max_grip - grip), "stamina": max_stamina - stamina}
			grip += int(last_act_camp.grip)
			stamina += int(last_act_camp.stamina)
	else:
		status = Status.LOST
		end_reason = LoreText.FALL_REASON % [node.title(), result.failure_reason]
	changed.emit()


## True while Fingertips can still save this run.
func fingertips_ready() -> bool:
	return not fingertips_used and status == Status.CLIMBING


## Fingertips: the run goes on with FINGERTIPS_GRIP Grip after a fall.
## Falling on a major challenge puts the climber back below it to try again.
func _hang_on(node: MapNode, result: EncounterResult, run_state: RunState) -> void:
	fingertips_used = true
	fingertips_just_now = true
	grip = mini(FINGERTIPS_GRIP, max_grip)
	stamina = run_state.stamina
	score = run_state.score
	_update_streak(result)
	if not climb_log.is_empty():
		climb_log[climb_log.size() - 1]["fingertips"] = true
	if node.kind == MapNode.Kind.CRUX:
		# Back on the stop before the major challenge, which is the only way on.
		if not visited.is_empty() and visited[visited.size() - 1] == node.id:
			visited.remove_at(visited.size() - 1)
		current_id = visited[visited.size() - 1] if not visited.is_empty() else -1
	climbing_id = -1
	changed.emit()


func _log_climb(node: MapNode, result: EncounterResult, run_state: RunState) -> void:
	climb_log.append({
		"title": node.title(),
		"act": node.act,
		"kind": "crux" if node.kind == MapNode.Kind.CRUX else "climb",
		"grip_before": grip,
		"grip_after": run_state.grip,
		"slip": result.slip_grip_lost,
		"grip_back": result.target_grip_back,
		"target": result.target_points,
		"got": result.target_score,
		"completed": result.completed,
		"reason": result.failure_reason,
		"fingertips": false,
		"drops": result.drops,
		"streak": streak,
		"technical": node.kind == MapNode.Kind.TECHNICAL,
		"stakes": result.stakes_raised,
		"peak": snappedf(result.peak_multiplier, 0.01),
		"smashed": result.smashed,
	})


## Records a reward offer and what was taken ("" for Supplies), for the run log.
func log_offer(offered: Array, picked: String) -> void:
	offers.append({"act": current_act(), "offered": offered, "picked": picked})


## The (up to [param n]) climbs that cost the most Grip this run, worst
## first: each a climb_log entry with "lost" added.
func worst_climbs(n: int = 3) -> Array:
	var out: Array = []
	for c in climb_log:
		var lost := int(c.grip_before) - int(c.grip_after)
		if bool(c.get("fingertips", false)):
			lost = int(c.grip_before)
		if lost > 0:
			var d: Dictionary = c.duplicate()
			d["lost"] = lost
			out.append(d)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.lost) > int(b.lost))
	# The climb that ended the run always comes first.
	if not climb_log.is_empty() and status == Status.LOST:
		var last: Dictionary = climb_log[climb_log.size() - 1]
		for i in out.size():
			if String(out[i].title) == String(last.title) and not bool(out[i].completed) and not bool(out[i].get("fingertips", false)):
				out.push_front(out.pop_at(i))
				break
	return out.slice(0, n)


## What a rest camp or supply cache would give right now (capped), as
## {"grip": n, "stamina": n, "supplies": n}.
func camp_gain(node: MapNode) -> Dictionary:
	if pitch_mode:
		var heal := 0
		var sup2 := 0
		match node.kind:
			MapNode.Kind.REST_CAMP:
				heal = int(round(max_grip * pitch_camp_share(node.kind)))
			MapNode.Kind.SUPPLY_CACHE:
				heal = int(round(max_grip * pitch_camp_share(node.kind)))
				sup2 = pitch_cache_supplies()
		return {"grip": mini(heal, max_grip - grip), "stamina": 0, "supplies": sup2}
	var g := 0
	var s := 0
	var sup := 0
	match node.kind:
		MapNode.Kind.REST_CAMP:
			g = config.rest_camp_grip
			s = config.rest_camp_stamina
		MapNode.Kind.SUPPLY_CACHE:
			g = config.supply_cache_grip
			s = config.supply_cache_stamina
			sup = config.supply_cache_supplies
	return {"grip": mini(g, max_grip - grip), "stamina": mini(s, max_stamina - stamina), "supplies": sup}


## Uses the camp or cache the climber is on. Returns the gain applied.
func use_camp(node: MapNode) -> Dictionary:
	var gain := camp_gain(node)
	grip += int(gain.grip)
	stamina += int(gain.stamina)
	if int(gain.supplies) > 0 and deck != null:
		deck.add_supplies(int(gain.supplies))
	changed.emit()
	return gain


## The stock of the trader at [param node] (see "Traders" in DESIGN_DECISIONS.md), the same each
## time it's asked for on this expedition.
func trader_stock(node: MapNode, pool: CardPool) -> TraderStock:
	if not _traders.has(node.id):
		_traders[node.id] = TraderStock.make(deck, pool, hash([seed, node.id, "trader"]))
	return _traders[node.id]


## The map event at [param node] as the climber meets it (see "Map events"
## in DESIGN_DECISIONS.md), the same each time it's asked for.
func event_visit(node: MapNode, pool: CardPool) -> MapEventVisit:
	if not _events.has(node.id):
		_events[node.id] = MapEventVisit.make(self, node, pool)
		events_seen += 1
	return _events[node.id]


func act_label(act_index: int) -> String:
	var roman: PackedStringArray = ["I", "II", "III", "IV", "V"]
	return "Act %s" % roman[clampi(act_index, 0, roman.size() - 1)]


## "Section 3 of 7" inside the act (the crux is the last).
func section_label(node: MapNode) -> String:
	var rows := map.act(node.act).rows + 1
	if pitch_mode:
		return "Stop %d of %d" % [node.row + 1, rows]
	return "Section %d of %d" % [node.row + 1, rows]
