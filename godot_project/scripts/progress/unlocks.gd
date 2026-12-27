class_name Unlocks
extends RefCounted
## What carries between runs: milestones you reach on the mountain, and what
## each one opens (a card that joins rewards and traders, or a starting
## kit to pick when a run starts). Grades open separately: reaching the
## summit at grade N with a kit opens grade N + 1 for that kit (each kit
## has its own ladder since Stage 8; DifficultyGrades, PlayerProfile).
##
## Locked cards are still in the game's card pool, so a saved run or a kit
## can hold them; they just aren't offered by rewards or traders until their
## milestone is reached (filter_pool). New cards are open from the start
## unless they're listed here.
##
## Each milestone: id, what to do (text), the reward (kind, id, text) and
## its check on the PlayerProfile's totals (met()). A milestone can also
## open more cards ("also": card ids, opened with the main reward; card
## batch 3 uses it so the trail on the Progress screen keeps its flags).

enum Kind { CARD, KIT, GEAR }

const STARTER_KIT := &"starter"
## Every starting kit, in menu order: id → preset. The starter is always open.
const KITS := {
	&"starter": "res://resources/decks/starter_deck.tres",
	&"alpinist": "res://resources/decks/alpinist_kit.tres",
	&"traders_purse": "res://resources/decks/traders_purse_kit.tres",
	&"big_wall": "res://resources/decks/big_wall_kit.tres",
}

## Points in one run for the All In milestone (about what a run that clears
## Act II scores; see PROGRESSION.md).
const SCORE_GOAL := 30000
const RUNS_GOAL := 3
const TRADERS_GOAL := 5
const SECTIONS_GOAL := 25
const GRADE_GOAL := 3

## In the order the Progress screen lists them (roughly how soon they come).
const MILESTONES := [
	{"id": &"clear_act_1", "title": "Clear Act I", "done": "You cleared Act I", "goal": "Clear Act I: climb the Lower Slopes' major challenge", "kind": Kind.KIT, "reward": &"alpinist"},
	{"id": &"finish_3_runs", "title": "Three runs", "done": "You finished %d runs" % RUNS_GOAL, "goal": "Finish %d runs, at the summit or in a fall" % RUNS_GOAL, "kind": Kind.CARD, "reward": &"guide_rope", "also": [&"patient_line"]},
	{"id": &"visit_5_traders", "title": "Friend of traders", "done": "You've visited %d traders" % TRADERS_GOAL, "goal": "Visit %d traders, over any number of runs" % TRADERS_GOAL, "kind": Kind.KIT, "reward": &"traders_purse"},
	{"id": &"upgrade_a_card", "title": "Sharpened", "done": "You finished a run with a \"+\" card", "goal": "Finish a run with a \"+\" card in your deck", "kind": Kind.CARD, "reward": &"crimp_focus"},
	{"id": &"clear_act_2", "title": "Clear Act II", "done": "You cleared Act II", "goal": "Clear Act II: climb the Glacier's major challenge", "kind": Kind.CARD, "reward": &"precision_crampons", "also": [&"ice_in_the_veins"]},
	{"id": &"climb_25_sections", "title": "Seasoned climber", "done": "You've climbed %d sections" % SECTIONS_GOAL, "goal": "Climb %d sections, over any number of runs" % SECTIONS_GOAL, "kind": Kind.KIT, "reward": &"big_wall"},
	{"id": &"score_goal", "title": "High score", "done": "You scored 30,000 in one run", "goal": "Score %s points in one run" % "30,000", "kind": Kind.CARD, "reward": &"all_in", "also": [&"send_it"]},
	{"id": &"summit", "title": "The summit", "done": "You reached the summit", "goal": "Reach the summit (this also opens Grade 1 for that kit)", "kind": Kind.CARD, "reward": &"unstoppable_pace", "also": [&"mirror_move"]},
	{"id": &"summit_grade_3", "title": "Grade III summit", "done": "You reached the summit at Grade %d" % GRADE_GOAL, "goal": "Reach the summit at Grade %d or higher" % GRADE_GOAL, "kind": Kind.CARD, "reward": &"crux_master"},
]


## v0.3 (the turn-based climb): the card milestones open a piece of gear
## instead, since v0.2's cards never come up in a v0.3 run. These six
## start locked; the other seven are open from the start. Kits stay kits.
const PITCH_GEAR := {
	&"finish_3_runs": &"headlamp",
	&"upgrade_a_card": &"prusik_knot",
	&"clear_act_2": &"summiteers_watch",
	&"score_goal": &"summit_flag",
	&"summit": &"tally_stick",
	&"summit_grade_3": &"belay_plate",
}
## Metres in one v0.3 run for the High score milestone (a summit and a
## pitch or two above it).
const PITCH_SCORE_GOAL := 2500


## The milestones for the game being played. In v0.3 the card milestones
## open gear (PITCH_GEAR) and the words speak of pitches and metres.
static func milestones() -> Array:
	if not ExpeditionGame.use_pitch:
		return MILESTONES
	var out: Array = []
	for m in MILESTONES:
		var p: Dictionary = (m as Dictionary).duplicate()
		var id := StringName(p.id)
		if PITCH_GEAR.has(id):
			p.kind = Kind.GEAR
			p.reward = PITCH_GEAR[id]
			p.erase("also")
		match id:
			&"climb_25_sections":
				p.done = "You've topped %d pitches" % SECTIONS_GOAL
				p.goal = "Top %d pitches, over any number of runs" % SECTIONS_GOAL
			&"visit_5_traders":
				p.title = "Friend of Prue"
				p.done = "You've stopped at Prue's stall %d times" % TRADERS_GOAL
				p.goal = "Stop at Prue's stall %d times, over any number of runs" % TRADERS_GOAL
			&"score_goal":
				p.done = "You climbed %s m in one run" % UIStyle.thousands(PITCH_SCORE_GOAL)
				p.goal = "Climb %s m in one run (above the summit counts)" % UIStyle.thousands(PITCH_SCORE_GOAL)
			&"upgrade_a_card":
				p.goal = "Finish a run with a \"+\" card in your deck (take a second copy of a card)"
		out.append(p)
	return out


## Gear ids still locked for [param profile] in a v0.3 run (none without a profile).
static func locked_gear(profile: PlayerProfile) -> Array[StringName]:
	var out: Array[StringName] = []
	if profile == null:
		return out
	for id in PITCH_GEAR:
		if not profile.has_unlocked(id):
			out.append(PITCH_GEAR[id])
	return out


## v0.3 card ids still held back by the chalk line for [param profile].
static func pitch_locked_cards(profile: PlayerProfile) -> Array[StringName]:
	var out: Array[StringName] = []
	if profile == null:
		return out
	for st in ChalkLine.PITCH_STEPS:
		if String(st.kind) == "card" and profile.pitch_lifetime_metres < int(st.at):
			out.append(StringName(st.id))
	return out


## The milestone that opens gear [param gear_id] ({} if it's open from the start).
static func milestone_for_gear(gear_id: StringName) -> Dictionary:
	for id in PITCH_GEAR:
		if PITCH_GEAR[id] == gear_id:
			return milestone(id)
	return {}


## Whether [param profile]'s totals reach milestone [param m].
static func met(m: Dictionary, profile: PlayerProfile) -> bool:
	match StringName(m.id):
		&"clear_act_1":
			return profile.best_acts_cleared >= 1
		&"clear_act_2":
			return profile.best_acts_cleared >= 2
		&"finish_3_runs":
			return profile.runs_finished >= RUNS_GOAL
		&"visit_5_traders":
			return profile.traders_visited >= TRADERS_GOAL
		&"upgrade_a_card":
			return profile.upgraded_runs >= 1
		&"climb_25_sections":
			return profile.sections_climbed >= SECTIONS_GOAL
		&"score_goal":
			if ExpeditionGame.use_pitch:
				return profile.pitch_best_metres >= PITCH_SCORE_GOAL
			return profile.best_score >= SCORE_GOAL
		&"summit":
			return profile.summits >= 1
		&"summit_grade_3":
			return profile.best_summit_grade >= GRADE_GOAL
	return false


## How far [param profile] is toward milestone [param m]: [current, goal]
## (current capped at goal; [1, 1] once it's reached).
static func progress(m: Dictionary, profile: PlayerProfile) -> Array:
	if profile.has_unlocked(m.id):
		return [1, 1]
	var cur := 0
	var goal := 1
	match StringName(m.id):
		&"clear_act_1":
			cur = mini(profile.best_acts_cleared, 1)
		&"clear_act_2":
			cur = mini(profile.best_acts_cleared, 2)
			goal = 2
		&"finish_3_runs":
			cur = profile.runs_finished
			goal = RUNS_GOAL
		&"visit_5_traders":
			cur = profile.traders_visited
			goal = TRADERS_GOAL
		&"climb_25_sections":
			cur = profile.sections_climbed
			goal = SECTIONS_GOAL
		&"score_goal":
			cur = profile.pitch_best_metres if ExpeditionGame.use_pitch else profile.best_score
			goal = PITCH_SCORE_GOAL if ExpeditionGame.use_pitch else SCORE_GOAL
		&"summit_grade_3":
			cur = maxi(profile.best_summit_grade, 0)
			goal = GRADE_GOAL
	return [mini(cur, goal), goal]


static func milestone(id: StringName) -> Dictionary:
	for m in milestones():
		if m.id == id:
			return m
	return {}


## The milestone that opens card [param card_id] ({} if it's open from the start).
static func milestone_for_card(card_id: StringName) -> Dictionary:
	for m in MILESTONES:
		if cards_of(m).has(card_id):
			return m
	return {}


## Every card [param m] opens: its main reward (for a card milestone) and
## its "also" cards.
static func cards_of(m: Dictionary) -> Array[StringName]:
	var out: Array[StringName] = []
	if m.kind == Kind.CARD:
		out.append(StringName(m.reward))
	for id in m.get("also", []):
		out.append(StringName(id))
	return out


## The milestone that opens kit [param kit_id] ({} for the starter).
static func milestone_for_kit(kit_id: StringName) -> Dictionary:
	for m in milestones():
		if m.kind == Kind.KIT and m.reward == kit_id:
			return m
	return {}


## Card ids that start locked: the milestones' and the chalk line's
## (ChalkLine, Stage 7).
static func lockable_cards() -> Array[StringName]:
	var out: Array[StringName] = []
	for m in MILESTONES:
		out.append_array(cards_of(m))
	for st in ChalkLine.STEPS:
		if String(st.kind) == "card":
			out.append(StringName(st.id))
	return out


## Card ids still locked for [param profile].
static func locked_cards(profile: PlayerProfile) -> Array[StringName]:
	var out: Array[StringName] = []
	for m in MILESTONES:
		if not profile.has_unlocked(m.id):
			out.append_array(cards_of(m))
	for st in ChalkLine.STEPS:
		if String(st.kind) == "card" and profile.lifetime_score < int(st.at):
			out.append(StringName(st.id))
	return out


static func kit_unlocked(kit_id: StringName, profile: PlayerProfile) -> bool:
	if kit_id == STARTER_KIT:
		return true
	var m := milestone_for_kit(kit_id)
	return not m.is_empty() and profile != null and profile.has_unlocked(m.id)


## Open kits for [param profile], in menu order.
static func open_kits(profile: PlayerProfile) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in KITS:
		if kit_unlocked(id, profile):
			out.append(id)
	return out


static func kit_preset(kit_id: StringName) -> DeckPreset:
	var path: String = KITS.get(kit_id, KITS[STARTER_KIT])
	return load(path)


## What a milestone gives, in words: "the Alpinist starting kit".
static func reward_text(m: Dictionary) -> String:
	if m.is_empty():
		return ""
	if m.kind == Kind.KIT:
		var p := kit_preset(m.reward)
		return "the %s starting kit" % p.display_name
	if m.kind == Kind.GEAR:
		var g := PitchGear.get_gear(StringName(m.reward))
		return "the %s gear" % (g.title if g != null else String(m.reward))
	var names: PackedStringArray = []
	for id in cards_of(m):
		var card := _full_pool().get_card(id)
		names.append(card.display_name if card != null else String(id))
	if names.size() == 1:
		return "the %s card" % names[0]
	return "the %s and %s cards" % [", ".join(names.slice(0, names.size() - 1)), names[names.size() - 1]]


static var _pool: CardPool = null


static func _full_pool() -> CardPool:
	if _pool == null:
		_pool = CardPool.load_all()
	return _pool


## [param pool] without the cards [param profile] hasn't opened yet, for
## rewards and traders. Looking a card up by id still finds every card
## (saved runs, kits, upgrades), through the full pool.
static func filter_pool(pool: CardPool, profile: PlayerProfile) -> CardPool:
	if profile == null:
		return pool
	var locked := locked_cards(profile)
	if locked.is_empty():
		return pool
	var open: Array[CardDefinition] = []
	for c in pool.cards:
		if not locked.has(c.id):
			open.append(c)
	var out := CardPool.from_cards(open)
	out.fallback = pool
	return out
