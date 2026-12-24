extends Node
## Pictures for Stage 8, kits and ladders (24 Dec 2026): the Progress
## screen, Kit ladders, Choose your climb with the starter and then the
## Alpinist, and a reward and the deck with chalk grade marks. Uses a
## throwaway profile, and also runs on builds from before Stage 8 (for the
## "before" pictures: steps that need Stage 8 are skipped there).
## Needs a display; on a server use xvfb-run with --rendering-driver opengl3:
##
##   godot --resolution 1280x720 -- --capture-stage8=/tmp/stage8

var out_dir: String = "/tmp/stage8"
var prefix: String = "after_"
var shell: GameShell


func _ready() -> void:
	shell = get_parent()
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _shot(name: String, frames: int = 8) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(prefix + name + ".png"))
	print("saved %s" % name)


func _run() -> void:
	StoryScene.auto_skip = true
	SaveProfiles.root = "user://capture_stage8_profiles"
	SaveProfiles.legacy_dir = "user://capture_stage8_legacy/"
	SaveProfiles.wipe_all()
	RunSave.delete()
	PlayerProfile.delete()
	shell.profile = PlayerProfile.current()
	var p := shell.profile
	var cfg := shell.config
	p.unlocked.append("clear_act_1")
	p.unlocked.append("climb_25_sections")
	# The same history on both builds: the starter tops out at Standard,
	# Grade I and Grade II; the Alpinist at Standard; a fall with the Big Wall.
	for spec in [[0, &"starter", true], [1, &"starter", true], [2, &"starter", true], [0, &"alpinist", true], [1, &"big_wall", false]]:
		p.record_run(_finished(cfg, spec[0], spec[1], spec[2]), false)
	p.last_kit = "starter"
	p.last_grade = 3
	p.save()
	shell.refresh_menu()
	shell.open_progress()
	await _shot("1_progress", 150)
	if shell.progress.has_method("open_ladders"):
		shell.progress.handle_key(KEY_L)
		await _shot("2_kit_ladders", 30)
		shell.progress.handle_key(KEY_ESCAPE)
	shell.progress.handle_key(KEY_ESCAPE)
	shell.open_run_setup()
	await _shot("3_setup_starter", 90)
	var rs := shell.run_setup
	rs.handle_key(KEY_UP)  # the kit row
	rs.handle_key(KEY_RIGHT)
	await _shot("4_setup_alpinist", 60)
	rs.handle_key(KEY_ESCAPE)
	# A run with the starter: a reward and the deck with chalk marks. For
	# the picture, other cards get marks too (as if summited with in other
	# decks at grades 0 to 8), every third one left bare.
	if "card_grades" in p:
		var i := 0
		for c in CardPool.load_all().cards:
			var f := String(c.family_id())
			if i % 3 != 2 and not p.card_grades.has(f):
				p.card_grades[f] = (i * 5) % 9
			i += 1
		p.save()
	await shell.start_new_run(9, 0, &"starter")
	var game := shell.game
	await _shot("5_map", 20)
	var result := EncounterResult.new()
	result.completed = true
	result.score_gained = 620
	result.target_points = 500
	result.target_score = 620
	game.reward_screen.show_rewards(game.expedition.deck, result, 11, game.card_pool)
	await _shot("6_reward", 60)
	game.reward_screen.visible = false
	game.open_deck_editor()
	await _shot("7_deck", 40)
	RunSave.delete()
	PlayerProfile.delete()
	SaveProfiles.wipe_all()
	get_tree().quit()


func _finished(cfg: ExpeditionConfig, grade: int, kit: StringName, won: bool) -> ExpeditionState:
	var e := RunSetup.make(cfg, 5 + grade, grade, kit)
	e.score = 30000 if won else 9000
	if won:
		for id in e.map.crux_ids:
			e.visited.append(id)
		e.sections_climbed = 19
		e.status = ExpeditionState.Status.WON
		e.end_reason = LoreText.SUMMIT_REASON
	else:
		for n in e.map.nodes:
			if n.kind == MapNode.Kind.CLIMB and n.act == 0:
				e.visited.append(n.id)
				break
		e.sections_climbed = 4
		e.status = ExpeditionState.Status.LOST
	return e
