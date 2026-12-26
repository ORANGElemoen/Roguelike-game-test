extends SceneTree
## Screenshots of Mags's v0.3 first-time tips (MagsTips.PITCH_ORDER) in a
## real run from the main menu: a bot heads for storm pitches and plays
## them, and each tip is saved when it shows.
##
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 \
##       --rendering-driver opengl3 --script res://scripts/debug/mags_tips_v03_capture.gd -- --out=DIR
##
## Uses a throwaway profile. Development tool only.

var out_dir := "/tmp/mags_v03"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	_run.call_deferred()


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
	SaveProfiles.root = "user://capture_mags_v03_profiles"
	SaveProfiles.legacy_dir = "user://capture_mags_v03_legacy/"
	SaveProfiles.wipe_all()
	RunSave.delete()
	var shell: GameShell = load("res://scenes/main/main_menu.tscn").instantiate()
	root.add_child(shell)
	for i in 60:
		await process_frame
	shell.profile.see_opening()
	shell.profile.pitch_lesson_done = true
	shell.profile.save()
	MagsTips.reset()
	shell.mags_tips.settle = 0.3
	await shell.start_new_run(5)
	var seen := {}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 420000 and seen.size() < 3:
		await process_frame
		var g := shell.game
		if g == null or shell.loading.is_busy():
			continue
		if shell.mags_tips.is_showing():
			var m := shell.mags_tips.moment
			if not seen.has(m):
				seen[m] = true
				await create_timer(0.9).timeout
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out_dir.path_join("tip_%s.png" % m))
				print("shot ", m)
			shell.mags_tips.close()
			continue
		if shell.mags_tips.current_moment() != &"":
			continue
		if g.expedition.status != ExpeditionState.Status.CLIMBING:
			break
		if g.pick_screen.is_open():
			_key(KEY_S)
			await create_timer(0.3).timeout
			continue
		if g.event_screen.is_open():
			_key(KEY_1)
			await create_timer(0.2).timeout
			_key(KEY_ENTER)
			await create_timer(0.3).timeout
			continue
		var ps := g.encounter as PitchScreen
		if ps != null:
			if ps.is_section_over():
				_key(KEY_ENTER)
				await create_timer(0.3).timeout
			elif not ps.auto_play and ps.runner != null and ps.runner.turn >= 1:
				await create_timer(1.0).timeout
				if shell.mags_tips.current_moment() == &"" and not shell.mags_tips.is_showing():
					ps.auto_play = true
					ps.auto_delay = 0.0
					ps._bot = PitchBot.new(PitchBot.Style.SKILLED, ps.pitch.seed)
					ps._autoplay.call_deferred()
			continue
		if shell._map_idle():
			var pick: MapNode = null
			for n in g.expedition.reachable():
				if n.kind == MapNode.Kind.TECHNICAL or n.kind == MapNode.Kind.SHOP:
					pick = n
			if pick == null:
				pick = PitchExpeditionSim.choose(g.expedition, g.expedition.reachable())
			g._on_node_confirmed(pick.id)
			await create_timer(0.5).timeout
	print("done: ", seen.keys())
	quit(0)
