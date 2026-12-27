extends SceneTree
## Frames of the map and event screens for reports (map and event screen
## feel pass, 27 Dec 2026): panels sliding in, a route point leaning in and
## popping when picked, the go plaque, a refused point, the burst on the way
## to an event, then the event dealing in, a choice hovered and picked, the
## result writing in with its lines stamping and a gamble's stamp. With
## --frames it also saves frame runs for clips (map_*, event_*, gamble_*).
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1280x720 --script res://scripts/debug/map_event_feel_capture.gd -- --seed=7 --out=DIR [--frames]

const SCENE := "res://scenes/main/expedition.tscn"
var out_dir := "/tmp/map_event_feel"
var frames := false
var game: ExpeditionGame


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a == "--frames":
			frames = true
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	game = load(SCENE).instantiate()
	root.add_child(game)
	var ms := game.map_screen
	var e := game.expedition
	await _secs(2.2)
	# Stand just below an Act I event, with Supplies to spend.
	var ev: MapNode = null
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.EVENT and n.act == 0 and not n.prev.is_empty():
			ev = n
			break
	if ev == null:
		printerr("no event on this mountain")
		quit(1)
		return
	e.current_id = ev.prev[0]
	if not e.visited.has(e.current_id):
		e.visited.append(e.current_id)
	e.grip = 52
	e.deck.add_supplies(40)
	ms.refresh(false)
	ms.select(-2)
	ms.view.focus_on_current(false)
	await _secs(1.0)
	# The panels sliding in.
	ms.play_intro()
	await _secs(0.12)
	await _shot("map_01_panels_sliding_in")
	await _secs(0.7)
	await _shot("map_02_at_rest")
	# Hover a point in reach: it leans in, a glint runs round it.
	var reach := e.reachable()
	var other: MapNode = null
	for r in reach:
		if r.id != ev.id:
			other = r
	var p := ms.view.screen_pos(ev.id)
	if frames:
		await _frames_of("map", 0, 6, func() -> void: pass)
	await _move(p)
	await _secs(0.06)
	await _shot("map_03_hover_leaning_in")
	if frames:
		await _frames_of("map", 6, 14, func() -> void: pass)
	await _secs(0.3)
	await _shot("map_04_hover")
	# Click it: it pops, a ripple goes out, the go plaque pops up and glows.
	_button(p, true)
	_button(p, false)
	await _secs(0.09)
	await _shot("map_05_picked_ripple")
	if frames:
		await _frames_of("map", 20, 22, func() -> void: pass)
	await _secs(0.5)
	await _shot("map_06_picked_go_plaque")
	# A point out of reach shakes its head.
	var far: MapNode = null
	for n in e.map.nodes:
		if n.act == 0 and not e.can_enter(n.id) and n.id != e.current_id:
			var q := ms.view.screen_pos(n.id)
			if Rect2(Vector2(340, 120), Vector2(560, 460)).has_point(q) and q.distance_to(p) > 90:
				far = n
				break
	if far != null:
		var fq := ms.view.screen_pos(far.id)
		await _move(fq)
		_button(fq, true)
		_button(fq, false)
		await _secs(0.05)
		await _shot("map_07_out_of_reach_shake")
		await _secs(0.9)
		await _move(p)
		ms.select(ev.id)
		await _secs(0.5)
	# Go: the burst.
	ms.handle_key(KEY_ENTER)
	var es := game.event_screen
	if frames:
		# One run of frames: the burst, then the event dealing in.
		await _frames_of("event", 0, 50, func() -> void: pass)
	else:
		await _secs(0.07)
		await _shot("map_08_go_burst")
		await _until(func() -> bool: return game.event_screen.is_open())
		# The event dealing in.
		await _secs(0.14)
		await _shot("event_01_dealing_in")
	await _until(func() -> bool: return game.event_screen.is_open())
	await _secs(0.8)
	await _shot("event_02_open")
	# Hover the first choice, then pick it.
	var row_at: Vector2 = es._rows[0].get_global_rect().get_center()
	await _move(row_at)
	await _secs(0.18)
	await _shot("event_03_choice_hover_shine")
	await _secs(0.5)
	_button(row_at, true)
	_button(row_at, false)
	await _secs(0.4)
	await _shot("event_04_choice_picked")
	if frames:
		await _frames_of("event", 50, 10, func() -> void: pass)
	# Take it: the row stays a beat, the others slide away, then the result.
	_key(KEY_ENTER)
	await _secs(0.14)
	await _shot("event_05_taking")
	if frames:
		await _frames_of("event", 60, 120, func() -> void: pass)
	else:
		await _secs(0.5)
		await _shot("event_06_result_writing")
	await _secs(1.4)
	await _shot("event_07_result_done")
	_key(KEY_ENTER)
	await _until(func() -> bool: return ms.accepting_input)
	await _secs(0.25)
	await _shot("map_09_back_supplies_counting")
	await _secs(1.0)
	await _shot("map_10_back")
	# A gamble: the stamp.
	for id in [&"buried_cache", &"snow_bridge", &"fixed_rope"]:
		var node := MapNode.new()
		node.id = 7000
		node.act = 1 if id == &"snow_bridge" else 0
		node.kind = MapNode.Kind.EVENT
		node.event_id = id
		var visit := MapEventVisit.make(e, node, CardPool.load_all())
		var gi := -1
		for k in visit.choice_count():
			if visit.event.choices[k].is_gamble() and visit.why_not(k, e) == "":
				gi = k
				break
		if gi < 0:
			continue
		es.open(e, visit, game.config.acts[node.act])
		await _secs(0.9)
		es.debug_select(gi)
		await _secs(0.4)
		es.debug_take(gi)
		if frames:
			await _frames_of("gamble", 0, 120, func() -> void: pass)
		else:
			await _secs(0.48)
			await _shot("event_08_gamble_stamp")
		await _secs(1.2)
		await _shot("event_09_gamble_%s" % ("paid_off" if visit.success else "went_wrong"))
		_key(KEY_ENTER)
		await _secs(0.4)
		break
	print("map and event feel frames saved to ", out_dir)
	quit(0)


## Saves [param n] frames, one every 1/30 s, named prefix_NNN from [param start].
## Game time runs slowly meanwhile (TIME_SCALE), and every drawn frame is
## saved, so a clip plays smoothly however slowly the machine draws.
const TIME_SCALE := 0.12
func _frames_of(prefix: String, start: int, n: int, _each: Callable) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir.path_join("frames"))
	Engine.time_scale = TIME_SCALE
	for k in n:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out_dir.path_join("frames/%s_%03d.png" % [prefix, start + k]))
	Engine.time_scale = 1.0


func _move(at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	root.push_input(ev)
	await process_frame


func _button(at: Vector2, down: bool, b: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = at
	ev.global_position = at
	ev.button_index = b
	ev.pressed = down
	root.push_input(ev)


func _key(k: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	root.push_input(ev)


func _secs(t: float) -> void:
	await create_timer(t).timeout


func _until(cond: Callable, timeout: float = 20.0) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await process_frame
		t += 1.0 / 60.0


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
