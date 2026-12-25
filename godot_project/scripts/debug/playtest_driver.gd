extends SceneTree
## A full run through the real game from the main menu, for a playtest
## check: Start run, Choose your climb, the map, pitches (played by the
## skilled bot on the real pitch screen), rewards, Prue, events, camps, a
## save and Continue, the summit, the climb above it and the end screen.
## Screenshots at each first. Uses a throwaway profile.
##
##   GALLIUM_DRIVER=softpipe xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##       --resolution 1280x720 --script res://scripts/debug/playtest_driver.gd -- --out=DIR [--seed=N]

var out_dir := "/tmp/playtest"
var seed := 4
var shell: GameShell
var shots := {}
var log_lines: PackedStringArray = []
var saved_once := false
var errors := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--seed="):
			seed = int(a.substr(7))
	_run.call_deferred()


func _say(t: String) -> void:
	log_lines.append(t)
	print("PLAYTEST ", t)


func _shot(name: String) -> void:
	if shots.has(name):
		return
	shots[name] = true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	_say("shot " + name)


func _key(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	root.push_input(e)
	var u := InputEventKey.new()
	u.keycode = k
	u.pressed = false
	root.push_input(u)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	StoryScene.auto_skip = true
	SaveProfiles.root = "user://playtest_profiles"
	SaveProfiles.legacy_dir = "user://playtest_legacy/"
	SaveProfiles.wipe_all()
	RunSave.delete()
	PlayerProfile.delete()
	shell = load("res://scenes/main/main_menu.tscn").instantiate()
	root.add_child(shell)
	await _frames(60)
	var p := shell.profile
	p.see_opening()
	p.pitch_lesson_done = true
	p.runs_started = 1
	p.runs_finished = 1
	p.kit_summits = {"starter": [0]}
	p.unlocked.append("clear_act_1")
	p.save()
	shell.refresh_menu()
	await _frames(20)
	await _shot("01_main_menu")
	shell.open_run_setup()
	await _frames(60)
	await _shot("02_choose_your_climb")
	_say("setup open, grade %d kit %s" % [shell.run_setup.chosen_grade(), shell.run_setup.chosen_kit()])
	shell.run_setup.set_grade(0)
	shell.run_setup.set_kit(1)
	await _frames(20)
	await _shot("02b_choose_alpinist")
	shell.run_setup.confirm()
	var t0 := Time.get_ticks_msec()
	var guard := 0
	while guard < 400000 and Time.get_ticks_msec() - t0 < 1500000:
		guard += 1
		await process_frame
		var g: ExpeditionGame = shell.game
		if guard % 600 == 0:
			_say("tick %d s: game %s loading %s enc %s in_section %s accept %s" % [(Time.get_ticks_msec() - t0) / 1000, g != null, shell.loading.is_busy(), g.encounter if g else null, g.in_section if g else false, g.map_screen.accepting_input if g else false])
		if shell.end_screen.is_open():
			await _frames(30)
			await _shot("12_end_screen")
			_say("END: status %s, metres %d, above %d, fell above %s" % [g.expedition.status if g else -1, g.expedition.metres if g else 0, g.expedition.above if g else 0, g.expedition.above_fell if g else false])
			break
		if g == null or g.expedition == null or shell.loading.is_busy():
			continue
		var e := g.expedition
		if g.pick_screen.is_open():
			if g.pick_screen._asking:
				await _shot("09_summit_climb_above_question")
				_key(KEY_ENTER)
			else:
				await _shot("06_reward_or_prue")
				if g.pick_screen.supplies >= 0:
					_key(KEY_S)
				elif g.pick_screen.items.size() > 0:
					_key(KEY_1)
					await _frames(2)
					_key(KEY_1)
				else:
					_key(KEY_S)
			await _frames(10)
			continue
		if g.event_screen.is_open():
			await _shot("07_event")
			if g.event_screen.is_done():
				_key(KEY_ENTER)
			else:
				_key(KEY_1)
				await _frames(4)
				_key(KEY_ENTER)
			await _frames(10)
			continue
		if g.encounter is PitchScreen:
			var enc := g.encounter as PitchScreen
			if enc.is_section_over():
				_key(KEY_ENTER)
				await _frames(10)
				continue
			if not enc.auto_play:
				await _frames(20)
				await _shot("05_pitch" if not e.is_above(e.above_node(e.above)) or e.status != ExpeditionState.Status.WON else "10_pitch_above_summit")
				if e.status == ExpeditionState.Status.WON:
					await _shot("10_pitch_above_summit")
				enc.auto_play = true
				enc.auto_delay = 0.0
				enc._bot = PitchBot.new(PitchBot.Style.SKILLED, enc.pitch.seed)
				enc._autoplay.call_deferred()
			continue
		if not g.in_section and g.map_screen.is_inside_tree() and g.map_screen.accepting_input and e.status == ExpeditionState.Status.CLIMBING:
			await _frames(10)
			await _shot("03_map")
			if not saved_once and e.pitches_topped >= 3:
				saved_once = true
				_say("saving and quitting to menu after %d pitches, grip %d, metres %d" % [e.pitches_topped, e.grip, e.metres])
				var grip := e.grip
				var deck := e.climb_deck.size()
				shell.save_and_quit_to_menu()
				await _frames(40)
				await _shot("04_menu_with_continue")
				await shell.load_saved_run()
				await _frames(60)
				var e2 := shell.game.expedition
				_say("continued: grip %d (was %d), deck %d (was %d), pitch mode %s" % [e2.grip, grip, e2.climb_deck.size(), deck, e2.pitch_mode])
				continue
			var options := e.reachable()
			if options.is_empty():
				_say("no options on the map!")
				break
			var pick := PitchExpeditionSim.choose(e, options)
			_say("%s %s: %s (%s) grip %d" % [e.act_label(pick.act), e.section_label(pick), pick.title(), pick.kind_name(), e.grip])
			if pick.kind == MapNode.Kind.REST_CAMP:
				await _shot("08_camp")
			g._on_node_confirmed(pick.id)
			await _frames(5)
	_say("done after %d s" % ((Time.get_ticks_msec() - t0) / 1000))
	var f := FileAccess.open(out_dir.path_join("log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(log_lines))
	f.close()
	quit()
