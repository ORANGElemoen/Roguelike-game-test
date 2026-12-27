class_name PitchExpeditionSim
extends RefCounted
## A whole v0.3 run on the real mountain, without screens: the real map,
## ExpeditionState, pitch offers, Prue's stall, events and camps, played by
## a PitchBot with a pick policy. Used by the balance dashboard
## (scripts/debug/balance_dashboard.gd) so its numbers come from the same
## code the game runs.

## FIRST takes the first card and gear offered and the first thing Prue has
## that it can afford (what --smoke-expedition does). SMART picks for the
## deck's build, skips weak cards once the deck is big, buys gear first.
enum Pick { FIRST, SMART }

const GEAR_PREF := {
	&"tally_stick": 5, &"ice_axe": 4, &"chalk_bag": 4, &"old_cams": 3, &"crimp_tape": 3, &"jug_gloves": 3,
	&"sticky_rubber": 3, &"headlamp": 3, &"summiteers_watch": 3, &"prusik_knot": 2, &"belay_plate": 2,
	&"nanas_rope": 2, &"summit_flag": 1, &"camp_stove": 3, &"torn_mitts": 2, &"worry_beads": 3,
}

var e: ExpeditionState
var bot: PitchBot
var pick: Pick
var pool: CardPool
## One row per pitch: act, kind, grip_in, grip_out, turns, topped, damage,
## blocked, fingertips, height, metres.
var pitches: Array[Dictionary] = []
## Card id -> times offered / picked / played; gear id -> offered / picked.
var card_offered := {}
var card_picked := {}
var card_played := {}
var gear_offered := {}
var gear_picked := {}
## Grip on arriving at each act's first stop (-1 = never got there).
var grip_at_act := [-1, -1, -1]
var stops := {"camp": 0, "cache": 0, "shop": 0, "event": 0}
var bought := 0
var trained := 0
## Metres from moves, and the parts owed to Pace and Flow (only counted
## with PitchRunner.measure_sources on).
var move_metres := 0.0
var pace_metres := 0.0
var flow_metres := 0.0
var removed := 0


static func play(config: ExpeditionConfig, seed: int, p_pick: Pick = Pick.SMART, style: PitchBot.Style = PitchBot.Style.SKILLED,
		grade: int = 0, kit: StringName = &"starter", p_pool: CardPool = null) -> PitchExpeditionSim:
	var sim := PitchExpeditionSim.new()
	sim.pick = p_pick
	sim.pool = p_pool if p_pool != null else CardPool.load_all()
	sim.bot = PitchBot.new(style, seed)
	sim.e = RunSetup.make(config, seed, grade, kit)
	sim.e.begin_pitch_run()
	for id in give:
		if PitchCardLibrary.rows().has(id):
			sim.e.add_climb_card(id)
		else:
			sim.e.add_gear(id)
	sim._run()
	return sim


## The pitches climbed above the summit (kept apart so the per-act numbers
## stay about the mountain itself).
var above_rows: Array = []
## Cards and gear every run starts with on top of its kit (balance studies
## only: the step-20 head-to-head tests).
static var give: Array[StringName] = []
## Whether a summited run climbs on above the summit until it falls.
static var climb_above: bool = true


func _run() -> void:
	_run_mountain()
	if climb_above and e.status == ExpeditionState.Status.WON:
		_climb_above()


## Above the summit: one pitch after another, each harder, until a fall
## (capped at 40 so a run always ends).
func _climb_above() -> void:
	e.begin_above()
	while not e.above_fell and e.above < 40:
		var node := e.above_node(e.above)
		_climb(node)
		if not e.above_fell:
			_reward(node)


func _run_mountain() -> void:
	var guard := 0
	while e.status == ExpeditionState.Status.CLIMBING and guard < 200:
		guard += 1
		var options := e.reachable()
		if options.is_empty():
			break
		var node := e.enter(PitchExpeditionSim.choose(e, options).id)
		if grip_at_act[node.act] < 0:
			grip_at_act[node.act] = e.grip
		if node.is_climb():
			_climb(node)
		elif node.kind == MapNode.Kind.SHOP:
			stops.shop += 1
			_shop(node)
		elif node.kind == MapNode.Kind.EVENT:
			stops.event += 1
			ExpeditionAutopilot.event(e, e.event_visit(node, pool))
		else:
			stops["camp" if node.kind == MapNode.Kind.REST_CAMP else "cache"] += 1
			if node.kind == MapNode.Kind.REST_CAMP and _trains():
				var opts := e.train_options()
				e.train_card(opts[0])
				trained += 1
			else:
				e.use_camp(node)


## Which stop to go to next: camps and caches when Grip is under half,
## climbs and storm pitches otherwise, Prue with Supplies to spend. The
## game's --smoke-expedition uses this too, so its runs match the dashboard.
static func choose(e: ExpeditionState, options: Array[MapNode]) -> MapNode:
	var best: MapNode = options[0]
	var best_score := -INF
	var low := e.grip < e.max_grip * 0.5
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
				s = 7.0 if e.deck.supplies >= PitchCardLibrary.PRUE_PRICES.common else 0.5
			MapNode.Kind.EVENT:
				s = 4.0 if low else 5.5
		s += float(n.id % 7) * 0.01
		if s > best_score:
			best_score = s
			best = n
	return best


func _climb(node: MapNode) -> void:
	var p := e.make_pitch(node)
	var r := PitchRunner.new()
	r.setup(p, e.climb_deck, e.gear, e.grip, e.max_grip, e.fingertips_ready(), e.pitches_topped)
	r.card_played.connect(func(rec: Dictionary) -> void:
		var id := String((rec.card as PitchCard).key()).trim_suffix("+")
		card_played[id] = int(card_played.get(id, 0)) + 1)
	r.start()
	var row := {"act": node.act, "kind": _kind(node), "grip_in": e.grip, "damage": 0, "blocked": 0, "height": p.height}
	while not r.is_over():
		var t := bot.play_turn(r)
		row.damage += int(t.get("damage", 0))
		row.blocked += int(t.get("blocked", 0))
	var res := r.result()
	move_metres += r.move_metres
	pace_metres += r.pace_metres
	flow_metres += r.flow_metres
	row.turns = res.turns
	row.topped = res.topped
	row.fingertips = res.fingertips_used
	row.grip_out = res.grip_after
	row.metres = res.metres
	if e.is_above(node):
		above_rows.append(row)
	else:
		pitches.append(row)
	e.finish_pitch(node, res)
	if res.topped and e.status == ExpeditionState.Status.CLIMBING and not e.is_above(node):
		_reward(node)


func _kind(node: MapNode) -> String:
	match node.kind:
		MapNode.Kind.CRUX:
			return "crux"
		MapNode.Kind.TECHNICAL:
			return "storm"
	return "pitch"


func _reward(node: MapNode) -> void:
	var storm := node.kind == MapNode.Kind.TECHNICAL
	var crux := node.kind == MapNode.Kind.CRUX
	if (storm or crux) and e.gear.size() < PitchGear.RACK_SIZE:
		var go := e.pitch_gear_offer(node)
		for g in go:
			gear_offered[g] = int(gear_offered.get(g, 0)) + 1
		if not go.is_empty():
			var g: StringName = go[0] if pick == Pick.FIRST else _best_gear(go)
			_take_gear(g)
	var cards := e.pitch_card_offer(node, 20 if storm else (30 if crux else 0))
	for c in cards:
		card_offered[c] = int(card_offered.get(c, 0)) + 1
	if cards.is_empty():
		return
	var c: StringName = cards[0]
	if pick == Pick.SMART:
		c = _best_card(cards)
		if c == &"":
			return
	card_picked[c] = int(card_picked.get(c, 0)) + 1
	e.add_climb_card(c)


func _take_gear(g: StringName) -> void:
	if not e.add_gear(g):
		return
	gear_picked[g] = int(gear_picked.get(g, 0)) + 1
	if pick == Pick.SMART:
		# Adds before multipliers, the usual best order.
		e.gear.sort_custom(func(a, b) -> bool: return int(PitchGear.get_gear(a).is_multiplier()) < int(PitchGear.get_gear(b).is_multiplier()))


func _best_gear(offer: Array) -> StringName:
	var best: StringName = offer[0]
	for g in offer:
		if int(GEAR_PREF.get(g, 2)) > int(GEAR_PREF.get(best, 2)):
			best = g
	return best


## The deck's build: the build most of its non-starter cards belong to.
func build() -> StringName:
	var kit_build: StringName = ExpeditionState.KIT_BUILDS.get(e.kit, &"")
	var count := {}
	for k in e.climb_deck:
		var row: Dictionary = PitchCardLibrary.rows()[StringName(k.trim_suffix("+"))]
		if row.build in [&"start", &"any", &"status"]:
			continue
		count[row.build] = int(count.get(row.build, 0)) + 1
	var best := kit_build
	var best_n := 0
	for b in count:
		if int(count[b]) > best_n or (int(count[b]) == best_n and b == kit_build):
			best = b
			best_n = count[b]
	return best


## Best card of an offer for the deck's build, or &"" to skip.
func _best_card(offer: Array) -> StringName:
	var focus := build()
	var best: StringName = &""
	var best_v := -99
	for id in offer:
		var row: Dictionary = PitchCardLibrary.rows()[id]
		var v: int = {&"common": 1, &"uncommon": 2, &"rare": 3}.get(row.rarity, 0)
		if focus != &"" and row.build == focus:
			v += 4
		elif focus != &"" and row.build != &"any":
			v -= 2
		if String(id) in e.climb_deck:
			v += 1  # a second copy upgrades it
		if v > best_v:
			best_v = v
			best = id
	if best_v >= 2 or e.climb_deck.size() < 14:
		return best
	return &""


func _shop(node: MapNode) -> void:
	# Goods only; the pack lightening is _lighten's choice.
	var stock := e.prue_stock(node).filter(func(it: Dictionary) -> bool: return it.kind != "service")
	for it in stock:
		var d := card_offered if it.kind == "card" else gear_offered
		d[it.id] = int(d.get(it.id, 0)) + 1
	var order := range(stock.size())
	if pick == Pick.SMART:
		# Gear first while the rack has room, then cards for the build.
		order.sort_custom(func(a, b) -> bool: return _shop_value(stock[a]) > _shop_value(stock[b]))
	for i in order:
		var it: Dictionary = stock[i]
		if e.deck.supplies < int(it.price):
			continue
		if pick == Pick.SMART and _shop_value(it) <= 0:
			continue
		if it.kind == "card":
			e.deck.add_supplies(-int(it.price))
			e.add_climb_card(it.id)
			card_picked[it.id] = int(card_picked.get(it.id, 0)) + 1
			bought += 1
		elif e.gear.size() < PitchGear.RACK_SIZE:
			e.deck.add_supplies(-int(it.price))
			_take_gear(it.id)
			bought += 1
	_lighten()


## Whether a smart player trains at a rest camp instead of resting: when
## Grip is high enough to skip the heal (static so the dashboard can tune it).
static var train_at: float = 0.7
static var lighten_on: bool = true


func _trains() -> bool:
	return pick == Pick.SMART and e.grip >= e.max_grip * train_at and not e.train_options().is_empty()


## A smart player has Prue take out a starter Chalk Up (or a Reach) when
## Supplies are left over.
func _lighten() -> void:
	if not lighten_on or pick != Pick.SMART or e.deck.supplies < ExpeditionState.REMOVE_PRICE:
		return
	var opts := e.remove_options()
	var key := "chalk_up" if e.climb_deck.count("chalk_up") >= 2 else ("reach" if e.climb_deck.count("reach") >= 2 else "")
	if key == "" or not key in opts:
		return
	e.deck.add_supplies(-ExpeditionState.REMOVE_PRICE)
	e.remove_card(key)
	removed += 1


func _shop_value(it: Dictionary) -> int:
	if it.kind == "gear":
		return 10 + int(GEAR_PREF.get(it.id, 2)) if e.gear.size() < PitchGear.RACK_SIZE else 0
	var row: Dictionary = PitchCardLibrary.rows()[it.id]
	var focus := build()
	if focus != &"" and row.build == focus:
		return 5
	return 1 if row.build == &"any" else 0


## One line of numbers for the dashboard.
func summary() -> Dictionary:
	var last: Dictionary = pitches[-1] if not pitches.is_empty() else {}
	return {
		"won": e.status == ExpeditionState.Status.WON,
		"metres": e.metres,
		"pitches": pitches.size(),
		"act_reached": int(last.get("act", 0)),
		"fell_on": "" if e.status != ExpeditionState.Status.LOST else "%s act %d" % [last.get("kind", "?"), int(last.get("act", 0)) + 1],
		"grip_at_act": grip_at_act,
		"deck": e.climb_deck.size(),
		"gear": e.gear.size(),
		"build": String(build()),
		"bought": bought,
		"trained": trained,
		"removed": removed,
		"stops": stops,
		"fingertips": e.fingertips_used,
		"above": e.above,
		"above_metres": e.above_metres,
	}
