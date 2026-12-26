extends "res://tests/test_case.gd"
## Runs that build on each other: grades (DifficultyGrades), unlocks and
## starting kits (Unlocks), the profile between runs (PlayerProfile) and
## the run setup (RunSetup). Uses test files in user://.


func _init() -> void:
	v02_only = true  # the v0.2 game's progression; v0.3's is in test_v03_progression.gd

const CONFIG := "res://resources/expedition/expedition_config.tres"
const PROFILE := "user://test_profile.json"
const SAVE := "user://test_progress_run_save.json"


func _config() -> ExpeditionConfig:
	return load(CONFIG)


func _fresh_profile() -> PlayerProfile:
	PlayerProfile.path = PROFILE
	PlayerProfile.delete()
	return PlayerProfile.current()


## A finished expedition: [param acts] major challenges climbed; won when
## it climbed all three.
func _finished(grade: int, acts: int, score: int = 1000, seed: int = 3, kit: StringName = &"starter") -> ExpeditionState:
	var e := RunSetup.make(_config(), seed, grade, kit)
	for i in mini(acts, e.map.crux_ids.size()):
		e.visited.append(e.map.crux_ids[i])
	e.sections_climbed = 4 + acts * 5
	e.score = score
	if acts >= e.map.crux_ids.size():
		e.status = ExpeditionState.Status.WON
	else:
		# The fall: on a climb after the last crux climbed.
		var climb := -1
		for n in e.map.nodes:
			if n.kind == MapNode.Kind.CLIMB and n.act == acts:
				climb = n.id
				break
		e.visited.append(climb)
		e.status = ExpeditionState.Status.LOST
	return e


# ---- Grades ------------------------------------------------------------------------------

func test_grade_0_is_the_game_as_it_is() -> void:
	var cfg := _config()
	assert_true(DifficultyGrades.apply(cfg, 0) == cfg, "grade 0 uses the config itself")
	var a := RunSetup.make(cfg, 11)
	var b := ExpeditionState.create(cfg, 11)
	assert_eq(a.map.describe(), b.map.describe(), "the same mountain as before")
	assert_eq(a.deck.to_dict(), b.deck.to_dict(), "the starter deck")
	assert_eq(a.grade, 0)


func test_each_grade_adds_its_rule_on_top_of_the_ones_below() -> void:
	var cfg := _config()
	var g1 := DifficultyGrades.apply(cfg, 1)
	assert_true(g1 != cfg, "a copy")
	assert_true(absf(g1.acts[0].target_factor - cfg.acts[0].target_factor * DifficultyGrades.TARGET_SCALE) < 0.001, "grade 1: targets higher")
	assert_eq(g1.start_grip, cfg.start_grip, "grade 1 keeps the start Grip")
	var g8 := DifficultyGrades.apply(cfg, 8)
	assert_eq(g8.start_grip, cfg.start_grip - DifficultyGrades.GRIP_LOSS, "grade 2+: less Grip")
	assert_eq(g8.trail_stamina, roundi(cfg.trail_stamina * DifficultyGrades.TRAIL_SCALE), "grade 3+: short trails")
	assert_eq(g8.acts[1].slip_grip, roundi(cfg.acts[1].slip_grip * DifficultyGrades.SLIP_SCALE), "grade 4+: hard slips")
	assert_eq(g8.rest_camp_grip, roundi(cfg.rest_camp_grip * DifficultyGrades.CAMP_SCALE), "grade 5+: cold camps")
	assert_eq(g8.supply_cache_supplies, roundi(cfg.supply_cache_supplies * DifficultyGrades.CACHE_SCALE), "grade 6+: scarce caches")
	assert_true(g8.acts[2].cost_scale > cfg.acts[2].cost_scale, "grade 8: heavy packs")
	assert_eq(g8.acts[0].hazard_add, cfg.acts[0].hazard_add + DifficultyGrades.HAZARD_ADD, "grade 7+: storm season")
	# The base config is never changed.
	var fresh: ExpeditionConfig = load(CONFIG)
	assert_eq(cfg.trail_stamina, fresh.trail_stamina, "the base config is untouched")
	assert_eq(cfg.acts[0].hazard_add, fresh.acts[0].hazard_add, "the base acts are untouched")


func test_every_grade_has_a_name_and_a_rule() -> void:
	assert_eq(DifficultyGrades.NAMES.size(), DifficultyGrades.MAX + 1)
	for g in DifficultyGrades.MAX + 1:
		assert_true(DifficultyGrades.rule_text(g, _config()) != "", "grade %d has rule text" % g)
	assert_eq(DifficultyGrades.rules_at(3, _config()).size(), 3, "grade 3 lists three rules")
	assert_eq(DifficultyGrades.label(2), "Grade 2 · Cold hands")


func test_a_higher_grade_still_makes_a_whole_mountain() -> void:
	for seed in [1, 7, 42]:
		var e := RunSetup.make(_config(), seed, DifficultyGrades.MAX)
		assert_eq(e.map.crux_ids.size(), 3, "seed %d: three acts" % seed)
		assert_eq(e.max_grip, _config().start_grip - DifficultyGrades.GRIP_LOSS, "less Grip from the start")
		for n in e.map.nodes:
			if n.is_climb():
				assert_true(n.route != null and n.route.beats.size() > 0, "seed %d: %s has a section" % [seed, n.title()])


func test_grade_1_raises_the_points_targets_of_the_same_mountain() -> void:
	var a := RunSetup.make(_config(), 5, 0)
	var b := RunSetup.make(_config(), 5, 1)
	var higher := 0
	for i in a.map.nodes.size():
		var na := a.map.nodes[i]
		var nb := b.map.nodes[i]
		if na.is_climb() and na.target_points > 0:
			assert_true(nb.target_points >= na.target_points, "%s target not lower" % na.title())
			if nb.target_points > na.target_points:
				higher += 1
	assert_true(higher > 0, "some targets went up")


# ---- Kits and locked cards ---------------------------------------------------------------

func test_every_kit_is_a_valid_deck_without_locked_cards() -> void:
	var locked := Unlocks.lockable_cards()
	for id in Unlocks.KITS:
		var preset := Unlocks.kit_preset(id)
		assert_true(preset != null, "%s loads" % id)
		assert_eq(preset.id, id, "%s has its own id" % id)
		var deck := PlayerDeck.from_preset(preset)
		assert_eq(deck.validate(), PackedStringArray(), "%s is a valid deck" % id)
		assert_eq(deck.build.size(), preset.build.size(), "%s: whole passive row taken" % id)
		var wards := 0
		for c in deck.actives:
			if c.id in [&"calculated_risk", &"brace", &"read_the_rock"]:
				wards += 1
			assert_false(locked.has(c.id), "%s holds no locked card (%s)" % [id, c.id])
		for c in deck.build:
			assert_false(locked.has(c.id), "%s holds no locked card (%s)" % [id, c.id])
		assert_true(wards >= 1, "%s can answer a hazard" % id)


func test_a_kit_starts_the_run_with_its_deck() -> void:
	var e := RunSetup.make(_config(), 9, 0, &"traders_purse")
	assert_eq(e.kit, &"traders_purse")
	assert_eq(e.deck.supplies, 80, "the purse's Supplies")
	var a := RunSetup.make(_config(), 9, 0, &"no_such_kit")
	assert_eq(a.kit, Unlocks.STARTER_KIT, "an unknown kit falls back to the starter")


func test_every_milestone_rewards_something_real() -> void:
	var pool := CardPool.load_all()
	var ids := {}
	for m in Unlocks.MILESTONES:
		assert_false(ids.has(m.id), "%s is listed once" % m.id)
		ids[m.id] = true
		assert_true(String(m.goal) != "" and String(m.done) != "", "%s has words" % m.id)
		if m.kind == Unlocks.Kind.CARD:
			assert_true(pool.get_card(m.reward) != null, "%s's card exists" % m.id)
		else:
			assert_true(Unlocks.KITS.has(m.reward), "%s's kit exists" % m.id)
		assert_true(Unlocks.reward_text(m) != "", "%s's reward has words" % m.id)


func test_locked_cards_are_held_back_from_rewards_but_still_found() -> void:
	var p := _fresh_profile()
	var full := CardPool.load_all()
	var pool := Unlocks.filter_pool(full, p)
	assert_eq(pool.size(), full.size() - Unlocks.lockable_cards().size(), "locked cards left out")
	for id in Unlocks.lockable_cards():
		assert_false(pool.cards.any(func(c: CardDefinition) -> bool: return c.id == id), "%s not offered" % id)
		assert_true(pool.get_card(id) != null, "%s still found by id" % id)
	assert_true(pool.get_card(&"all_in_plus") != null, "upgrades of locked cards still resolve")
	# Rewards and traders draw only open cards.
	var deck := PlayerDeck.from_preset(Unlocks.kit_preset(&"starter"))
	var e := RunSetup.make(_config(), 4)
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.SHOP:
			var stock := TraderStock.make(deck, pool, n.id)
			for c in stock.cards:
				assert_false(Unlocks.lockable_cards().has(c.id), "trader sells no locked card")
	p.unlocked.append("summit")
	var after := Unlocks.filter_pool(full, p)
	assert_true(after.cards.any(func(c: CardDefinition) -> bool: return c.id == &"unstoppable_pace"), "an unlocked card joins the pool")
	PlayerProfile.delete()


# ---- The profile ---------------------------------------------------------------------------

func test_a_fresh_profile_has_nothing_to_choose() -> void:
	var p := _fresh_profile()
	assert_eq(p.highest_grade, 0)
	assert_false(p.has_choices(), "Start run starts straight away")
	assert_eq(Unlocks.open_kits(p), [Unlocks.STARTER_KIT] as Array[StringName])
	PlayerProfile.delete()


func test_a_fall_counts_and_clearing_act_1_unlocks_the_alpinist() -> void:
	var p := _fresh_profile()
	var news := p.record_run(_finished(0, 1))
	assert_eq(p.runs_finished, 1)
	assert_eq(p.falls, 1)
	assert_eq(p.best_acts_cleared, 1, "one major challenge climbed")
	assert_true(p.has_unlocked(&"clear_act_1"), "Act I cleared")
	assert_true(Unlocks.kit_unlocked(&"alpinist", p), "the Alpinist kit opens")
	assert_true(p.has_choices(), "now there's a kit to choose")
	assert_eq(news.size(), 1, "one unlock")
	assert_true(String(news[0].text).contains("Alpinist"), "it says what opened: %s" % news[0].text)
	assert_eq(p.highest_grade, 0, "a fall opens no grade")
	# Recorded again, nothing new opens.
	var again := p.record_run(_finished(0, 1))
	assert_eq(again.size(), 0, "nothing opens twice")
	PlayerProfile.delete()


func test_a_summit_opens_the_next_grade_only_at_the_highest_open_grade() -> void:
	var p := _fresh_profile()
	var news := p.record_run(_finished(0, 3, 40000))
	assert_eq(p.summits, 1)
	assert_eq(p.highest_grade, 1, "the first summit opens grade 1")
	assert_eq(p.best_summit_grade, 0)
	assert_true(news.any(func(u: Dictionary) -> bool: return u.kind == "grade"), "the end screen hears about the grade")
	assert_true(p.has_unlocked(&"summit") and p.has_unlocked(&"score_goal") and p.has_unlocked(&"clear_act_2"), "summit, score and Act II milestones")
	p.record_run(_finished(0, 3))
	assert_eq(p.highest_grade, 1, "another grade-0 summit opens nothing more")
	p.record_run(_finished(1, 3))
	assert_eq(p.highest_grade, 2, "a summit at grade 1 opens grade 2")
	assert_eq(int(p.summits_by_grade.get("1", 0)), 1)
	assert_false(p.has_unlocked(&"summit_grade_3"))
	p.record_run(_finished(2, 3))
	p.record_run(_finished(3, 3))
	assert_true(p.has_unlocked(&"summit_grade_3"), "a summit at grade 3 opens Crux Master")
	assert_eq(p.highest_grade, 4)
	for g in range(4, DifficultyGrades.MAX + 3):
		p.record_run(_finished(mini(g, DifficultyGrades.MAX), 3))
	assert_eq(p.highest_grade, DifficultyGrades.MAX, "no grade above the last")
	PlayerProfile.delete()


func test_totals_over_runs_open_the_slow_milestones() -> void:
	var p := _fresh_profile()
	for i in 3:
		p.record_run(_finished(0, 0))
	assert_true(p.has_unlocked(&"finish_3_runs"), "three runs finished")
	assert_eq(p.sections_climbed, 12)
	assert_false(p.has_unlocked(&"climb_25_sections"))
	p.record_run(_finished(0, 2))
	p.record_run(_finished(0, 0))
	assert_true(p.sections_climbed >= Unlocks.SECTIONS_GOAL, "sections add up")
	assert_true(p.has_unlocked(&"climb_25_sections"), "25 sections over runs")
	# A "+" card in the deck at the end.
	var e := _finished(0, 0)
	var pool := CardPool.load_all()
	e.deck.upgrade_card(e.deck.actives[0])
	p.record_run(e)
	assert_true(p.has_unlocked(&"upgrade_a_card"), "an upgraded card counts")
	assert_true(p.recent.size() > 0 and p.recent.size() <= PlayerProfile.RECENT_MAX, "recent runs kept")
	PlayerProfile.delete()


func test_the_profile_saves_and_loads_back() -> void:
	var p := _fresh_profile()
	p.record_run(_finished(0, 3, 32000))
	p.remember_setup(1, &"alpinist")
	PlayerProfile.reset_cache()
	var l := PlayerProfile.current()
	assert_eq(l.to_dict(), p.to_dict(), "the same profile from disk")
	assert_eq(l.highest_grade, 1)
	assert_eq(l.last_grade, 1)
	assert_eq(l.last_kit, "alpinist")
	assert_true(l.has_unlocked(&"summit"))
	PlayerProfile.delete()


func test_a_still_climbing_run_records_nothing() -> void:
	var p := _fresh_profile()
	var e := RunSetup.make(_config(), 2)
	assert_eq(p.record_run(e), [], "nothing to record")
	assert_eq(p.runs_finished, 0)
	PlayerProfile.delete()


# ---- Saved runs keep their grade and kit ----------------------------------------------------

func test_a_saved_run_keeps_its_grade_and_kit() -> void:
	RunSave.path = SAVE
	RunSave.delete()
	var e := RunSetup.make(_config(), 6, 3, &"alpinist")
	e.enter(e.reachable()[0].id)
	assert_true(RunSave.save(e, RunStats.begin(e)), "saved")
	var data := RunSave.load_run(_config())
	assert_false(data.is_empty(), "loaded")
	var l: ExpeditionState = data.expedition
	assert_eq(l.grade, 3)
	assert_eq(l.kit, &"alpinist")
	assert_eq(l.config.trail_stamina, e.config.trail_stamina, "the grade's rules are back")
	assert_eq(l.max_grip, e.max_grip, "the grade's Grip")
	assert_eq(l.map.describe(), e.map.describe(), "the same harsher mountain")
	assert_true(RunSave.describe(l).begins_with("Grade 3"), "the menu line names the grade")
	RunSave.delete()
	RunSave.path = RunSave.PATH


func test_grade_8_builds_a_gentler_old_buttress() -> void:
	# Full playtest, 23 Dec 2026: the Summit should stay the hardest climb.
	var base: ExpeditionConfig = load("res://resources/expedition/expedition_config.tres")
	var g7 := DifficultyGrades.apply(base, 7)
	var g8 := DifficultyGrades.apply(base, 8)
	assert_eq(g7.acts[0].crux_test_bonus, base.acts[0].crux_test_bonus, "Grade 7 leaves the Buttress alone")
	assert_eq(g8.acts[0].crux_test_bonus, DifficultyGrades.BUTTRESS_TEST_BONUS, "Grade 8 tests the Buttress with less")
	assert_eq(g8.acts[2].crux_test_bonus, base.acts[2].crux_test_bonus, "the Summit is unchanged")
	assert_eq(base.acts[0].crux_test_bonus, -100, "the base config is not changed")
