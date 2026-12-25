extends SceneTree
## Screenshots of v0.3's guided climb: the first tip of every lesson the
## coach shows, and each step of the first pitch's own lesson, on the
## guided seed. A bot plays the pitches; picks are skipped.
##
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 \
##       --rendering-driver opengl3 --script res://scripts/debug/guided_v03_capture.gd -- --out=DIR
##
## Uses a throwaway profile. Development tool only.

var out_dir := "/tmp/guided_v03"
var shell: GameShell
var _done: Dictionary = {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	_run.call_deferred()


func _shot(name: String) -> void:
	if _done.has(name):
		return
	_done[name] = true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)


func _key(k: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.pressed = pressed
		root.push_input(ev)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	ExpeditionGame.use_pitch = true
	StoryScene.auto_skip = true
	GameSettings.card_tips = false
	SaveProfiles.root = "user://capture_guided_v03_profiles"
	SaveProfiles.legacy_dir = "user://capture_guided_v03_legacy/"
	SaveProfiles.wipe_all()
	RunSave.delete()
	TutorialProgress.delete()
	shell = load("res://scenes/main/main_menu.tscn").instantiate()
	root.add_child(shell)
	for i in 60:
		await process_frame
	shell.profile.see_opening()
	shell.profile.save()
	if shell.mags_tips != null:
		shell.mags_tips.set_process(false)
		shell.mags_tips.visible = false
	shell.coach.settle = 0.3
	await shell.start_guided_run()
	var t0 := Time.get_ticks_msec()
	var lesson_steps := {}
	while Time.get_ticks_msec() - t0 < 600000:
		await process_frame
		var g := shell.game
		if g == null or shell.loading.is_busy():
			continue
		if shell.coach.is_showing():
			await create_timer(0.4).timeout
			await _shot("tip_%s_%d" % [shell.coach.lesson_id, shell.coach.tip_index + 1])
			_key(KEY_ENTER)
			await create_timer(0.2).timeout
			continue
		if shell.coach.moment() != &"":
			continue
		if TutorialProgress.has_seen(&"map_back") and _done.size() > 8 and not lesson_steps.is_empty():
			break
		if g.pick_screen.is_open():
			_key(KEY_S)
			await create_timer(0.3).timeout
			continue
		var enc := g.encounter as PitchScreen
		if enc != null:
			if enc.is_section_over():
				_key(KEY_ENTER)
				await create_timer(0.3).timeout
				continue
			if enc.lesson_step >= 0 and not enc.busy and enc.runner.turn >= 1:
				if not lesson_steps.has(enc.lesson_step):
					lesson_steps[enc.lesson_step] = true
					await create_timer(0.8).timeout
					await _shot("pitch_lesson_step_%d" % (enc.lesson_step + 1))
				var bot := PitchBot.new(PitchBot.Style.SKILLED, enc.pitch.seed)
				var plan := bot.best_plan(enc.runner)
				if enc.lesson_step in [0, 1, 3] and not plan.is_empty():
					await enc.play_card(int(plan[0]))
				else:
					enc.end_turn()
				await create_timer(0.6).timeout
				continue
			if not enc.auto_play and enc.lesson_step < 0 and enc.runner.turn >= 1:
				enc.auto_play = true
				enc.auto_delay = 0.0
				enc._bot = PitchBot.new(PitchBot.Style.SKILLED, enc.pitch.seed)
				enc._autoplay.call_deferred()
			continue
		if shell._map_idle():
			for n in g.expedition.reachable():
				if n.is_climb():
					g._on_node_confirmed(n.id)
					break
			await create_timer(0.5).timeout
	print("done, %d shots" % _done.size())
	quit(0)
