class_name DailyClimb
extends RefCounted
## The Daily Climb (Stage 9, "something new today", 24 Dec 2026): one
## mountain a calendar day, the same for everyone on that day, with the
## starter kit at Grade 0 and two gentle twists picked from the date. Like
## Slay the Spire's Daily Climb, but with nothing to lose: it can be
## climbed as often as you like, the best score of the day is kept, the
## profile counts how many were played (never "days in a row"), and
## missing a day costs nothing.
##
## Everything here comes from the local date alone (no clock, no network):
## the seed (seed_for), the twists (twists_for) and the gift card. A twist
## only changes numbers in a copy of the config (like DifficultyGrades) or
## the starting deck, through existing rules: map weights, camp and cache
## numbers, the starting Grip, Supplies, a borrowed kit or a card added.
##
## The twists sit in a fixed ring (TWISTS) and day d takes entries 2d and
## 2d + 1 of it (mod its size). With an odd count every neighbouring pair
## comes up once in TWISTS.size() days and no twist is used two days
## running. Neighbours in the ring are chosen to sit well together.

## "YYYY-MM-DD" of the local date today.
static func today() -> String:
	var d := Time.get_date_dict_from_system()
	return date_key(int(d.year), int(d.month), int(d.day))


static func date_key(year: int, month: int, day: int) -> String:
	return "%04d-%02d-%02d" % [year, month, day]


## Whole days since 1970-01-01 for "YYYY-MM-DD" (-1 if it can't be read).
static func day_number(date: String) -> int:
	var parts := date.split("-")
	if parts.size() != 3 or not parts[0].is_valid_int() or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return -1
	var unix := Time.get_unix_time_from_datetime_dict({"year": int(parts[0]), "month": int(parts[1]), "day": int(parts[2]), "hour": 0, "minute": 0, "second": 0})
	return int(floor(unix / 86400.0))


## "24 December" for "2026-12-24".
static func pretty(date: String) -> String:
	const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
	var parts := date.split("-")
	if parts.size() != 3:
		return date
	return "%d %s" % [int(parts[2]), MONTHS[clampi(int(parts[1]) - 1, 0, 11)]]


## The mountain's seed for [param date]: the same for everyone that day.
## Plain arithmetic (no engine hash), so it never changes between builds.
static func seed_for(date: String) -> int:
	var d := maxi(day_number(date), 0)
	return posmod(d * 7919 + 104729, 1000000)


## The twists, in their ring. Each: id, name, text (shown before you
## start), and what it changes (apply_twist). PROPOSAL numbers.
const TWISTS: Array[Dictionary] = [
	{"id": &"prues_day", "name": "Prue's Day", "text": "Prue's out on every trail: traders turn up three times as often."},
	{"id": &"gift", "name": "A Gift from Mags", "text": "Mags slips a card into your pack: %s joins your climbing deck."},
	{"id": &"long_light", "name": "Long Light", "text": "Long days: walks between route points restore %d Stamina, not %d."},
	{"id": &"borrow_alpinist", "name": "Borrowed Rack", "text": "Dez lends you their rack: you start with the Alpinist kit."},
	{"id": &"full_pockets", "name": "Full Pockets", "text": "You set out with %d Supplies more."},
	{"id": &"hard_rock", "name": "Hard Rock", "text": "Technical climbs come twice as often (and pay a rare card)."},
	{"id": &"warm_camps", "name": "Warm Camps", "text": "Hennie's lit every fire: rest camps restore %d Grip, not %d."},
	{"id": &"cold_snap", "name": "Cold Snap", "text": "You start with %d Grip, not %d, but with %d Supplies more for the cold."},
	{"id": &"curious", "name": "Curious Mountain", "text": "\"?\" stops come twice as often."},
	{"id": &"borrow_purse", "name": "Prue's Purse", "text": "Prue fronts you a purse: you start with the Trader's Purse kit."},
	{"id": &"rich_caches", "name": "Rich Caches", "text": "Supply caches hold %d Supplies, not %d."},
]

const SHOP_SCALE := 3.0
const TECHNICAL_SCALE := 2.0
const EVENT_SCALE := 2.0
const TRAIL_ADD := 10
const POCKET_SUPPLIES := 60
const CAMP_GRIP_ADD := 15
const COLD_GRIP_LOSS := 10
const COLD_SUPPLIES := 50
const CACHE_SUPPLY_SCALE := 2.0
## The gift twist's card, one per day from these (open from the start,
## active cards, so they go straight into any kit's climbing deck).
## v0.3 runs: the gift is one of these climbing cards (open to every kit).
const PITCH_GIFT_CARDS: Array[StringName] = [&"lunge", &"heel_hook", &"read_the_route", &"shake_out", &"smear", &"rest_step"]
## v0.3 Long Light: each walk between route points gives this much Grip back.
const PITCH_TRAIL_GRIP := 1
## v0.3 Warm Camps: rest camps give back this much more of your most Grip.
const PITCH_CAMP_ADD := 0.15
## v0.3 Cold Snap: you start this much below your most Grip.
const PITCH_COLD_GRIP := 10
const GIFT_CARDS: Array[StringName] = [&"big_push", &"dyno", &"bolt_anchor", &"read_the_rock", &"death_grip", &"shake_out"]


## For the balance study only (scripts/debug/daily_study.gd): when set,
## every day has exactly these twist ids ([] = no twists, null = normal).
static var force_twists = null


## The twists of [param date], two of them, in ring order.
static func twists_for(date: String) -> Array[Dictionary]:
	if force_twists != null:
		var forced: Array[Dictionary] = []
		for t in TWISTS:
			if StringName(t.id) in force_twists:
				forced.append(t)
		return forced
	var d := maxi(day_number(date), 0)
	var n := TWISTS.size()
	return [TWISTS[posmod(2 * d, n)], TWISTS[posmod(2 * d + 1, n)]]


static func twist_ids(date: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for t in twists_for(date):
		out.append(StringName(t.id))
	return out


## The card the gift twist gives on [param date] (whether or not it's one
## of that day's twists).
static func gift_card(date: String) -> StringName:
	var d := maxi(day_number(date), 0)
	return GIFT_CARDS[posmod(d * 5 + 3, GIFT_CARDS.size())]


## The v0.3 gift card for [param date].
static func pitch_gift_card(date: String) -> StringName:
	var d := maxi(day_number(date), 0)
	return PITCH_GIFT_CARDS[posmod(d * 5 + 3, PITCH_GIFT_CARDS.size())]


## What twist [param t] says in a v0.3 run ("" = the v0.2 words still hold).
static func pitch_twist_text(t: Dictionary, date: String) -> String:
	match StringName(t.id):
		&"gift":
			return "Mags slips a card into your pack: %s joins your climbing deck." % PitchCardLibrary.make(pitch_gift_card(date)).title
		&"long_light":
			return "Long days: every walk between route points gives you %d Grip back." % PITCH_TRAIL_GRIP
		&"warm_camps":
			return "Hennie's lit every fire: rest camps give back %d%% more of your most Grip." % roundi(PITCH_CAMP_ADD * 100.0)
		&"cold_snap":
			return "You start %d Grip below your most, but with %d Supplies more for the cold." % [PITCH_COLD_GRIP, COLD_SUPPLIES]
		&"hard_rock":
			return "Storm pitches come twice as often, and each one ends in a gear pick."
		&"prues_day":
			return "Prue's out on every trail: her stall turns up three times as often."
	return ""


## The kit for [param date]: the starter unless a twist lends another.
static func kit_for(date: String) -> StringName:
	var ids := twist_ids(date)
	if ids.has(&"borrow_alpinist"):
		return &"alpinist"
	if ids.has(&"borrow_purse"):
		return &"traders_purse"
	return Unlocks.STARTER_KIT


## What twist [param t] says, with its numbers from [param base] (the
## untouched config) and the day's gift card.
static func twist_text(t: Dictionary, base: ExpeditionConfig, date: String) -> String:
	if ExpeditionGame.use_pitch and pitch_twist_text(t, date) != "":
		return pitch_twist_text(t, date)
	var text := String(t.text)
	match StringName(t.id):
		&"gift":
			var c := Unlocks._full_pool().get_card(gift_card(date))
			return text % (c.display_name if c != null else String(gift_card(date)))
		&"long_light":
			return text % [base.trail_stamina + TRAIL_ADD, base.trail_stamina]
		&"full_pockets":
			return text % POCKET_SUPPLIES
		&"warm_camps":
			return text % [base.rest_camp_grip + CAMP_GRIP_ADD, base.rest_camp_grip]
		&"cold_snap":
			return text % [base.start_grip - COLD_GRIP_LOSS, base.start_grip, COLD_SUPPLIES]
		&"rich_caches":
			return text % [roundi(base.supply_cache_supplies * CACHE_SUPPLY_SCALE), base.supply_cache_supplies]
	return text


## "Prue's Day: Prue's out on every trail..." lines for [param date].
static func rules_text(base: ExpeditionConfig, date: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for t in twists_for(date):
		out.append("%s: %s" % [t.name, twist_text(t, base, date)])
	return out


## "Prue's Day and Long Light".
static func twist_names(date: String) -> String:
	var names: PackedStringArray = []
	for t in twists_for(date):
		names.append(String(t.name))
	return " and ".join(names)


## A copy of [param base] with [param date]'s twists on the numbers.
static func apply_config(base: ExpeditionConfig, date: String) -> ExpeditionConfig:
	var c := SpecialRuns.copy_config(base)
	for id in twist_ids(date):
		match id:
			&"prues_day":
				for a in c.acts:
					a.weight_shop *= SHOP_SCALE
			&"hard_rock":
				for a in c.acts:
					a.weight_technical *= TECHNICAL_SCALE
			&"curious":
				for a in c.acts:
					a.weight_event *= EVENT_SCALE
			&"long_light":
				c.trail_stamina = base.trail_stamina + TRAIL_ADD
			&"warm_camps":
				c.rest_camp_grip = base.rest_camp_grip + CAMP_GRIP_ADD
			&"cold_snap":
				c.start_grip = base.start_grip - COLD_GRIP_LOSS
			&"rich_caches":
				c.supply_cache_supplies = roundi(base.supply_cache_supplies * CACHE_SUPPLY_SCALE)
	return c


## [param deck] (the day's kit) with [param date]'s twists on it.
static func apply_deck(deck: PlayerDeck, date: String) -> void:
	for id in twist_ids(date):
		match id:
			&"gift":
				var c := Unlocks._full_pool().get_card(gift_card(date))
				if c != null:
					deck.add_card(c)
			&"full_pockets":
				deck.add_supplies(POCKET_SUPPLIES)
			&"cold_snap":
				deck.add_supplies(COLD_SUPPLIES)
