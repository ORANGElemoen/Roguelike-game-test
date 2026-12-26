class_name ChallengeRoutes
extends RefCounted
## Named challenge routes (Stage 9, "something new today", 24 Dec 2026):
## hand-built ascents chalked up on the side of Mags's tally board, each a
## fixed mountain (seed), a fixed kit and one odd rule, like Balatro's
## challenge decks or Inscryption's Kaycee's Mod. They open one after
## another: the first after the profile's first summit, each next one by
## reaching the summit on the one before. A route summited gets a chalk
## tick, for good (PlayerProfile.challenges_done).
##
## Every rule uses what's already there: map weights, camp and cache
## numbers, the starting Grip, a grade's rules (DifficultyGrades), the kit.
## The one new bit is Free Solo's: rewards and traders offer no equipment
## (no_equipment(), used by GameShell when it builds the run's card pool).
##
## Each route: id, name, who (who chalked it up), kit, grade, seed, rule
## (the odd rule, in words) and line (theirs, shown with it).
##
## The order is a ramp, measured with the autopilot (special_report.gd):
## Prue's Run and Glass Grip play about as hard as a normal Grade 0 run
## (Glass Grip looks scary, but the mountain's sections are built to be
## climbable from your Grip, so its cruxes come gentler), then each one
## harder, to Storm Front. Each seed is a mountain the careful autopilot
## summits with the route's rules, so every route is proven climbable.

const ROUTES: Array[Dictionary] = [
	{"id": &"prues_run", "name": "Prue's Run", "who": "Prue", "kit": &"traders_purse", "grade": 0, "seed": 18, "pitch_seed": 19,
		"rule": "Traders turn up four times as often, but supply caches hold no Supplies: you spend what you carry.",
		"line": "Biscuit knows every stop on this mountain. Come and see them all, love."},
	{"id": &"glass_grip", "name": "Glass Grip", "who": "Mags", "kit": &"starter", "grade": 0, "seed": 17, "pitch_seed": 19,
		"rule": "You start and top out at %d Grip.",
		"line": "June climbed this one with cold hands and nothing to spare. Gently does it, love."},
	{"id": &"long_haul", "name": "The Long Haul", "who": "Hennie", "kit": &"starter", "grade": 0, "seed": 6230, "pitch_seed": 6231,
		"rule": "Walks between route points restore no Stamina, but rest camps restore twice as much.",
		"line": "No breathers on the trail. Make every fire count."},
	{"id": &"lean_season", "name": "Lean Season", "who": "Hennie", "kit": &"starter", "grade": 0, "seed": 29, "pitch_seed": 33,
		"rule": "No supply caches anywhere on the mountain.",
		"line": "Year June wrote about. Empty tins in the scree. Pack light, climb anyway."},
	{"id": &"free_solo", "name": "Free Solo", "who": "Kasia", "kit": &"starter", "grade": 0, "seed": 33, "pitch_seed": 41,
		"rule": "No equipment: you start without any, and no reward or trader offers it. You start with %d more Grip.",
		"line": "No rack, no rope, no drone. Okay, the drone. For safety."},
	{"id": &"big_wall_only", "name": "Big Wall Only", "who": "Kasia", "kit": &"big_wall", "grade": 3, "seed": 184, "pitch_seed": 192,
		"rule": "The Big Wall kit at Grade 3 (Thin air, Cold hands, Short trails), whatever grades you have open.",
		"line": "Heavy and safe, on short trails. Let's see the kit earn its keep."},
	{"id": &"storm_front", "name": "Storm Front", "who": "Dez", "kit": &"alpinist", "grade": 0, "seed": 32, "pitch_seed": 47,
		"rule": "A storm all the way up: every hazard hits for %d more Grip.",
		"line": "Got stranded in this one. Twice. Bring my old rack, it's light."},
]

## v0.3 Glass Grip: the Grip you start and top out at (60 is v0.3's normal most).
const PITCH_GLASS_GRIP := 50
## v0.3 Free Solo: your most Grip is this much higher, and you start every
## pitch with this much Pace (no gear is a big loss in v0.3).
const PITCH_FREE_SOLO_GRIP := 10
const PITCH_FREE_SOLO_PACE := 3
## v0.3 Storm Front: every hit is this much bigger.
const PITCH_STORM_ADD := 2
## v0.3 runs climb "pitch_seed" instead of "seed": a mountain that a skilled
## bot summits with the route's v0.3 rules, picking well or taking the first
## card (balance step 11), so every route is still proven climbable.
## Free Solo: the Grip on top of the start.
const FREE_SOLO_GRIP := 10
## Prue's Run: traders this many times as often.
const PRUE_SHOP_SCALE := 4.0
## The Long Haul: rest camps restore this many times as much.
const LONG_HAUL_CAMP_SCALE := 2.0
## Glass Grip: the Grip you start and top out at.
const GLASS_GRIP := 60


static func route(id: StringName) -> Dictionary:
	for r in ROUTES:
		if r.id == id:
			return r
	return {}


## The mountain route [param r] climbs in the rules in play.
static func seed_of(r: Dictionary) -> int:
	return int(r.get("pitch_seed", r.seed)) if ExpeditionGame.use_pitch else int(r.seed)


static func is_route(id: StringName) -> bool:
	return not route(id).is_empty()


static func index_of(id: StringName) -> int:
	for i in ROUTES.size():
		if ROUTES[i].id == id:
			return i
	return -1


## The route's odd rule in words, with its numbers.
static func rule_text(r: Dictionary) -> String:
	if ExpeditionGame.use_pitch:
		match StringName(r.get("id", &"")):
			&"prues_run":
				return "Prue's stall turns up four times as often, but supply caches hold no Supplies: you spend what you carry."
			&"glass_grip":
				return "You start and top out at %d Grip." % PITCH_GLASS_GRIP
			&"long_haul":
				return "Rest camps give back twice as much, but the camp above each crux gives nothing back."
			&"free_solo":
				return "No gear: rewards and Prue offer none. Climbing light, you start every pitch with Pace +%d and %d more Grip at most." % [PITCH_FREE_SOLO_PACE, PITCH_FREE_SOLO_GRIP]
			&"storm_front":
				return "A storm all the way up: every hit is %d Grip bigger." % PITCH_STORM_ADD
			&"big_wall_only":
				return "The Big Wall kit at Grade 3 (%s), whatever grades you have open." % ", ".join(PackedStringArray([DifficultyGrades.name_of(1), DifficultyGrades.name_of(2), DifficultyGrades.name_of(3)]))
	var text := String(r.get("rule", ""))
	match StringName(r.get("id", &"")):
		&"free_solo":
			return text % FREE_SOLO_GRIP
		&"storm_front":
			return text % DifficultyGrades.HAZARD_ADD
		&"glass_grip":
			return text % GLASS_GRIP
	return text


## Whether [param p] may climb route [param id]: the first opens with the
## first summit, each next one when the one before is done.
static func is_open(id: StringName, p: PlayerProfile) -> bool:
	var i := index_of(id)
	if i < 0 or p == null:
		return false
	if i == 0:
		return p.summits >= 1
	return p.challenges_done.has(String(ROUTES[i - 1].id))


static func is_done(id: StringName, p: PlayerProfile) -> bool:
	return p != null and p.challenges_done.has(String(id))


## What opens route [param id], in words ("" once it's open).
static func lock_text(id: StringName, p: PlayerProfile) -> String:
	if is_open(id, p):
		return ""
	var i := index_of(id)
	if i <= 0:
		return "Opens with your first summit."
	return "Opens when you summit %s." % String(ROUTES[i - 1].name)


## How many routes [param p] has done.
static func done_count(p: PlayerProfile) -> int:
	var n := 0
	for r in ROUTES:
		if is_done(r.id, p):
			n += 1
	return n


## The route that the summit of [param id] opens ({} for the last).
static func next_after(id: StringName) -> Dictionary:
	var i := index_of(id)
	if i < 0 or i + 1 >= ROUTES.size():
		return {}
	return ROUTES[i + 1]


## True for routes whose rewards and traders offer no equipment.
static func no_equipment(id: StringName) -> bool:
	return id == &"free_solo"


## A copy of [param base] with route [param id]'s grade and odd rule.
static func apply_config(base: ExpeditionConfig, id: StringName) -> ExpeditionConfig:
	var r := route(id)
	var c := SpecialRuns.copy_config(DifficultyGrades.apply(base, int(r.get("grade", 0))))
	match id:
		&"prues_run":
			for a in c.acts:
				a.weight_shop *= PRUE_SHOP_SCALE
			c.supply_cache_supplies = 0
		&"lean_season":
			for a in c.acts:
				a.weight_supply_cache = 0.0
		&"long_haul":
			c.trail_stamina = 0
			c.rest_camp_grip = roundi(c.rest_camp_grip * LONG_HAUL_CAMP_SCALE)
			c.rest_camp_stamina = roundi(c.rest_camp_stamina * LONG_HAUL_CAMP_SCALE)
		&"free_solo":
			c.start_grip += FREE_SOLO_GRIP
		&"storm_front":
			# Grade 7's rule on its own (Storm season), with the same lift
			# for the sections' test climb so the storm isn't built away.
			for a in c.acts:
				a.hazard_add += DifficultyGrades.HAZARD_ADD
				a.test_start_grip += DifficultyGrades.STORM_TEST_GRIP
		&"glass_grip":
			c.start_grip = GLASS_GRIP
	return c


## [param deck] (the route's kit) with route [param id]'s rule on it.
static func apply_deck(deck: PlayerDeck, id: StringName) -> void:
	if no_equipment(id):
		for c in deck.build.duplicate():
			if c.is_equipment():
				deck.remove_card(c)
