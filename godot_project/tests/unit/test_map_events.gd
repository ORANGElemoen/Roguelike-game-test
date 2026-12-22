extends "res://tests/test_case.gd"
## Map events: the "?" stops on the route map (see "Map events" in
## DESIGN_DECISIONS.md).

const CONFIG := "res://resources/expedition/expedition_config.tres"


func _config() -> ExpeditionConfig:
	return load(CONFIG)


## A route point with the event [param id], for a fresh expedition.
func _event_node(id: StringName, act: int = 0) -> MapNode:
	var n := MapNode.new()
	n.id = 900
	n.act = act
	n.kind = MapNode.Kind.EVENT
	n.event_id = id
	return n


func _choice_index(ev: MapEventDefinition, label_start: String) -> int:
	for i in ev.choices.size():
		if ev.choices[i].label.begins_with(label_start):
			return i
	return -1


func test_every_event_is_well_formed() -> void:
	var ids := {}
	assert_true(MapEventLibrary.all().size() >= 10, "at least ten events")
	for ev in MapEventLibrary.all():
		assert_false(ids.has(ev.id), "event id %s is unique" % ev.id)
		ids[ev.id] = true
		assert_true(ev.title != "" and ev.story != "", "%s has a title and a story" % ev.id)
		assert_true(ev.choices.size() >= 2 and ev.choices.size() <= 3, "%s has two or three choices" % ev.id)
		for c in ev.choices:
			assert_true(c.label != "" and c.result_text != "", "%s: every choice has a label and a result" % ev.id)
			assert_true(c.outcome != null, "%s: %s has an outcome" % [ev.id, c.label])
			if c.is_gamble():
				assert_true(c.fail_outcome != null and c.fail_text != "", "%s: a gamble has a fail side" % ev.id)
			if c.needs_supplies > 0:
				assert_true(c.outcome.supplies <= -c.needs_supplies, "%s: a choice that needs Supplies spends them" % ev.id)
	for a in 3:
		assert_true(MapEventLibrary.for_act(a).size() >= 6, "act %d has at least six events" % (a + 1))


func test_events_appear_on_the_map_by_the_rules() -> void:
	var total := 0
	for seed in range(1, 41):
		var map := MountainMapGenerator.generate(_config(), seed)
		var seen := {}
		for n in map.nodes:
			if n.kind != MapNode.Kind.EVENT:
				assert_eq(n.event_id, &"", "only event points carry an event")
				continue
			total += 1
			assert_true(n.row >= 1 and n.row < map.act(n.act).rows - 1, "seed %d: events sit on the middle rows" % seed)
			var ev := MapEventLibrary.get_event(n.event_id)
			assert_true(ev != null and ev.fits_act(n.act), "seed %d: the event fits its act" % seed)
			if seen.has(n.event_id):
				var all_used := MapEventLibrary.for_act(n.act).all(func(x: MapEventDefinition) -> bool: return seen.has(x.id))
				assert_true(all_used, "seed %d: an event repeats only once its act's are used up (%s)" % [seed, n.event_id])
			seen[n.event_id] = true
			for pid in n.prev:
				assert_true(map.node(pid).kind != MapNode.Kind.EVENT, "seed %d: never two events in a row" % seed)
	assert_true(total >= 40 * 3, "events show up on most mountains (%d on 40)" % total)


func test_events_are_the_same_for_the_same_seed() -> void:
	var a := MountainMapGenerator.generate(_config(), 12)
	var b := MountainMapGenerator.generate(_config(), 12)
	for i in a.nodes.size():
		assert_eq(a.nodes[i].event_id, b.nodes[i].event_id)


func test_a_plain_choice_applies_and_caps() -> void:
	var e := ExpeditionState.create(_config(), 4)
	var pool := CardPool.load_all()
	var visit := e.event_visit(_event_node(&"high_view", 2), pool)
	assert_true(visit == e.event_visit(_event_node(&"high_view", 2), pool), "the same visit each time")
	e.grip = 90
	var out := visit.choose(_choice_index(visit.event, "Sit"), e)
	assert_false(out.is_empty(), "the choice is taken")
	assert_eq(e.grip, e.max_grip, "Grip never goes over the maximum")
	assert_eq(out.changes, PackedStringArray(["+10 Grip"]), "the changes say what really happened")
	assert_true(visit.choose(0, e).is_empty(), "only one choice per event")


func test_grip_never_drops_below_one_at_an_event() -> void:
	var e := ExpeditionState.create(_config(), 4)
	var visit := e.event_visit(_event_node(&"snow_bridge", 1), CardPool.load_all())
	e.grip = 5
	var o := MapEventOutcome.make({"grip": -40})
	visit.apply(o, null, e)
	assert_eq(e.grip, 1, "an event can't make you fall")
	assert_eq(e.status, ExpeditionState.Status.CLIMBING)


func test_a_choice_that_needs_supplies_waits_for_them() -> void:
	var e := ExpeditionState.create(_config(), 4)
	var visit := e.event_visit(_event_node(&"stranded_climber"), CardPool.load_all())
	var i := _choice_index(visit.event, "Share your food")
	assert_true(visit.why_not(i, e).begins_with("You need 15 Supplies"), "no Supplies, no choice")
	assert_true(visit.choose(i, e).is_empty(), "it can't be taken")
	e.deck.add_supplies(20)
	assert_eq(visit.why_not(i, e), "")
	var gain: CardDefinition = visit.gains[i]
	assert_true(gain != null and gain.rarity == CardDefinition.Rarity.UNCOMMON, "it offers an uncommon card")
	assert_false(e.deck.owns_family(gain), "a card you don't have yet")
	visit.choose(i, e)
	assert_eq(e.deck.supplies, 5)
	assert_true(e.deck.owns(gain), "the card joins the deck")
	assert_true(visit.result_text.contains(gain.display_name), "the result names the card")


func test_gambles_roll_the_same_way_on_the_same_mountain() -> void:
	var wins := 0
	var losses := 0
	for seed in range(1, 41):
		var results: Array = []
		for k in 2:
			var e := ExpeditionState.create(_config(), seed)
			var visit := e.event_visit(_event_node(&"snow_bridge", 1), CardPool.load_all())
			var grip_before := e.grip
			var out := visit.choose(_choice_index(visit.event, "Cross"), e)
			results.append([out.success, e.grip - grip_before, e.score])
		assert_eq(results[0], results[1], "seed %d: the same roll every time" % seed)
		if results[0][0]:
			wins += 1
			assert_eq(results[0][2], 300, "a win gives the points")
		else:
			losses += 1
			assert_eq(results[0][1], -20, "a loss costs the Grip")
	assert_true(wins > 15 and losses > 5, "the 65%% gamble both wins and loses (%d / %d)" % [wins, losses])


func test_upgrade_trade_and_max_grip() -> void:
	var e := ExpeditionState.create(_config(), 8)
	var pool := CardPool.load_all()
	var camp := e.event_visit(_event_node(&"abandoned_camp"), pool)
	var target := camp.upgrade_target
	assert_true(target != null and not target.is_plus, "there's a card to upgrade")
	assert_true(camp.lines(_choice_index(camp.event, "Mend")).has("Upgrade %s to %s" % [target.display_name, CardUpgrades.upgraded(target).display_name]), "the choice names the upgrade")
	camp.choose(_choice_index(camp.event, "Mend"), e)
	assert_false(e.deck.owns(target), "the old card is gone")
	assert_true(e.deck.owned.any(func(c: CardDefinition) -> bool: return c.is_plus and c.family_id() == target.family_id()), "its + version took its place")

	var n := _event_node(&"other_expedition")
	n.id = 901
	var trade := e.event_visit(n, pool)
	var lose := trade.lose_target
	var gain: CardDefinition = trade.gains[_choice_index(trade.event, "Swap")]
	assert_true(lose != null and gain != null, "a trade names both cards")
	trade.choose(_choice_index(trade.event, "Swap"), e)
	assert_false(e.deck.owns(lose), "the traded card is gone")
	assert_true(e.deck.owns_family(gain), "the new card joined")

	var c := _event_node(&"cairn")
	c.id = 902
	var cairn := e.event_visit(c, pool)
	var max_before := e.max_grip
	cairn.choose(_choice_index(cairn.event, "Take the offering"), e)
	assert_eq(e.max_grip, max_before - 5)
	assert_true(e.grip <= e.max_grip, "Grip follows the lower maximum")


func test_autopilot_takes_events_and_counts_them() -> void:
	var seen := 0
	for seed in range(200, 210):
		var e := ExpeditionAutopilot.play(_config(), seed, ExpeditionAutopilot.Policy.CAREFUL, true)
		for id in e.visited:
			if e.map.node(id).kind == MapNode.Kind.EVENT:
				seen += 1
		assert_true(e.status != ExpeditionState.Status.CLIMBING, "seed %d: the expedition ends" % seed)
	assert_true(seen >= 5, "the autopilot visits events (%d in 10 runs)" % seen)


func test_events_seen_survives_a_save() -> void:
	var e := ExpeditionState.create(_config(), 5)
	e.event_visit(_event_node(&"cairn"), CardPool.load_all())
	assert_eq(e.events_seen, 1)
	var back: Dictionary = RunSave.from_dict(RunSave.to_dict(e, RunStats.new()), _config())
	assert_eq((back.expedition as ExpeditionState).events_seen, 1)
