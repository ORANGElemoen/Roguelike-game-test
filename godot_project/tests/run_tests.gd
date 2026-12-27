extends SceneTree
## Plain headless test runner (no GUT needed).
##
##   godot --headless --path godot_project --script res://tests/run_tests.gd
##
## Exit code 0 = all passed, 1 = failures. Open the project in the editor
## once first (or run with --import) so class names are registered.

const TEST_SCRIPTS: Array[String] = [
	"res://tests/unit/test_run_state.gd",
	"res://tests/unit/test_climb_resolver.gd",
	"res://tests/unit/test_cards.gd",
	"res://tests/unit/test_card_order.gd",
	"res://tests/unit/test_decision_windows.gd",
	"res://tests/unit/test_encounter_runner.gd",
	"res://tests/unit/test_forecast.gd",
	"res://tests/unit/test_card_pool.gd",
	"res://tests/unit/test_player_deck.gd",
	"res://tests/unit/test_rewards.gd",
	"res://tests/unit/test_card_upgrades.gd",
	"res://tests/unit/test_expedition.gd",
	"res://tests/unit/test_map_events.gd",
	"res://tests/unit/test_audio.gd",
	"res://tests/unit/test_menu_and_saves.gd",
	"res://tests/unit/test_profiles.gd",
	"res://tests/unit/test_tutorial.gd",
	"res://tests/unit/test_effects.gd",
	"res://tests/unit/test_menu_art.gd",
	"res://tests/unit/test_progression.gd",
	"res://tests/unit/test_art_slots.gd",
	"res://tests/unit/test_lore.gd",
	"res://tests/unit/test_polish.gd",
	"res://tests/unit/test_polish_upgrades.gd",
	"res://tests/unit/test_crux_rules.gd",
	"res://tests/unit/test_painted_art.gd",
	"res://tests/unit/test_loading_screen.gd",
	"res://tests/unit/test_new_cards_and_hazards.gd",
	"res://tests/unit/test_climber_animation.gd",
	"res://tests/unit/test_forge_textures.gd",
	"res://tests/unit/test_run_opening.gd",
	"res://tests/unit/test_version.gd",
	"res://tests/unit/test_mags_tips.gd",
	"res://tests/unit/test_ink_writer.gd",
	"res://tests/unit/test_story_events.gd",
	"res://tests/unit/test_colour_and_fps.gd",
	"res://tests/unit/test_key_bindings.gd",
	"res://tests/unit/test_tally_board.gd",
	"res://tests/unit/test_walk_out_film.gd",
	"res://tests/unit/test_four_builds.gd",
	"res://tests/unit/test_stage4.gd",
	"res://tests/unit/test_stage5.gd",
	"res://tests/unit/test_perf_cleanup.gd",
	"res://tests/unit/test_crux_preview_and_sharpen.gd",
	"res://tests/unit/test_every_run_counts.gd",
	"res://tests/unit/test_kits_and_ladders.gd",
	"res://tests/unit/test_daily_climb.gd",
	"res://tests/unit/test_big_moment.gd",
	"res://tests/unit/test_pitch.gd",
	"res://tests/unit/test_v03_progression.gd",
	"res://tests/unit/test_ui_feel.gd",
	"res://tests/unit/test_run_history.gd",
]


func _init() -> void:
	var total := 0
	var failed := 0
	for path in TEST_SCRIPTS:
		var script: GDScript = load(path)
		if script == null:
			printerr("Could not load %s" % path)
			failed += 1
			continue
		for method in script.get_script_method_list():
			var name: String = method.name
			if not name.begins_with("test_"):
				continue
			total += 1
			var case: RefCounted = script.new()
			case.begin(name)
			case.call(name)
			if case.failures.is_empty():
				print("  PASS  %s::%s" % [path.get_file(), name])
			else:
				failed += 1
				for f in case.failures:
					printerr("  FAIL  %s::%s" % [path.get_file(), f])
	print("\n%d tests, %d failed" % [total, failed])
	quit(1 if failed > 0 else 0)
