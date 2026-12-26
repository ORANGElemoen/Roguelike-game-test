extends SceneTree
## A playtest of the whole v0.3 game at real speed, for judging feel: a
## fresh profile from Start run (the prologue, the guided first climb and
## its tips), then the map, pitches, rewards, Prue, events, camps, cruxes,
## the summit, above it and the end screen. The pitch is played by a bot
## of the chosen style with a human-like pause between cards, so every
## count, hit and result plays at its real timing. Screenshots at each
## first moment, and a log of every turn with how long things took.
##
##   GALLIUM_DRIVER=softpipe xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##       --rendering-driver opengl3 --resolution 1280x720 \
##       --script res://scripts/debug/feel_driver.gd -- --out=DIR [--pt-seed=N] [--style=skilled|careful|novice] [--returning]

var out_dir := "/tmp/feel"
var run_seed := 4
var style := PitchBot.Style.SKILLED
var returning := false
var shell: GameShell
var shots := {}
var log_lines: PackedStringArray = []
var pitch_no := 0
var tag := "a"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--pt-seed="):
			run_seed = int(a.substr(10))
		elif a == "--style=careful":
			style = PitchBot.Style.CAREFUL
		elif a == "--style=novice":
			style = PitchBot.Style.NOVICE
		elif a.begins_with("--tag="):
			tag = a.substr(6)
		elif a == "--returning":
			returning = true
	_run.call_deferred()


func _say(t: String) -> void:
	log_lines.append("%7.1f  %s" % [Time.get_ticks_msec() / 1000.0, t])
	print("FEEL ", t)


func _shot(name: String) -> void:
	if shots.has(name):
		return
	shots[name] = true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))


func _key(k: Key) -> void:
	for p in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.pressed = p
		root.push_input(e)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	var until := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame
		await _clear_tips()


## A coach tip pauses the game: read it (a screenshot) and press Enter.
func _clear_tips() -> void:
	while shell != null and shell.coach != null and shell.coach.is_showing():
		await create_timer(0.4).timeout
		var tip := shell.coach.current_tip()
		await _shot("tip_%s_%s" % [shell.coach.lesson_id, _slug(tip.title)])
		_say("TIP %s: %s" % [shell.coach.lesson_id, tip.title])
		_key(KEY_ENTER)
		await process_frame
		await process_frame


func _slug(t: String) -> String:
	var s := ""
	for ch in t.to_lower():
		s += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	return s.substr(0, 28)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	StoryScene.auto_skip = true
	SaveProfiles.root = "user://feel_profiles_" + tag
	SaveProfiles.legacy_dir = "user://feel_legacy_%s/" % tag
	SaveProfiles.wipe_all()
	RunSave.delete()
	PlayerProfile.delete()
	TutorialProgress.delete()
	shell = load("res://scenes/main/main_menu.tscn").instantiate()
	root.add_child(shell)
	await _frames(60)
	if returning:
		var p := shell.profile
		p.see_opening()
		p.pitch_lesson_done = true
		p.runs_started = 2
		p.runs_finished = 2
		p.save()
		shell.refresh_menu()
		await _frames(10)
	await _shot("00_menu")
	var t0 := Time.get_ticks_msec()
	if returning:
		shell.start_new_run(run_seed, 0, Unlocks.STARTER_KIT)
	else:
		shell._on_start()
	var guard := 0
	while Time.get_ticks_msec() - t0 < 3000000:
		guard += 1
		await process_frame
		var g: ExpeditionGame = shell.game
		if guard % 300 == 0:
			_say("tick: game %s loading %s story %s coach %s menu %s" % [g != null, shell.loading.is_busy(), shell.story.visible if shell.story else null, shell.coach.is_showing() if shell.coach else null, shell.menu_layer.visible])
			await _shot("tick_%d" % guard)
		if shell.end_screen.is_open():
			await _wait(1.0)
			await _shot("zz_end_screen")
			var e0 := g.expedition if g else null
			_say("END status %s metres %d topped %d above %d" % [e0.status if e0 else -1, e0.metres if e0 else 0, e0.pitches_topped if e0 else 0, e0.above if e0 else 0])
			break
		if shell.coach != null and shell.coach.is_showing():
			await _clear_tips()
			continue
		if g == null or g.expedition == null or shell.loading.is_busy():
			continue
		var e := g.expedition
		if g.pick_screen.is_open():
			await _wait(0.5)
			var ps := g.pick_screen
			await _shot("pick_" + _slug(ps.heading))
			_say("PICK '%s' (%s): %d items, supplies %d" % [ps.heading, ps.subheading, ps.items.size(), ps.supplies])
			if ps._asking:
				_key(KEY_ENTER)
			elif ps.supplies >= 0:
				_key(KEY_S)
			elif ps.items.size() > 0:
				_key(KEY_1)
				await _frames(3)
				_key(KEY_1)
			else:
				_key(KEY_S)
			await _frames(12)
			continue
		if g.event_screen.is_open():
			await _wait(0.5)
			await _shot("event_%d" % e.events_seen if "events_seen" in e else "event")
			if g.event_screen.is_done():
				_key(KEY_ENTER)
			else:
				_key(KEY_1)
				await _frames(4)
				_key(KEY_ENTER)
			await _frames(12)
			continue
		if g.encounter is PitchScreen:
			await _play_pitch(g.encounter as PitchScreen, e)
			continue
		if not g.in_section and g.map_screen.is_inside_tree() and g.map_screen.accepting_input and e.status == ExpeditionState.Status.CLIMBING:
			await _wait(1.2)
			await _shot("map_act%d" % (e.current_act() + 1) if e.has_method("current_act") else "map")
			var options := e.reachable()
			if options.is_empty():
				_say("no options on the map!")
				break
			var pick := PitchExpeditionSim.choose(e, options)
			_say("MAP %s %s: %s (%s) grip %d/%d supplies %d deck %d rack %d" % [e.act_label(pick.act), e.section_label(pick), pick.title(), pick.kind_name(), e.grip, e.max_grip, e.deck.supplies, e.climb_deck.size(), e.gear.size()])
			g._on_node_confirmed(pick.id)
			await _frames(5)
	_say("done after %d s" % ((Time.get_ticks_msec() - t0) / 1000))
	var f := FileAccess.open(out_dir.path_join("log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(log_lines))
	f.close()
	quit()


## Plays one pitch on the real screen with real timings.
func _play_pitch(enc: PitchScreen, e: ExpeditionState) -> void:
	await _frames(10)
	while enc.runner == null or enc.runner.turn < 1:
		await process_frame
	pitch_no += 1
	var ptag := "p%02d" % pitch_no
	var keep := pitch_no <= 2 or enc.pitch.is_crux or pitch_no % 5 == 0
	var bot := PitchBot.new(style, enc.pitch.seed)
	var r := enc.runner
	var t_start := Time.get_ticks_msec()
	_say("PITCH %d '%s' (%s) height %.0f crux %s grip %d/%d hand %s" % [pitch_no, enc.header_title, enc.header_kicker, enc.pitch.height, enc.pitch.is_crux, r.grip, r.max_grip, _hand(r)])
	await _wait(0.5)
	if keep:
		await _shot(ptag + "_t1_start")
	var guard := 0
	while not enc.done and guard < 80:
		guard += 1
		var turn := r.turn
		var it := enc.pitch.intent(turn)
		_say("  turn %d: hand %s | stamina %d | mountain %s | height %.1f/%.0f grip %d" % [turn, _hand(r), r.stamina, it.get("text", "?"), r.height, enc.pitch.height, r.grip])
		# Plan on a copy the way the chosen player would.
		var plan: Array[String] = _plan(bot, r)
		var played := 0
		for key in plan:
			var i := -1
			for j in r.hand.size():
				if r.hand[j].key() == key and r.can_play(j):
					i = j
					break
			if i < 0:
				continue
			# A human looks before playing.
			enc.selected = i
			enc._update_cards()
			await _wait(0.35)
			if keep and turn == 1 and played == 0:
				await _shot(ptag + "_t1_card_picked")
			var c := r.hand[i]
			var tp := Time.get_ticks_msec()
			enc.play_card(i)
			await _wait(0.18)
			if keep and turn <= 2 and played == 1:
				await _shot(ptag + "_t%d_mid_count" % turn)
			while enc.busy:
				await process_frame
				await _clear_tips()
			_say("    play %s -> %s (%.2f s) flow %.2f brace %d" % [c.key(), ("%.1f m" % float(enc._count_total)) if c.kind == PitchCard.Kind.MOVE else "-", (Time.get_ticks_msec() - tp) / 1000.0, r.flow, r.brace])
			played += 1
			if enc.done:
				break
		if enc.done:
			break
		await _wait(0.3)
		if keep and turn <= 2:
			await _shot(ptag + "_t%d_before_end" % turn)
		var te := Time.get_ticks_msec()
		enc.end_turn()
		await _wait(0.25)
		if keep and turn <= 2:
			await _shot(ptag + "_t%d_hit" % turn)
		while enc.busy:
			await process_frame
			await _clear_tips()
		_say("    end turn: dmg %d blocked %d grip %d (%.2f s)" % [int(enc._last_damage.get("damage", 0)), int(enc._last_damage.get("blocked", 0)), r.grip, (Time.get_ticks_msec() - te) / 1000.0])
		if guard > 30:
			_say("    !! pitch is very long")
	await _wait(0.6)
	await _shot(ptag + "_result" if keep or r.fell else ptag + "_result_x")
	_say("  RESULT %s in %d turns, %.1f m (over %.1f), grip %d, %.1f s on the pitch" % ["TOPPED" if r.topped else "FELL", r.turn, r.height, r.overshoot(), r.grip, (Time.get_ticks_msec() - t_start) / 1000.0])
	enc._leave()
	await _frames(10)


func _plan(bot: PitchBot, r: PitchRunner) -> Array[String]:
	if style == PitchBot.Style.SKILLED:
		return bot.best_plan(r)
	# Other players: play their turn on a copy (without ending it) and
	# read what went to the discard, the exhausted pile and the powers.
	var copy := r.fork()
	var n_d := copy.discard.size()
	var n_x := copy.exhausted.size()
	var n_p := copy.powers.size()
	if style == PitchBot.Style.CAREFUL:
		bot._play_careful(copy)
	else:
		bot._play_novice(copy)
	var played: Array[String] = []
	for c in copy.powers.slice(n_p) + copy.exhausted.slice(n_x) + copy.discard.slice(n_d):
		played.append(c.key())
	return played


func _hand(r: PitchRunner) -> String:
	var a: PackedStringArray = []
	for c in r.hand:
		a.append(c.key())
	return ",".join(a)
