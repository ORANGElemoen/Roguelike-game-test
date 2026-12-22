extends "res://tests/test_case.gd"
## Saved runs, settings and run stats (the main menu's data side).
## Uses test files in user:// so the player's own save is never touched.

const CONFIG := "res://resources/expedition/expedition_config.tres"
const SAVE := "user://test_run_save.json"
const SETTINGS := "user://test_settings.cfg"


func _config() -> ExpeditionConfig:
	return load(CONFIG)


func _use_test_files() -> void:
	RunSave.path = SAVE
	GameSettings.path = SETTINGS
	RunSave.delete()
	if FileAccess.file_exists(SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


## An expedition part way up: one stop taken, resources and deck changed.
func _midway(seed: int) -> ExpeditionState:
	var e := ExpeditionState.create(_config(), seed)
	var first := e.reachable()[0]
	e.enter(first.id)
	var second := e.reachable()[e.reachable().size() - 1]
	e.enter(second.id)
	e.grip = 63
	e.stamina = 41
	e.score = 2140
	e.sections_climbed = 2
	e.deck.add_supplies(37)
	var pool := CardPool.load_all()
	e.deck.add_card(pool.get_card(&"dyno"))
	return e


func test_a_saved_run_loads_back_the_same() -> void:
	_use_test_files()
	var e := _midway(5)
	var stats := RunStats.begin(ExpeditionState.create(_config(), 5))
	stats.sections.append({"title": "Test Slab", "act": 0, "kind": 0, "moves": 6, "score": 700, "completed": true, "peak_multiplier": 2.0, "triggers": 9})
	stats.play_seconds = 321.5
	assert_true(RunSave.save(e, stats), "saved")
	assert_true(RunSave.exists(), "the save file exists")
	var data := RunSave.load_run(_config())
	assert_false(data.is_empty(), "loaded")
	var l: ExpeditionState = data.expedition
	assert_eq(l.seed, 5)
	assert_eq(l.map.describe(), e.map.describe(), "the same mountain from the seed")
	assert_eq(l.current_id, e.current_id)
	assert_eq(l.visited, e.visited)
	assert_eq(l.grip, 63)
	assert_eq(l.stamina, 41)
	assert_eq(l.score, 2140)
	assert_eq(l.sections_climbed, 2)
	assert_eq(l.status, ExpeditionState.Status.CLIMBING)
	assert_eq(l.reachable().map(func(n: MapNode) -> int: return n.id), e.reachable().map(func(n: MapNode) -> int: return n.id), "the same points in reach")
	assert_eq(l.deck.to_dict(), e.deck.to_dict(), "the same deck, order and Supplies")
	var ls: RunStats = data.stats
	assert_eq(ls.sections.size(), 1)
	assert_eq(int(ls.sections[0].score), 700)
	assert_eq(ls.play_seconds, 321.5)
	assert_eq(ls.start_cards, stats.start_cards)
	RunSave.delete()


func test_a_traders_sales_survive_a_save() -> void:
	var e := _midway(6)
	var pool := CardPool.load_all()
	var node := e.map.nodes[0]
	var stock := e.trader_stock(node, pool)
	stock.sold[0] = true
	stock.meal_eaten = true
	var d: Dictionary = JSON.parse_string(JSON.stringify(RunSave.to_dict(e, null)))
	var l: ExpeditionState = RunSave.from_dict(d, _config(), pool).expedition
	var back := l.trader_stock(node, pool)
	assert_eq(back.cards.map(func(c: CardDefinition) -> StringName: return c.id), stock.cards.map(func(c: CardDefinition) -> StringName: return c.id), "the same cards on offer")
	assert_true(back.sold[0], "a bought card stays bought")
	assert_true(back.meal_eaten, "the meal stays eaten")
	assert_eq(back.sale_index, stock.sale_index)


## Fields added to ExpeditionState later (a shop currency, slips...) save
## by themselves: every plain field must come back.
func test_every_plain_field_round_trips() -> void:
	var e := _midway(8)
	var d := RunSave.to_dict(e, null)
	var l: ExpeditionState = RunSave.from_dict(JSON.parse_string(JSON.stringify(d)), _config()).expedition
	var checked := 0
	for p in e.get_property_list():
		if not (p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) or RunSave.SKIP.has(p.name):
			continue
		var v: Variant = e.get(p.name)
		if not RunSave._plain(v):
			continue
		checked += 1
		assert_eq(var_to_str(l.get(p.name)), var_to_str(v), "field %s" % p.name)
	assert_true(checked >= 10, "checked %d fields" % checked)


func test_a_broken_or_missing_save_loads_nothing() -> void:
	_use_test_files()
	assert_true(RunSave.load_run(_config()).is_empty(), "no save")
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string("{ not json")
	f.close()
	assert_true(RunSave.load_run(_config()).is_empty(), "broken json")
	assert_true(RunSave.from_dict({"version": 99, "seed": 1}, _config()).is_empty(), "unknown version")
	RunSave.delete()
	assert_false(RunSave.exists(), "deleted")


func test_describe_names_where_the_run_is() -> void:
	var e := ExpeditionState.create(_config(), 3)
	assert_true(RunSave.describe(e).begins_with("Base camp"), RunSave.describe(e))
	var m := _midway(3)
	assert_true(RunSave.describe(m).begins_with("Act I · Section 2"), RunSave.describe(m))
	assert_true(RunSave.describe(m).ends_with("score 2,140"), RunSave.describe(m))


func test_settings_save_load_and_clamp() -> void:
	_use_test_files()
	GameSettings.reset_to_defaults()
	GameSettings.set_music(0.25)
	GameSettings.set_sfx(1.4)
	GameSettings.set_brightness(9.0)
	assert_eq(GameSettings.sfx_volume, 1.0, "volume capped at 100%")
	assert_eq(GameSettings.brightness, GameSettings.BRIGHTNESS_MAX, "brightness capped")
	GameSettings.save_settings()
	GameSettings.reset_to_defaults()
	GameSettings.load_settings()
	assert_eq(GameSettings.music_volume, 0.25)
	assert_eq(GameSettings.sfx_volume, 1.0)
	assert_eq(GameSettings.brightness, GameSettings.BRIGHTNESS_MAX)
	var bus := AudioServer.get_bus_index(GameSettings.MUSIC_BUS)
	assert_true(bus >= 0, "the Music bus exists (default_bus_layout.tres)")
	assert_true(AudioServer.get_bus_index(GameSettings.SFX_BUS) >= 0, "the SFX bus exists")
	assert_eq(AudioServer.get_bus_volume_db(bus), GameSettings.volume_to_db(0.25), "the bus follows the slider")
	GameSettings.set_music(0.0)
	assert_true(AudioServer.is_bus_mute(bus), "0% mutes the bus")
	assert_true(GameSettings.volume_to_db(0.5) < GameSettings.volume_to_db(0.9), "louder slider, louder bus")
	GameSettings.reset_to_defaults()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func test_graphics_setting_saves_and_clamps() -> void:
	_use_test_files()
	GameSettings.reset_to_defaults()
	assert_eq(GameSettings.graphics, GraphicsQuality.Level.HIGH, "High by default")
	GameSettings.set_graphics(7)
	assert_eq(GameSettings.graphics, GraphicsQuality.Level.HIGH, "capped at High")
	GameSettings.set_graphics(GraphicsQuality.Level.LOW)
	GameSettings.save_settings()
	GameSettings.reset_to_defaults()
	GameSettings.load_settings()
	assert_eq(GameSettings.graphics, GraphicsQuality.Level.LOW, "Low was saved")
	GameSettings.reset_to_defaults()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func test_graphics_levels_only_add_effects() -> void:
	var low := GraphicsQuality.knobs(GraphicsQuality.Level.LOW)
	var mid := GraphicsQuality.knobs(GraphicsQuality.Level.MEDIUM)
	var high := GraphicsQuality.knobs(GraphicsQuality.Level.HIGH)
	assert_false(low["volumetric"] or low["ssao"], "Low skips the heavy screen effects")
	assert_true(high["volumetric"] and high["ssao"] and high["ssil"], "High has them all")
	for key in ["pom_steps", "pom_shadow_steps", "particles", "sun_angle", "shadow_size"]:
		assert_true(float(low[key]) <= float(mid[key]) and float(mid[key]) <= float(high[key]), "%s rises with the level" % key)
	assert_eq(GraphicsQuality.level_name(1), "Medium")


func test_run_stats() -> void:
	var e := ExpeditionState.create(_config(), 4)
	var stats := RunStats.begin(e)
	var r1 := EncounterResult.new()
	r1.completed = true
	r1.beats_resolved = 6
	r1.score_gained = 900
	r1.peak_multiplier = 2.5
	r1.trigger_count = 11
	var r2 := EncounterResult.new()
	r2.completed = false
	r2.beats_resolved = 3
	r2.score_gained = 200
	var n := e.reachable()[0]
	stats.record_section(e, n, r1)
	stats.record_section(e, n, r2)
	assert_eq(stats.moves_climbed(), 9)
	assert_eq(stats.height_climbed(), 9 * RunStats.METRES_PER_MOVE)
	assert_eq(stats.sections_cleared(), 1)
	assert_eq(int(stats.best_section().score), 900)
	assert_eq(stats.peak_multiplier(), 2.5)
	assert_eq(stats.card_triggers(), 11)
	assert_eq(stats.cards_gained(e).size(), 0, "nothing gained yet")
	e.deck.add_card(CardPool.load_all().get_card(&"dyno"))
	assert_eq(stats.cards_gained(e).size(), 1, "a new card counts")
	var back := RunStats.from_dict(JSON.parse_string(JSON.stringify(stats.to_dict())))
	assert_eq(back.moves_climbed(), 9, "stats survive a save")
	assert_eq(RunStats.format_time(125), "2 min 05 s")
