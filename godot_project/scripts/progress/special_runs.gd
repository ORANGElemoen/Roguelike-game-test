class_name SpecialRuns
extends RefCounted
## Runs that aren't picked on Choose your climb (Stage 9): the Daily Climb
## (DailyClimb) and the named challenge routes (ChallengeRoutes). Each
## makes its own config copy and starting deck from the same pieces as a
## normal run (RunSetup), and the run remembers which it is
## (ExpeditionState.special, and daily_date for a Daily Climb) so a saved
## run is rebuilt with the same rules (RunSave) and N on the map climbs
## the same mountain again.

const DAILY := &"daily"


static func is_daily(special: StringName) -> bool:
	return special == DAILY


## A copy of [param base] with its acts copied too (patterns and pieces are
## shared), so a special run can change numbers without touching the
## game's own config.
static func copy_config(base: ExpeditionConfig) -> ExpeditionConfig:
	var c: ExpeditionConfig = base.duplicate()
	var acts: Array[ActDefinition] = []
	for a in base.acts:
		acts.append(a.duplicate() if a != null else null)
	c.acts = acts
	return c


## The config a special run plays on (the base itself when [param special]
## is "" or unknown).
static func config_for(base: ExpeditionConfig, special: StringName, date: String = "") -> ExpeditionConfig:
	if is_daily(special):
		return DailyClimb.apply_config(base, date)
	if ChallengeRoutes.is_route(special):
		return ChallengeRoutes.apply_config(base, special)
	return base


## [param rules] (a v0.3 run's numbers, ExpeditionState.pitch_rules) with
## the Daily Climb's twists or the challenge route's rule on them.
static func pitch_rules_on(rules: Dictionary, special: StringName, date: String) -> Dictionary:
	if is_daily(special):
		for id in DailyClimb.twist_ids(date):
			match id:
				&"gift":
					rules.gift = DailyClimb.pitch_gift_card(date)
				&"long_light":
					rules.trail_grip = DailyClimb.PITCH_TRAIL_GRIP
				&"warm_camps":
					rules.camp_heal = float(rules.camp_heal) + DailyClimb.PITCH_CAMP_ADD
				&"cold_snap":
					rules.start_grip_add = int(rules.start_grip_add) - DailyClimb.PITCH_COLD_GRIP
	elif ChallengeRoutes.is_route(special):
		match special:
			&"glass_grip":
				rules.max_grip_fixed = ChallengeRoutes.PITCH_GLASS_GRIP
			&"long_haul":
				rules.camp_heal = float(rules.camp_heal) * ChallengeRoutes.LONG_HAUL_CAMP_SCALE
				rules.act_camp = 0.0
			&"free_solo":
				rules.no_gear = true
				rules.max_grip_add = int(rules.max_grip_add) + ChallengeRoutes.PITCH_FREE_SOLO_GRIP
				rules.start_pace = int(rules.start_pace) + ChallengeRoutes.PITCH_FREE_SOLO_PACE
			&"storm_front":
				rules.hit_add = int(rules.hit_add) + ChallengeRoutes.PITCH_STORM_ADD
	return rules


## A new expedition for [param special] (DAILY with [param date], or a
## challenge route's id). Null if [param special] is neither.
## [param seed_override] (>= 0) climbs another mountain with the same rules
## (only the balance report uses it: special_report.gd).
static func make(base: ExpeditionConfig, special: StringName, date: String = "", seed_override: int = -1) -> ExpeditionState:
	var seed := 0
	var grade := 0
	var kit: StringName = Unlocks.STARTER_KIT
	if is_daily(special):
		if date == "":
			date = DailyClimb.today()
		seed = DailyClimb.seed_for(date)
		kit = DailyClimb.kit_for(date)
	elif ChallengeRoutes.is_route(special):
		var r := ChallengeRoutes.route(special)
		seed = ChallengeRoutes.seed_of(r)
		grade = int(r.grade)
		kit = StringName(r.kit)
	else:
		return null
	if seed_override >= 0:
		seed = seed_override
	var deck := PlayerDeck.from_preset(Unlocks.kit_preset(kit))
	if is_daily(special):
		DailyClimb.apply_deck(deck, date)
	else:
		ChallengeRoutes.apply_deck(deck, special)
	var e := ExpeditionState.create(config_for(base, special, date), seed, deck)
	e.grade = grade
	e.kit = kit
	e.base_config = base
	e.special = special
	e.daily_date = date if is_daily(special) else ""
	return e


## "Daily Climb · 24 December" or "Challenge · Free Solo" ("" for a normal run).
static func label(e: ExpeditionState) -> String:
	if e == null:
		return ""
	if is_daily(e.special):
		return "Daily Climb · %s" % DailyClimb.pretty(e.daily_date)
	var r := ChallengeRoutes.route(e.special)
	if not r.is_empty():
		return "Challenge · %s" % String(r.name)
	return ""


## The cards rewards and traders offer on a run: [param all] (every card)
## held back to what [param profile] has opened, as on any run, except on
## the Daily Climb, which offers what a new profile has open, so that the
## same mountain deals the same offers to everyone that day. Free Solo
## also drops equipment (filter_pool).
static func card_pool(all: CardPool, profile: PlayerProfile, special: StringName) -> CardPool:
	var who := PlayerProfile.new() if is_daily(special) else profile
	return filter_pool(Unlocks.filter_pool(all, who), special)


## The card pool for a special run: [param pool] without equipment for
## Free Solo, else [param pool] itself.
static func filter_pool(pool: CardPool, special: StringName) -> CardPool:
	if not ChallengeRoutes.no_equipment(special) or pool == null:
		return pool
	var open: Array[CardDefinition] = []
	for c in pool.cards:
		if not c.is_equipment():
			open.append(c)
	var out := CardPool.from_cards(open)
	out.fallback = pool.fallback if pool.fallback != null else pool
	return out
