extends SceneTree
## Hammers the real game with random input to shake out bugs (polish pass,
## 27 Dec 2026): clicks, drags, right-clicks and keys at random moments,
## most of them aimed at something that can be pressed, from the main menu
## through whole runs. It says when nothing has changed for a long time (the
## game is stuck) and prints how far it got; grep the log for SCRIPT ERROR.
##
##   godot --headless --path . --script res://scripts/debug/monkey.gd -- --monkey=7 --secs=60 [--speed=4]
##
## Uses throwaway profiles. Development tool only.

var rng := RandomNumberGenerator.new()
var secs := 60.0
var speed := 4.0
var shell: GameShell
var events := 0
var last_state := ""
var last_change := 0
var seen := {}
var worst_still := 0.0


func _initialize() -> void:
	var s := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--monkey="):
			s = int(a.substr(9))
		elif a.begins_with("--secs="):
			secs = float(a.substr(7))
		elif a.begins_with("--speed="):
			speed = float(a.substr(8))
	rng.seed = s
	SaveProfiles.root = "user://monkey_profiles_%d" % s
	SaveProfiles.legacy_dir = "user://monkey_legacy_%d/" % s
	_run.call_deferred()


func _run() -> void:
	SaveProfiles.wipe_all()
	RunSave.delete()
	PlayerProfile.delete()
	TutorialProgress.delete()
	shell = load("res://scenes/main/main_menu.tscn").instantiate()
	root.add_child(shell)
	for i in 30:
		await process_frame
	Engine.time_scale = speed
	var t0 := Time.get_ticks_msec()
	last_change = t0
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		await process_frame
		if not is_instance_valid(shell):
			break
		if rng.randf() < 0.55:
			_poke()
		_watch()
	print("MONKEY events %d, states seen %d, longest without a change %.1f s" % [events, seen.size(), worst_still])
	var keys := seen.keys()
	keys.sort()
	for k in keys:
		print("  %5d  %s" % [seen[k], k])
	quit()


func _state() -> String:
	var g := shell.game
	if shell.pause_menu.is_open():
		return "pause"
	if shell.end_screen.is_open():
		return "end screen"
	if g == null:
		return "menu"
	if shell.loading.is_busy():
		return "loading"
	if g.peeking:
		return "looking at the map"
	if g.pitch_deck_view.is_open() or (g.encounter is PitchScreen and g.encounter.pile_view.is_open()):
		return "deck or pile"
	if g.pick_screen.is_open():
		return "pick: " + g.pick_screen.heading
	if g.event_screen.is_open():
		return "event"
	if g.encounter is PitchScreen:
		return "pitch"
	return "map"


func _watch() -> void:
	var g := shell.game
	var st := _state()
	seen[st] = int(seen.get(st, 0)) + 1
	var full := st
	if g != null and g.expedition != null:
		full += " %d %d %d" % [g.expedition.visited.size(), g.expedition.grip, g.expedition.deck.supplies]
		if g.encounter is PitchScreen and g.encounter.runner != null:
			full += " %d %d" % [g.encounter.runner.turn, g.encounter.runner.cards_played]
	var now := Time.get_ticks_msec()
	if full != last_state:
		last_state = full
		last_change = now
	var still := (now - last_change) / 1000.0
	if still > worst_still:
		worst_still = still
	if still > 14.0:
		print("MONKEY STUCK for %.0f s in: %s" % [still, full])
		last_change = now
		_key(KEY_ESCAPE)


func _poke() -> void:
	events += 1
	var g := shell.game
	var st := _state()
	var r := rng.randf()
	if st == "menu" and r < 0.3:
		_key(KEY_ENTER)
		return
	if st == "pause" and r < 0.4:
		_key(KEY_ESCAPE)
		return
	if r < 0.02:
		_key(KEY_ESCAPE)
	elif r < 0.45:
		_key([KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_ENTER, KEY_ENTER, KEY_SPACE, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_D, KEY_H, KEY_S, KEY_TAB, KEY_M, KEY_U, KEY_HOME][rng.randi() % 19])
	elif st == "pitch" and r < 0.85:
		var enc := g.encounter as PitchScreen
		if not enc.views.is_empty() and rng.randf() < 0.85:
			var v: PitchCardView = enc.views[rng.randi() % enc.views.size()]
			if is_instance_valid(v):
				var at := v.get_global_rect().get_center()
				if rng.randf() < 0.25:
					_drag(at, at + Vector2(rng.randf_range(-200, 200), rng.randf_range(-400, 40)))
				else:
					_click(at, MOUSE_BUTTON_RIGHT if rng.randf() < 0.04 else MOUSE_BUTTON_LEFT)
		else:
			_click(enc._end_btn.get_global_rect().get_center())
	elif st.begins_with("pick") and r < 0.85 and not g.pick_screen._nodes.is_empty():
		var n: Control = g.pick_screen._nodes[rng.randi() % g.pick_screen._nodes.size()]
		_click(n.get_global_rect().get_center())
	elif st == "map" and r < 0.8 and g.expedition != null:
		var reach := g.expedition.reachable()
		if not reach.is_empty():
			var at := g.map_screen.view.screen_pos(reach[rng.randi() % reach.size()].id)
			_click(at)
			_click(at)
	else:
		_click(Vector2(rng.randf() * 1280.0, rng.randf() * 720.0))


func _key(k: Key) -> void:
	for p in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.pressed = p
		root.push_input(e)


func _move(at: Vector2, held: bool = false) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(m, true)


func _button(at: Vector2, down: bool, which: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = which
	e.pressed = down
	e.position = at
	e.global_position = at
	root.push_input(e, true)


func _click(at: Vector2, which: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	_move(at)
	_button(at, true, which)
	_button(at, false, which)


func _drag(a: Vector2, b: Vector2) -> void:
	_move(a)
	_button(a, true)
	for k in 5:
		await process_frame
		_move(a.lerp(b, (k + 1) / 5.0), true)
	_button(b, false)
