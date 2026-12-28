extends "res://tests/test_case.gd"
## The build's version (GameVersion): the label on the main menu and the
## numbers in project.godot and the Windows export preset agree.


func test_label_reads_number_and_name() -> void:
	var parts := GameVersion.NUMBER.split(".")
	assert_eq(parts.size(), 3, "NUMBER is major.minor.patch")
	var short := "v%s.%s" % [parts[0], parts[1]]
	if GameVersion.DEV:
		assert_eq(GameVersion.label(), short + "-dev")
	else:
		assert_eq(GameVersion.label(), short if GameVersion.NAME == "" else "%s %s" % [short, GameVersion.NAME])


func test_project_setting_matches() -> void:
	assert_eq(str(ProjectSettings.get_setting("application/config/version", "")), GameVersion.NUMBER, "project.godot config/version")


func test_export_preset_matches() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK, "export_presets.cfg loads")
	var want := GameVersion.NUMBER + ".0"
	assert_eq(str(cfg.get_value("preset.0.options", "application/file_version", "")), want, "file_version")
	assert_eq(str(cfg.get_value("preset.0.options", "application/product_version", "")), want, "product_version")


func test_main_menu_shows_version() -> void:
	var menu := MainMenu.new()
	menu.size = Vector2(1280, 720)
	menu._ready()
	var l := menu.get_node_or_null("VersionLabel") as Label
	assert_true(l != null, "the menu has a version label")
	if l != null:
		assert_eq(l.text, GameVersion.label())
	menu.free()
