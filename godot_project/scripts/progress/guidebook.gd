class_name Guidebook
extends RefCounted
## Mags's guidebook (Stage 7, "every run counts", 24 Dec 2026): short,
## concrete things to try on Old Tally, each written in by someone at the
## Sent-Down Inn. They point at the different ways to play (a build, a
## kit, the stakes, the traders, a route with no camps) without a quest
## log's weight, like Hades' Fated List or Slay the Spire's named score
## bonuses. A goal done is ticked in chalk once, for good, and its writer's
## line is the reward. Ticking every one chalks a line on the tally board.
##
## Every check reads the finished run's own ExpeditionState (the climb
## log, the route it took, its deck, kit and counters), so nothing new is
## tracked but Prue's sharpening (ExpeditionState.cards_sharpened) and
## three keys on each climb log line (technical, stakes, peak).
##
## Each goal: id, title, goal (what to do), who (who wrote it in) and tick
## (their line once it's done).

const GOALS: Array[Dictionary] = [
	{"id": &"stakes_won", "title": "Bet on yourself", "goal": "Raise the stakes before a climb, then meet the higher target.", "who": "Kasia", "tick": "Okay, Morrow. That was actually cool. Don't tell the others."},
	{"id": &"technical", "title": "The hard way", "goal": "Meet the points target on a technical climb.", "who": "Dez", "tick": "See? Harder line, better haul. I'd have helped, but I was stuck."},
	{"id": &"clean_act", "title": "Not a slip", "goal": "Clear an act without a slip or a missed target.", "who": "Hennie", "tick": "Arthur used to say a clean act is worth two stews. He never managed one."},
	{"id": &"drop_10", "title": "Lighten up", "goal": "Drop 10 cards for Stamina in one run.", "who": "Mags", "tick": "Ten cards in the snow and you still got further. Funny old mountain."},
	{"id": &"streak_6", "title": "On a roll", "goal": "Climb six clean climbs in a row in one run.", "who": "Kasia", "tick": "Six clean. The drone got all of it. You're in the film now."},
	{"id": &"reach_act_3", "title": "Up on the ridge", "goal": "Reach the Summit Ridge, Act III.", "who": "Mags", "tick": "The ridge. June used to say the air up there tastes of pennies."},
	{"id": &"x5", "title": "Big numbers", "goal": "Finish a climb at x5 or more.", "who": "Prue", "tick": "Five times! Biscuit heard it from the glacier. So did Gerald."},
	{"id": &"sharpen_3", "title": "Sharp as Prue", "goal": "Have Prue sharpen three cards in one run.", "who": "Prue", "tick": "Three in one trip. I've put you on the good whetstone list."},
	{"id": &"prue_takes_2", "title": "Travel light", "goal": "Have Prue take two cards off you in one run.", "who": "Prue", "tick": "Less in the pack, more in the hands. Mum said that to June, you know."},
	{"id": &"events_3", "title": "Curious", "goal": "Stop at three \"?\" stops in one run.", "who": "Dez", "tick": "Three? You've met more people up there than I have. And I live there."},
	{"id": &"fingertips_summit", "title": "By the fingertips", "goal": "Get caught by Fingertips, then reach the summit anyway.", "who": "Mags", "tick": "Hung on by two fingers and still signed the book. That's a story for the bar."},
	{"id": &"no_camp", "title": "No fire", "goal": "Reach the summit without stopping at a rest camp.", "who": "Hennie", "tick": "No tent, no stew, all the way up. Even Arthur would have been impressed. Then worried."},
	{"id": &"build_iron_grip", "title": "Iron Grip summit", "goal": "Reach the summit with Iron Grip as your build (most of its key cards in your deck).", "who": "Mags", "tick": "Never let go once. Kevin is very proud of you, in his way."},
	{"id": &"build_long_haul", "title": "Long Haul summit", "goal": "Reach the summit with Long Haul as your build.", "who": "Hennie", "tick": "Slow and steady and a full tank at the top. That's a hut-keeper's climb."},
	{"id": &"build_the_hum", "title": "The Hum summit", "goal": "Reach the summit with The Hum as your build.", "who": "Mags", "tick": "You heard it all the way up, didn't you. June did too."},
	{"id": &"build_on_the_edge", "title": "On the Edge summit", "goal": "Reach the summit with On the Edge as your build.", "who": "Kasia", "tick": "On almost no Grip the whole way. Our insurer has asked us to stop filming you."},
	{"id": &"kit_alpinist", "title": "Light and fast", "goal": "Reach the summit with the Alpinist starting kit.", "who": "Dez", "tick": "My old rack, on the summit, finally. Without me. Typical."},
	{"id": &"kit_traders_purse", "title": "Paid in full", "goal": "Reach the summit with the Trader's Purse starting kit.", "who": "Prue", "tick": "My loyalty scheme, on the summit! I'm putting that on the sign."},
	{"id": &"kit_big_wall", "title": "Heavy and safe", "goal": "Reach the summit with the Big Wall starting kit.", "who": "Kasia", "tick": "All that kit and you still beat us up there. Rude."},
]

## Counted goals: id → how many it takes in one run.
const COUNTS := {&"drop_10": 10, &"streak_6": 6, &"sharpen_3": 3, &"prue_takes_2": 2, &"events_3": 3}
## The x the "Big numbers" goal wants.
const BIG_MULTIPLIER := 5.0
const BUILD_GOALS := {
	&"build_iron_grip": CardBuilds.IRON_GRIP,
	&"build_long_haul": CardBuilds.LONG_HAUL,
	&"build_the_hum": CardBuilds.THE_HUM,
	&"build_on_the_edge": CardBuilds.ON_THE_EDGE,
}
const KIT_GOALS := {
	&"kit_alpinist": &"alpinist",
	&"kit_traders_purse": &"traders_purse",
	&"kit_big_wall": &"big_wall",
}


static func goal(id: StringName) -> Dictionary:
	for g in GOALS:
		if g.id == id:
			return g
	return {}


## Whether expedition [param e] has done goal [param id]. Most goals ask
## for a whole run and are checked once it has ended; the ones about a
## single climb or a count are true as soon as they happen.
static func met(id: StringName, e: ExpeditionState) -> bool:
	if e == null:
		return false
	var won := e.status == ExpeditionState.Status.WON
	if COUNTS.has(id):
		return count(id, e) >= int(COUNTS[id])
	if BUILD_GOALS.has(id):
		return won and e.deck != null and CardBuilds.leading(e.deck) == BUILD_GOALS[id]
	if KIT_GOALS.has(id):
		return won and e.kit == KIT_GOALS[id]
	match id:
		&"stakes_won":
			return e.climb_log.any(func(c: Dictionary) -> bool: return bool(c.get("stakes", false)) and _met_target(c))
		&"technical":
			return e.climb_log.any(func(c: Dictionary) -> bool: return bool(c.get("technical", false)) and _met_target(c))
		&"clean_act":
			for act in 3:
				if clean_act(e, act):
					return true
			return false
		&"reach_act_3":
			return _reached_act(e, 2)
		&"x5":
			return e.climb_log.any(func(c: Dictionary) -> bool: return bool(c.get("completed", false)) and float(c.get("peak", 1.0)) >= BIG_MULTIPLIER - 0.001)
		&"fingertips_summit":
			return won and e.climb_log.any(func(c: Dictionary) -> bool: return bool(c.get("fingertips", false)))
		&"no_camp":
			return won and _stops(e, MapNode.Kind.REST_CAMP) == 0
	return false


## This run's count toward a counted goal (0 for the others).
static func count(id: StringName, e: ExpeditionState) -> int:
	if e == null:
		return 0
	match id:
		&"drop_10":
			var n := 0
			for c in e.climb_log:
				n += int(c.get("drops", 0))
			return n
		&"streak_6":
			return e.best_streak
		&"sharpen_3":
			return e.cards_sharpened
		&"prue_takes_2":
			return e.cards_removed
		&"events_3":
			return _stops(e, MapNode.Kind.EVENT)
	return 0


## True when act [param act] (0 to 2) was cleared with every climb in it
## clean: its major challenge climbed, no slip, no missed target, no
## Fingertips.
static func clean_act(e: ExpeditionState, act: int) -> bool:
	var crux_done := false
	var any := false
	for c in e.climb_log:
		if int(c.get("act", -1)) != act:
			continue
		any = true
		if not bool(c.get("completed", false)) or bool(c.get("fingertips", false)) or int(c.get("slip", 0)) > 0 or not _met_target(c):
			return false
		if String(c.get("kind", "")) == "crux":
			crux_done = true
	return any and crux_done


## A climb log line that topped out and met its target (a climb with no
## target counts as met).
static func _met_target(c: Dictionary) -> bool:
	if not bool(c.get("completed", false)):
		return false
	var target := int(c.get("target", 0))
	if target <= 0:
		return not bool(c.get("stakes", false)) and not bool(c.get("technical", false))
	return int(c.get("got", 0)) >= target


static func _stops(e: ExpeditionState, kind: MapNode.Kind) -> int:
	var n := 0
	if e.map == null:
		return 0
	for id in e.visited:
		var node := e.map.node(id)
		if node != null and node.kind == kind:
			n += 1
	return n


static func _reached_act(e: ExpeditionState, act: int) -> bool:
	if e.map == null:
		return false
	for id in e.visited:
		var node := e.map.node(id)
		if node != null and node.act >= act:
			return true
	return false


## Ticks every goal [param e] has done that [param p] hadn't (adds them to
## p.goals_done). Returns the new ids, in guidebook order.
static func tick(p: PlayerProfile, e: ExpeditionState) -> Array[String]:
	var fresh: Array[String] = []
	for g in GOALS:
		var id := String(g.id)
		if not p.goals_done.has(id) and met(g.id, e):
			p.goals_done.append(id)
			fresh.append(id)
	return fresh


## How a goal stands during a run, for the pause menu's guidebook:
## "4 of 10 this run" for a counted goal, "" for the others.
static func run_progress(id: StringName, e: ExpeditionState) -> String:
	if e == null or not COUNTS.has(id):
		return ""
	return "%d of %d this run" % [mini(count(id, e), int(COUNTS[id])), int(COUNTS[id])]
