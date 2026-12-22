extends "res://tests/test_case.gd"
## Polish pass: display settings, the controller's key table, and the
## keyword list behind card tooltips.

const SETTINGS := "user://test_polish_settings.cfg"


func _use_test_settings() -> void:
	GameSettings.path = SETTINGS
	if FileAccess.file_exists(SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	GameSettings.reset_to_defaults()


# ---- Display settings ------------------------------------------------------------

func test_display_and_resolution_save_and_load() -> void:
	_use_test_settings()
	GameSettings.set_display(GameSettings.Display.BORDERLESS)
	GameSettings.set_resolution(Vector2i(1920, 1080))
	GameSettings.save_settings()
	GameSettings.reset_to_defaults()
	assert_eq(GameSettings.display, GameSettings.Display.WINDOWED, "defaults are windowed")
	assert_eq(GameSettings.resolution, GameSettings.DEFAULT_RESOLUTION, "defaults are 1280x720")
	GameSettings.load_settings()
	assert_eq(GameSettings.display, GameSettings.Display.BORDERLESS, "display mode came back")
	assert_eq(GameSettings.resolution, Vector2i(1920, 1080), "window size came back")
	GameSettings.reset_to_defaults()
	GameSettings.path = GameSettings.PATH


func test_bad_saved_values_fall_back() -> void:
	_use_test_settings()
	var cfg := ConfigFile.new()
	cfg.set_value("video", "display", 9)
	cfg.set_value("video", "resolution", "huge")
	cfg.save(SETTINGS)
	GameSettings.load_settings()
	assert_eq(GameSettings.display, GameSettings.DISPLAY_NAMES.size() - 1, "display clamps")
	assert_eq(GameSettings.resolution, GameSettings.DEFAULT_RESOLUTION, "unreadable size gives the default")
	assert_eq(GameSettings.parse_resolution("2560 x 1440"), Vector2i(2560, 1440))
	assert_eq(GameSettings.parse_resolution("10x10"), GameSettings.DEFAULT_RESOLUTION, "too small")
	GameSettings.reset_to_defaults()
	GameSettings.path = GameSettings.PATH


func test_resolution_list_and_labels() -> void:
	_use_test_settings()
	var list := GameSettings.resolutions()
	assert_true(list.size() >= 1 and list[0] == GameSettings.DEFAULT_RESOLUTION, "1280x720 is offered first")
	GameSettings.set_resolution(Vector2i(1600, 900))
	assert_eq(list[GameSettings.resolution_index()], Vector2i(1600, 900), "index finds the size")
	assert_eq(GameSettings.resolution_label(), "1600 × 900")
	GameSettings.set_display(GameSettings.Display.FULLSCREEN)
	assert_false(GameSettings.resolution_label().contains("1600"), "fullscreen uses the screen's size")
	GameSettings.toggle_fullscreen()
	assert_eq(GameSettings.display, GameSettings.Display.WINDOWED, "F11 goes back to a window")
	GameSettings.toggle_fullscreen()
	assert_eq(GameSettings.display, GameSettings.Display.FULLSCREEN, "and F11 again to fullscreen")
	GameSettings.reset_to_defaults()
	GameSettings.save_settings()
	GameSettings.path = GameSettings.PATH


# ---- Controller ---------------------------------------------------------------------

func test_controller_buttons_become_the_game_keys() -> void:
	var t := InputMode.BUTTON_KEYS
	assert_eq(t[JOY_BUTTON_A][0], KEY_ENTER, "A is Enter")
	assert_eq(t[JOY_BUTTON_B][0], KEY_ESCAPE, "B is Esc")
	assert_eq(t[JOY_BUTTON_START][0], KEY_ESCAPE, "Start pauses")
	assert_eq(t[JOY_BUTTON_Y][0], KEY_D, "Y opens the deck")
	assert_eq(t[JOY_BUTTON_X][0], KEY_SPACE, "X is speed")
	assert_eq(t[JOY_BUTTON_DPAD_LEFT][0], KEY_LEFT)
	assert_eq(t[JOY_BUTTON_DPAD_RIGHT][0], KEY_RIGHT)
	assert_true(t[JOY_BUTTON_LEFT_SHOULDER][1] and t[JOY_BUTTON_LEFT_SHOULDER][0] == KEY_TAB, "LB is Shift+Tab")
	assert_eq(InputMode.TRIGGER_KEYS[JOY_AXIS_TRIGGER_RIGHT], KEY_F, "RT skips")
	assert_eq(InputMode.TRIGGER_KEYS[JOY_AXIS_TRIGGER_LEFT], KEY_S, "LT takes the safer route")
	var ev := InputMode.make_key(KEY_ENTER, true)
	assert_true(InputMode.is_from_pad(ev), "pad keys are marked")
	assert_false(InputMode.is_from_pad(InputEventKey.new()), "real keys are not")


func test_pad_names_follow_the_pad() -> void:
	assert_eq(InputMode.style_for_name("Xbox Series Controller"), "xbox")
	assert_eq(InputMode.style_for_name("PS5 Controller"), "playstation")
	assert_eq(InputMode.style_for_name("Sony DualSense"), "playstation")
	var before := InputMode.pad_style
	InputMode.pad_style = "playstation"
	assert_eq(InputMode.pad_name("accept"), "Cross")
	InputMode.pad_style = "xbox"
	assert_eq(InputMode.pad_name("accept"), "A")
	InputMode.pad_style = before


# ---- Keyword tooltips ---------------------------------------------------------------

func test_keywords_load_from_their_folder() -> void:
	CardKeywords.reload()
	var all := CardKeywords.all()
	assert_true(all.size() >= 15, "the keyword files load (%d)" % all.size())
	var ids := {}
	for kw in all:
		assert_true(kw.title != "" and kw.text != "" and not kw.words.is_empty(), "%s is complete" % kw.id)
		assert_false(ids.has(kw.id), "%s is listed once" % kw.id)
		ids[kw.id] = true
	for id in [&"grip", &"stamina", &"momentum", &"hazard", &"slip", &"multiplier"]:
		assert_true(ids.has(id), "%s is explained" % id)


func test_a_card_lists_the_terms_it_uses_in_order() -> void:
	var found := CardKeywords.for_text("A success with Grip below 40: x2 its points so far.")
	var names: Array = found.map(func(k: KeywordDefinition) -> String: return String(k.id))
	assert_eq(names, ["success", "grip", "points"], "in the order they appear")
	var plural := CardKeywords.for_text("Cancel the next two hazards.")
	var pids: Array = plural.map(func(k: KeywordDefinition) -> String: return String(k.id))
	assert_true("hazard" in pids and "cancel" in pids, "plurals count")
	var none := CardKeywords.for_text("Gripping tales.")
	assert_true(none.is_empty(), "only whole words count")


func test_every_card_gets_a_tooltip() -> void:
	var pool := CardPool.load_all()
	for card in pool.cards:
		var kws := CardKeywords.for_card(card)
		assert_false(kws.is_empty(), "%s has keywords" % card.id)
		var ids: Array = kws.map(func(k: KeywordDefinition) -> String: return String(k.id))
		if card.is_active():
			assert_true("active" in ids, "%s explains active cards" % card.id)
		elif card.is_equipment():
			assert_true("equipment" in ids, "%s explains equipment" % card.id)


func test_upgraded_cards_explain_the_plus() -> void:
	var pool := CardPool.load_all()
	var card: CardDefinition = pool.cards[0]
	var plus := CardUpgrades.upgraded(card)
	var ids: Array = CardKeywords.for_card(plus).map(func(k: KeywordDefinition) -> String: return String(k.id))
	assert_true("upgraded" in ids, "a + card explains upgrades")
	ids = CardKeywords.for_card(card).map(func(k: KeywordDefinition) -> String: return String(k.id))
	assert_false("upgraded" in ids, "the plain card doesn't")


func test_keyword_numbers_are_filled_in() -> void:
	for kw in CardKeywords.all():
		var t := CardKeywords.explain(kw)
		assert_false(t.contains("{"), "%s has no placeholder left" % kw.id)


func test_tooltip_setting_and_minimised_panels_save() -> void:
	_use_test_settings()
	GameSettings.set_card_tips(false)
	GameSettings.set_panel_collapsed("ahead", true)
	GameSettings.set_panel_collapsed("preview", true)
	GameSettings.set_panel_collapsed("preview", false)
	GameSettings.save_settings()
	GameSettings.reset_to_defaults()
	assert_true(GameSettings.card_tips and GameSettings.collapsed_panels.is_empty(), "defaults: tips on, nothing minimised")
	GameSettings.load_settings()
	assert_false(GameSettings.card_tips, "tips off came back")
	assert_true(GameSettings.is_panel_collapsed("ahead"), "the minimised panel came back")
	assert_false(GameSettings.is_panel_collapsed("preview"), "the reopened one stays open")
	GameSettings.reset_to_defaults()
	GameSettings.save_settings()
	GameSettings.path = GameSettings.PATH
