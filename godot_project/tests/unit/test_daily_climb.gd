extends "res://tests/test_case.gd"
## Stage 9, something new today (24 Dec 2026): the Daily Climb (DailyClimb:
## the date's seed and twists, the best score per day) and the named
## challenge routes (ChallengeRoutes: the unlock chain and each route's
## rules), both made by SpecialRuns. Uses test files in user://.

const CONFIG := "res://resources/expedition/expedition_config.tres"
const PROFILE := "user://test_daily_climb_profile.json"
const SAVE := "user://test_daily_climb_run.json"


func _config() -> ExpeditionConfig:
	return load(CONFIG)


func _fresh_profile() -> PlayerProfile:
	PlayerProfile.path = PROFILE
	PlayerProfile.delete()
	return PlayerProfile.current()


func _done() -> void:
	PlayerProfile.delete()
	PlayerProfile.path = PlayerProfile.PATH
	PlayerProfile.reset_cache()


## The date [param days] after 2026-12-24.
func _date(days: int) -> String:
	var unix := Time.get_unix_time_from_datetime_dict({"year": 2026, "month": 12, "day": 24, "hour": 0, "minute": 0, "second": 0}) + days * 86400
	var d := Time.get_date_dict_from_unix_time(int(unix))
	return DailyClimb.date_key(int(d.year), int(d.month), int(d.day))


## The first date from 2026-12-24 on whose twists include [param id].
func _date_with(id: StringName) -> String:
	for i in 60:
		if DailyClimb.twist_ids(_date(i)).has(id):
			return _date(i)
	return ""


func _finished(e: ExpeditionState, score: int, won: bool) -> ExpeditionState:
	e.score = score
	e.status = ExpeditionState.Status.WON if won else ExpeditionState.Status.LOST
	return e


# ---- The date's seed and twists -----------------------------------------------------------

func test_the_same_day_gives_the_same_mountain_and_twists() -> void:
	var a := DailyClimb.seed_for("2026-12-24")
	assert_eq(DailyClimb.seed_for("2026-12-24"), a, "the same date, the same seed")
	assert_eq(DailyClimb.twist_ids("2026-12-24"), DailyClimb.twist_ids("2026-12-24"), "the same date, the same twists")
	assert_eq(DailyClimb.gift_card("2026-12-24"), DailyClimb.gift_card("2026-12-24"), "the same gift card")
	var cfg := _config()
	var e1 := SpecialRuns.make(cfg, SpecialRuns.DAILY, "2026-12-24")
	var e2 := SpecialRuns.make(cfg, SpecialRuns.DAILY, "2026-12-24")
	assert_eq(e1.seed, a, "the run climbs the date's mountain")
	assert_eq(e1.map.nodes.size(), e2.map.nodes.size(), "two players get the same map")
	var kinds1 := e1.map.nodes.map(func(n: MapNode) -> int: return n.kind)
	var kinds2 := e2.map.nodes.map(func(n: MapNode) -> int: return n.kind)
	assert_eq(kinds1, kinds2, "stop for stop")
	assert_eq(e1.deck.to_dict(), e2.deck.to_dict(), "and the same deck")
	assert_true(a >= 0 and a < 1000000, "a seed like the others (%d)" % a)


func test_a_different_day_gives_a_different_mountain_and_no_twist_two_days_running() -> void:
	var seeds := {}
	for i in 60:
		var d := _date(i)
		seeds[DailyClimb.seed_for(d)] = true
		var today := DailyClimb.twist_ids(d)
		var tomorrow := DailyClimb.twist_ids(_date(i + 1))
		assert_eq(today.size(), 2, "two twists a day")
		assert_true(today[0] != today[1], "two different twists on %s" % d)
		for t in today:
			assert_false(tomorrow.has(t), "%s isn't used two days running (%s)" % [t, d])
		var kits := 0
		for t in today:
			if t in [&"borrow_alpinist", &"borrow_purse"]:
				kits += 1
		assert_true(kits <= 1, "at most one borrowed kit a day (%s)" % d)
	assert_eq(seeds.size(), 60, "sixty days, sixty mountains")
	assert_true(DailyClimb.seed_for("2026-12-24") != DailyClimb.seed_for("2026-12-25"), "the next day differs")
	assert_true(DailyClimb.twist_ids("2026-12-24") != DailyClimb.twist_ids("2026-12-25"), "and has other twists")


func test_every_twist_comes_up_and_reads_with_its_numbers() -> void:
	var cfg := _config()
	var seen := {}
	for i in DailyClimb.TWISTS.size():
		for t in DailyClimb.twist_ids(_date(i)):
			seen[t] = true
	assert_eq(seen.size(), DailyClimb.TWISTS.size(), "every twist comes up within %d days" % DailyClimb.TWISTS.size())
	for t in DailyClimb.TWISTS:
		var text := DailyClimb.twist_text(t, cfg, "2026-12-24")
		assert_false(text.contains("%d") or text.contains("%s"), "%s's text has its numbers: %s" % [t.id, text])
		assert_true(String(t.name) != "", "%s has a name" % t.id)
	var gift_name := PitchCardLibrary.make(DailyClimb.pitch_gift_card("2026-12-24")).title if ExpeditionGame.use_pitch else Unlocks._full_pool().get_card(DailyClimb.gift_card("2026-12-24")).display_name
	assert_true(DailyClimb.twist_text(DailyClimb.TWISTS[1], cfg, "2026-12-24").contains(gift_name), "the gift names its card")
	assert_eq(DailyClimb.day_number("2026-12-25") - DailyClimb.day_number("2026-12-24"), 1, "days count in ones")
	assert_eq(DailyClimb.day_number("2027-01-01") - DailyClimb.day_number("2026-12-31"), 1, "over the new year too")
	assert_eq(DailyClimb.day_number("not a date"), -1, "a broken date is caught")
	assert_eq(DailyClimb.pretty("2026-12-24"), "24 December")
	assert_eq(DailyClimb.today().length(), 10, "today is YYYY-MM-DD")


func test_each_twist_changes_what_it_says() -> void:
	var cfg := _config()
	var pool := Unlocks._full_pool()
	var expect := {
		&"prues_day": func(c: ExpeditionConfig, e: ExpeditionState) -> bool: return is_equal_approx(c.acts[0].weight_shop, cfg.acts[0].weight_shop * DailyClimb.SHOP_SCALE),
		&"hard_rock": func(c: ExpeditionConfig, e: ExpeditionState) -> bool: return is_equal_approx(c.acts[1].weight_technical, cfg.acts[1].weight_technical * DailyClimb.TECHNICAL_SCALE),
		&"curious": func(c: ExpeditionConfig, e: ExpeditionState) -> bool: return is_equal_approx(c.acts[2].weight_event, cfg.acts[2].weight_event * DailyClimb.EVENT_SCALE),
		&"long_light": func(c: ExpeditionConfig, e: ExpeditionState) -> bool: return c.trail_stamina == cfg.trail_stamina + DailyClimb.TRAIL_ADD,
		&"warm_camps": func(c: ExpeditionConfig, e: ExpeditionState) -> bool: return c.rest_camp_grip == cfg.rest_camp_grip + DailyClimb.CAMP_GRIP_ADD,
		&"cold_snap": func(c: ExpeditionConfig, e: ExpeditionState) -> bool: return e.max_grip == cfg.start_grip - DailyClimb.COLD_GRIP_LOSS and e.deck.supplies >= DailyClimb.COLD_SUPPLIES,
		&"rich_caches": func(c: ExpeditionConfig, e: ExpeditionState) -> bool: return c.supply_cache_supplies == roundi(cfg.supply_cache_supplies * DailyClimb.CACHE_SUPPLY_SCALE),
		&"full_pockets": func(c: ExpeditionConfig, e: ExpeditionState) -> bool: return e.deck.supplies >= DailyClimb.POCKET_SUPPLIES,
		&"borrow_alpinist": func(c: ExpeditionConfig, e: ExpeditionState) -> bool: return e.kit == &"alpinist" and e.deck.owns(pool.get_card(&"approach_shoes")),
		&"borrow_purse": func(c: ExpeditionConfig, e: ExpeditionState) -> bool: return e.kit == &"traders_purse",
		&"gift": func(c: ExpeditionConfig, e: ExpeditionState) -> bool: return e.deck.actives.any(func(card: CardDefinition) -> bool: return card.id == DailyClimb.gift_card(e.daily_date)),
	}
	assert_eq(expect.size(), DailyClimb.TWISTS.size(), "every twist is checked")
	for id in expect:
		var d := _date_with(id)
		assert_true(d != "", "%s comes up" % id)
		if d == "":
			continue
		var e := SpecialRuns.make(cfg, SpecialRuns.DAILY, d)
		assert_true((expect[id] as Callable).call(e.config, e), "%s does what it says (on %s)" % [id, d])
		assert_true(e.deck.validate().is_empty(), "%s leaves a valid deck: %s" % [id, str(e.deck.validate())])
	# The game's own config is never touched.
	var fresh: ExpeditionConfig = load(CONFIG)
	assert_eq(fresh.trail_stamina, 20, "the base trail Stamina is unchanged")
	assert_eq(fresh.rest_camp_grip, 30, "the base rest camp is unchanged")
	assert_eq(fresh.start_grip, 100, "the base Grip is unchanged")


func test_a_daily_climb_is_grade_0_with_the_starter_unless_a_twist_lends_a_kit() -> void:
	var cfg := _config()
	for i in 22:
		var d := _date(i)
		var e := SpecialRuns.make(cfg, SpecialRuns.DAILY, d)
		assert_eq(e.grade, 0, "Grade 0 (%s)" % d)
		assert_eq(e.special, SpecialRuns.DAILY, "it knows it's the Daily Climb")
		assert_eq(e.daily_date, d, "and for which day")
		var ids := DailyClimb.twist_ids(d)
		if not ids.has(&"borrow_alpinist") and not ids.has(&"borrow_purse"):
			assert_eq(e.kit, Unlocks.STARTER_KIT, "the starter kit (%s)" % d)
	assert_eq(SpecialRuns.label(SpecialRuns.make(cfg, SpecialRuns.DAILY, "2026-12-24")), "Daily Climb · 24 December")


# ---- The best score per day ----------------------------------------------------------------

func test_the_best_score_of_each_day_is_kept_and_plays_are_counted() -> void:
	var p := _fresh_profile()
	assert_eq(p.best_daily("2026-12-24"), -1, "nothing yet")
	var first := p.record_daily("2026-12-24", 9000)
	assert_true(bool(first.best) and int(first.before) == -1, "the day's first score is its best")
	var lower := p.record_daily("2026-12-24", 7000)
	assert_false(bool(lower.best), "a lower score isn't a best")
	assert_eq(int(lower.before), 9000, "it knows the best it didn't beat")
	assert_eq(p.best_daily("2026-12-24"), 9000, "the best stands")
	var higher := p.record_daily("2026-12-24", 12500)
	assert_true(bool(higher.best) and int(higher.before) == 9000, "a higher score is the new best")
	assert_eq(p.best_daily("2026-12-24"), 12500)
	p.record_daily("2026-12-25", 3000)
	assert_eq(p.best_daily("2026-12-25"), 3000, "each day keeps its own best")
	assert_eq(p.best_daily_ever(), 12500, "the best on any day")
	assert_eq(p.daily_played, 4, "every Daily Climb counts as played")
	PlayerProfile.reset_cache()
	var back := PlayerProfile.current()
	assert_eq(back.best_daily("2026-12-24"), 12500, "saved")
	assert_eq(back.daily_played, 4, "the count is saved")
	var keys: Array = back.to_dict().keys()
	for k in keys:
		assert_false(String(k).contains("streak") or String(k).contains("in_a_row"), "no streak is kept (%s)" % k)
	_done()


func test_a_v03_summit_chalks_its_climbing_cards() -> void:
	var p := _fresh_profile()
	var e := RunSetup.make(_config(), 9, 2, &"alpinist")
	e.begin_pitch_run()
	e.add_climb_card(&"send_it")
	p.record_run(_finished(e, 20000, true))
	assert_eq(p.pitch_card_grade(&"flash"), 2, "the kit card keeps the grade")
	assert_eq(p.pitch_card_grade(&"send_it"), 2, "and a card picked on the way")
	assert_eq(p.pitch_card_grade(&"lunge"), -1, "a card not in the deck has no mark")
	var old := ExpeditionGame.use_pitch
	ExpeditionGame.use_pitch = true
	assert_eq(p.cards_marked(), PitchCardLibrary.starter_counts(&"alpinist").size() + 1, "the v0.3 count counts v0.3 cards")
	assert_true(LadderPanel.cards_text(p).ends_with("of %d" % LadderPanel.card_total()))
	ExpeditionGame.use_pitch = old
	_done()


func test_a_finished_daily_climb_is_recorded_for_its_own_day() -> void:
	var p := _fresh_profile()
	var e := _finished(SpecialRuns.make(_config(), SpecialRuns.DAILY, "2026-12-24"), 8400, false)
	var news := p.record_run(e)
	assert_eq(p.best_daily("2026-12-24"), 8400, "the run's date gets its score")
	assert_eq(p.daily_played, 1, "one played")
	assert_eq(String(p.last_daily.date), "2026-12-24", "the end screen can say which day")
	assert_true(bool(p.last_daily.best), "and that it was the day's best")
	assert_eq(p.runs_finished, 1, "it counts as a run")
	assert_eq(p.lifetime_score, 8400, "it goes on the chalk line")
	assert_eq(String(p.recent[0].special), "daily", "the Summit Log knows it was a Daily Climb")
	assert_false(news.any(func(u: Dictionary) -> bool: return String(u.kind) == "challenge"), "no challenge news")
	# A summit on the Daily Climb counts as a Grade 0 summit.
	var won := _finished(SpecialRuns.make(_config(), SpecialRuns.DAILY, "2026-12-24"), 20000, true)
	p.record_run(won)
	assert_eq(p.highest_grade, 1, "a Daily Climb summit opens Grade 1 like a Grade 0 summit")
	assert_eq(p.best_summit_grade, 0, "at Grade 0")
	assert_eq(p.best_daily("2026-12-24"), 20000, "the new best")
	_done()


# ---- Challenge routes ----------------------------------------------------------------------

func test_challenge_routes_open_one_after_another() -> void:
	var p := _fresh_profile()
	var routes := ChallengeRoutes.ROUTES
	assert_true(routes.size() >= 6 and routes.size() <= 8, "six to eight routes (%d)" % routes.size())
	for r in routes:
		assert_false(ChallengeRoutes.is_open(r.id, p), "%s is shut before any summit" % r.id)
	assert_eq(ChallengeRoutes.lock_text(routes[0].id, p), "Opens with your first summit.")
	p.summits = 1
	assert_true(ChallengeRoutes.is_open(routes[0].id, p), "the first opens with the first summit")
	assert_false(ChallengeRoutes.is_open(routes[1].id, p), "the second waits for the first")
	assert_true(ChallengeRoutes.lock_text(routes[1].id, p).contains(String(routes[0].name)), "and says so")
	for i in routes.size():
		var e := _finished(SpecialRuns.make(_config(), routes[i].id), 15000, false)
		p.record_run(e, false)
		assert_false(ChallengeRoutes.is_done(routes[i].id, p), "a fall doesn't tick %s" % routes[i].id)
		var won := _finished(SpecialRuns.make(_config(), routes[i].id), 30000, true)
		var news := p.record_run(won, false)
		assert_true(ChallengeRoutes.is_done(routes[i].id, p), "a summit ticks %s" % routes[i].id)
		var said := news.filter(func(u: Dictionary) -> bool: return String(u.kind) == "challenge")
		assert_eq(said.size(), 1, "the end screen turns it over (%s)" % routes[i].id)
		if i + 1 < routes.size():
			assert_true(ChallengeRoutes.is_open(routes[i + 1].id, p), "%s opens %s" % [routes[i].id, routes[i + 1].id])
			assert_true(String(said[0].text).contains(String(routes[i + 1].name)), "and names it")
		var again := p.record_run(_finished(SpecialRuns.make(_config(), routes[i].id), 30000, true), false)
		assert_false(again.any(func(u: Dictionary) -> bool: return String(u.kind) == "challenge"), "a second summit ticks nothing new")
	assert_eq(ChallengeRoutes.done_count(p), routes.size(), "every route ticked")
	p.save()
	PlayerProfile.reset_cache()
	assert_eq(PlayerProfile.current().challenges_done.size(), routes.size(), "the ticks are saved")
	# Big Wall Only plays Grade 3's rules but counts as Grade 0 on the ladder.
	assert_true(p.highest_grade <= 1, "no challenge summit opened a grade past Grade 1 (%d)" % p.highest_grade)
	# Stage 8's kit ladders: a route counts as a Grade 0 summit with its kit.
	for kit in [&"starter", &"traders_purse", &"big_wall", &"alpinist"]:
		assert_true(p.kit_top_grade(kit) <= 1, "no route opened past Grade I for %s (%d)" % [kit, p.kit_top_grade(kit)])
	assert_true(p.kit_summits.get("big_wall", []).has(0), "Big Wall Only ticks the Big Wall kit at Grade 0")
	assert_false(p.kit_summits.get("big_wall", []).has(3), "not at Grade 3")
	for f in p.card_grades:
		assert_eq(int(p.card_grades[f]), 0, "route summits mark cards at Grade 0 (%s)" % f)
	_done()


func test_each_challenge_route_has_its_rule_kit_and_mountain() -> void:
	var cfg := _config()
	var pool := Unlocks._full_pool()
	var ids := {}
	for r in ChallengeRoutes.ROUTES:
		ids[r.id] = true
		var e := SpecialRuns.make(cfg, r.id)
		assert_eq(e.seed, ChallengeRoutes.seed_of(r), "%s climbs its own mountain" % r.id)
		assert_eq(e.kit, StringName(r.kit), "%s starts with its kit" % r.id)
		assert_eq(e.grade, int(r.grade), "%s at its grade" % r.id)
		assert_eq(e.special, StringName(r.id), "%s knows what it is" % r.id)
		assert_eq(e.map.crux_ids.size(), 3, "%s's mountain has all three acts" % r.id)
		assert_true(Unlocks.KITS.has(StringName(r.kit)), "%s's kit exists" % r.id)
		assert_false(ChallengeRoutes.rule_text(r).contains("%"), "%s's rule has its numbers" % r.id)
		assert_true(String(r.line) != "" and String(r.who) != "", "%s has a line and a writer" % r.id)
		assert_eq(SpecialRuns.make(cfg, r.id).map.nodes.size(), e.map.nodes.size(), "%s is the same every time" % r.id)
		assert_eq(SpecialRuns.label(e), "Challenge · %s" % String(r.name))
	assert_eq(ids.size(), ChallengeRoutes.ROUTES.size(), "no two routes share an id")
	# Prue's Run: traders four times as often, caches with no Supplies.
	var prue := SpecialRuns.make(cfg, &"prues_run")
	assert_true(is_equal_approx(prue.config.acts[0].weight_shop, cfg.acts[0].weight_shop * ChallengeRoutes.PRUE_SHOP_SCALE), "Prue's Run: more traders")
	assert_eq(prue.config.supply_cache_supplies, 0, "Prue's Run: caches hold no Supplies")
	var shops := prue.map.nodes.filter(func(n: MapNode) -> bool: return n.kind == MapNode.Kind.SHOP).size()
	var normal_shops := RunSetup.make(cfg, int(ChallengeRoutes.route(&"prues_run").seed)).map.nodes.filter(func(n: MapNode) -> bool: return n.kind == MapNode.Kind.SHOP).size()
	assert_true(shops > normal_shops, "Prue's Run has more traders than the same mountain plain (%d, %d)" % [shops, normal_shops])
	# Lean Season: no caches at all.
	var lean := SpecialRuns.make(cfg, &"lean_season")
	assert_false(lean.map.nodes.any(func(n: MapNode) -> bool: return n.kind == MapNode.Kind.SUPPLY_CACHE), "Lean Season: no supply caches")
	# The Long Haul: no Stamina on the trail, camps twice as good.
	var haul := SpecialRuns.make(cfg, &"long_haul")
	assert_eq(haul.config.trail_stamina, 0, "The Long Haul: walks restore nothing")
	assert_eq(haul.config.rest_camp_grip, cfg.rest_camp_grip * 2, "rest camps: twice the Grip")
	assert_eq(haul.config.rest_camp_stamina, cfg.rest_camp_stamina * 2, "and twice the Stamina")
	# Free Solo: no equipment, more Grip, and no equipment offered.
	var solo := SpecialRuns.make(cfg, &"free_solo")
	assert_eq(solo.deck.equipment_count(), 0, "Free Solo: no equipment")
	assert_false(solo.deck.owned.any(func(c: CardDefinition) -> bool: return c.is_equipment()), "none on the bench either")
	assert_eq(solo.max_grip, cfg.start_grip + ChallengeRoutes.FREE_SOLO_GRIP, "Free Solo: more Grip")
	var solo_pool := SpecialRuns.filter_pool(pool, &"free_solo")
	assert_false(solo_pool.cards.any(func(c: CardDefinition) -> bool: return c.is_equipment()), "rewards and traders offer no equipment")
	assert_true(solo_pool.get_card(&"summiteers_watch") != null, "but a saved card is still found by id")
	assert_eq(SpecialRuns.filter_pool(pool, &"lean_season"), pool, "other routes keep the whole pool")
	# Storm Front: Grade 7's hazards only.
	var storm := SpecialRuns.make(cfg, &"storm_front")
	assert_eq(storm.config.acts[0].hazard_add, cfg.acts[0].hazard_add + DifficultyGrades.HAZARD_ADD, "Storm Front: harder hazards")
	assert_eq(storm.config.start_grip, cfg.start_grip, "and nothing else of Grade 7")
	assert_true(is_equal_approx(storm.config.acts[0].target_factor, cfg.acts[0].target_factor), "the targets are as usual")
	# Big Wall Only: Grade 3's rules with the Big Wall kit.
	var wall := SpecialRuns.make(cfg, &"big_wall_only")
	assert_eq(wall.config.start_grip, cfg.start_grip - DifficultyGrades.GRIP_LOSS, "Big Wall Only: Cold hands")
	assert_eq(wall.config.trail_stamina, roundi(cfg.trail_stamina * DifficultyGrades.TRAIL_SCALE), "and Short trails")
	assert_eq(PlayerProfile.ladder_grade_of(wall), 0, "but it's Grade 0 on the ladder")
	# Glass Grip.
	var glass := SpecialRuns.make(cfg, &"glass_grip")
	assert_eq(glass.max_grip, ChallengeRoutes.GLASS_GRIP, "Glass Grip: 60 Grip, top")
	assert_eq(glass.grip, ChallengeRoutes.GLASS_GRIP, "and at the start")
	# Nothing leaks into the game's own config.
	var fresh: ExpeditionConfig = load(CONFIG)
	assert_eq(fresh.start_grip, 100, "the base Grip is unchanged")
	assert_eq(fresh.supply_cache_supplies, 20, "the base caches are unchanged")
	assert_eq(fresh.acts[0].hazard_add, cfg.acts[0].hazard_add, "the base hazards are unchanged")


func test_a_saved_daily_climb_or_route_loads_with_its_rules() -> void:
	var cfg := _config()
	RunSave.path = SAVE
	var d := _date_with(&"warm_camps")
	var daily := SpecialRuns.make(cfg, SpecialRuns.DAILY, d)
	assert_true(RunSave.save(daily, RunStats.begin(daily)), "a Daily Climb saves")
	var back: Dictionary = RunSave.load_run(cfg)
	assert_false(back.is_empty(), "and loads")
	if not back.is_empty():
		var e: ExpeditionState = back.expedition
		assert_eq(e.special, SpecialRuns.DAILY, "still the Daily Climb")
		assert_eq(e.daily_date, d, "for its own day")
		assert_eq(e.config.rest_camp_grip, cfg.rest_camp_grip + DailyClimb.CAMP_GRIP_ADD, "with its twist on the rules")
		assert_eq(e.deck.to_dict(), daily.deck.to_dict(), "and its deck")
		assert_true(RunSave.describe(e).begins_with("Daily Climb"), "Load save says what it is: %s" % RunSave.describe(e))
	var glass := SpecialRuns.make(cfg, &"glass_grip")
	RunSave.save(glass, RunStats.begin(glass))
	back = RunSave.load_run(cfg)
	if not back.is_empty():
		var g: ExpeditionState = back.expedition
		assert_eq(g.special, &"glass_grip", "a route loads as that route")
		assert_eq(g.config.start_grip, ChallengeRoutes.GLASS_GRIP, "with its rule")
		assert_eq(g.max_grip, ChallengeRoutes.GLASS_GRIP, "and its Grip")
	var wall := SpecialRuns.make(cfg, &"big_wall_only")
	RunSave.save(wall, RunStats.begin(wall))
	back = RunSave.load_run(cfg)
	if not back.is_empty():
		var w: ExpeditionState = back.expedition
		assert_eq(w.grade, 3, "Big Wall Only keeps its grade")
		assert_eq(w.config.trail_stamina, wall.config.trail_stamina, "and its grade's rules")
	RunSave.delete()
	RunSave.path = RunSave.PATH


func test_a_normal_run_is_unchanged() -> void:
	var cfg := _config()
	var e := RunSetup.make(cfg, 7, 2, &"alpinist")
	assert_eq(e.special, &"", "a run from Choose your climb is no special run")
	assert_eq(SpecialRuns.label(e), "")
	assert_eq(SpecialRuns.config_for(cfg, &""), cfg, "and plays on the config as given")
	assert_eq(PlayerProfile.ladder_grade_of(e), 2, "its grade counts on the ladder")
	assert_true(SpecialRuns.make(cfg, &"no_such_route") == null, "an unknown route makes nothing")


func test_the_daily_climb_offers_everyone_the_same_cards() -> void:
	var all := Unlocks._full_pool()
	var veteran := PlayerProfile.new()
	veteran.lifetime_score = 10000000
	for m in Unlocks.MILESTONES:
		veteran.unlocked.append(String(m.id))
	var fresh := PlayerProfile.new()
	var ids := func(pool: CardPool) -> Array:
		var out := []
		for c in pool.cards:
			out.append(String(c.id))
		out.sort()
		return out
	var daily_vet: Array = ids.call(SpecialRuns.card_pool(all, veteran, SpecialRuns.DAILY))
	var daily_new: Array = ids.call(SpecialRuns.card_pool(all, fresh, SpecialRuns.DAILY))
	assert_eq(daily_vet, daily_new, "the Daily Climb's offers don't depend on what you've opened")
	var normal_vet: Array = ids.call(SpecialRuns.card_pool(all, veteran, &""))
	assert_true(normal_vet.size() > daily_vet.size(), "a normal run still offers what you've opened (%d, %d)" % [normal_vet.size(), daily_vet.size()])
	assert_eq(normal_vet, ids.call(Unlocks.filter_pool(all, veteran)), "a normal run's pool is as before")
	var route_vet: Array = ids.call(SpecialRuns.card_pool(all, veteran, &"lean_season"))
	assert_eq(route_vet, normal_vet, "a challenge route offers what you've opened")
	for id in DailyClimb.GIFT_CARDS:
		assert_true(daily_new.has(String(id)), "the gift card %s is open from the start" % id)


func test_every_challenge_route_can_be_summited() -> void:
	# The v0.2 climb on the routes' v0.2 mountains.
	var old := ExpeditionGame.use_pitch
	ExpeditionGame.use_pitch = false
	var cfg := _config()
	var pool := CardPool.load_all()
	for r in ChallengeRoutes.ROUTES:
		var id := StringName(r.id)
		var e := SpecialRuns.make(cfg, id)
		e = ExpeditionAutopilot.play_from(e, ExpeditionAutopilot.Policy.CAREFUL, ExpeditionAutopilot.RewardPick.BEST, SpecialRuns.card_pool(pool, null, id))
		assert_eq(e.status, ExpeditionState.Status.WON, "the careful autopilot summits %s on its own mountain" % id)
	ExpeditionGame.use_pitch = old


func test_every_challenge_route_can_be_summited_in_v03() -> void:
	# The turn-based climb on the routes' v0.3 mountains (pitch_seed).
	var old := ExpeditionGame.use_pitch
	ExpeditionGame.use_pitch = true
	var cfg := _config()
	var pool := CardPool.load_all()
	for r in ChallengeRoutes.ROUTES:
		var sim := PitchExpeditionSim.new()
		sim.pick = PitchExpeditionSim.Pick.SMART
		sim.pool = pool
		var e := SpecialRuns.make(cfg, StringName(r.id))
		sim.bot = PitchBot.new(PitchBot.Style.SKILLED, e.seed)
		sim.e = e
		e.begin_pitch_run()
		sim._run()
		assert_eq(e.status, ExpeditionState.Status.WON, "the skilled bot summits %s on its own v0.3 mountain" % r.id)
	ExpeditionGame.use_pitch = old
