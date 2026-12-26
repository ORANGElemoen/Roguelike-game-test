extends SceneTree
## Screenshots of the 26 Dec 2026 playtest fixes: the floating numbers and
## the mountain's hit on the pitch, the result's veil, one band for two of
## the same rock (wall and map), the gear rack reordered in the deck view,
## the swap when the rack is full, gear paintings, the long map toast, and
## a kit unlock on the end screen.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1280x720 --script res://scripts/debug/playtest_polish_capture.gd -- --out=DIR

const EXPEDITION_SCENE := "res://scenes/main/expedition.tscn"

var game: ExpeditionGame
var out_dir := "/tmp/polish26"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	ExpeditionGame.use_pitch = true
	StoryScene.auto_skip = true
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	game = load(EXPEDITION_SCENE).instantiate()
	root.add_child(game)
	await _frames(3)
	game.new_expedition(7)
	await _frames(40)
	# The map: a pitch whose rock repeats, in the route panel.
	var dup: MapNode = null
	for n in game.expedition.map.nodes:
		if n.is_climb() and n.act == 0:
			var pd := game.expedition.make_pitch(n)
			if pd.bands[0] == pd.bands[1] or pd.bands[1] == pd.bands[2]:
				dup = n
				break
	if dup != null:
		game.map_screen._on_hover(dup.id)
		await _frames(20)
		await _shot("map_route_panel_rock")
	game.map_screen.toast("Camp above The Old Buttress: +13 Grip. Act II · The Glacier: blue, white and very loud. The snow bridges lie.", UIStyle.GOLD, 6.0)
	await _frames(10)
	await _shot("map_long_toast")
	# A pitch: a card's metres, then the mountain's hit as it lands.
	var first: MapNode = null
	for n in game.expedition.reachable():
		if n.is_climb():
			first = n
			break
	game.map_screen.select(first.id)
	await _frames(5)
	game.map_screen.handle_key(KEY_ENTER)
	while game.encounter == null or game.loading.is_busy():
		await process_frame
	await _frames(30)
	var enc := game.encounter as PitchScreen
	enc.hints_allowed = false
	var mv := -1
	for j in enc.runner.hand.size():
		if enc.runner.hand[j].kind == PitchCard.Kind.MOVE:
			mv = j
			break
	if mv >= 0:
		enc.play_card(mv)
		await _secs(0.32)
		await _shot("pitch_move_lands")
		while enc.busy:
			await process_frame
	var br := -1
	for j in enc.runner.hand.size():
		if enc.runner.hand[j].id == &"chalk_up":
			br = j
			break
	if br >= 0:
		enc.play_card(br)
		await _secs(0.12)
		await _shot("pitch_brace_set")
		while enc.busy:
			await process_frame
	enc.end_turn()
	await _secs(0.22)
	await _shot("pitch_mountain_hits")
	while enc.busy:
		await process_frame
	# Play it out to the result.
	var bot := PitchBot.new(PitchBot.Style.SKILLED, enc.pitch.seed)
	while not enc.runner.is_over():
		for key in bot.best_plan(enc.runner):
			for j in enc.runner.hand.size():
				if enc.runner.hand[j].key() == key and enc.runner.can_play(j):
					await enc.play_card(j)
					break
			if enc.runner.is_over():
				break
		if not enc.runner.is_over():
			await enc.end_turn()
	await _secs(0.6)
	await _shot("pitch_result")
	enc._leave()
	await _frames(10)
	# Close the reward picks.
	for k in 4:
		if game.pick_screen.is_open():
			_press(KEY_S)
			await _frames(10)
	await _frames(20)
	# Gear paintings on a gear pick.
	var picks: Array = [&"sticky_rubber", &"belay_plate", &"headlamp"].map(func(g) -> Dictionary: return {"kind": "gear", "id": g})
	game.pick_screen.choose("STORM PITCH DONE", "Pick a piece of gear for your rack. It fires on every move, left to right.", picks, "No gear")
	await _frames(20)
	await _shot("gear_paintings")
	_press(KEY_S)
	await _frames(10)
	# The deck view's rack, with a piece picked up.
	var e := game.expedition
	e.gear.clear()
	for g in [&"ice_axe", &"chalk_bag", &"crimp_tape", &"headlamp"]:
		e.add_gear(g)
	game.map_screen.handle_key(KEY_D)
	await _frames(10)
	await _shot("deck_view_rack")
	_press(KEY_TAB)
	await _frames(4)
	_press(KEY_TAB)
	await _frames(4)
	await _shot("deck_view_rack_picked_up")
	_press(KEY_LEFT)
	await _frames(6)
	await _shot("deck_view_rack_moved")
	_press(KEY_ENTER)
	await _frames(2)
	_press(KEY_ESCAPE)
	await _frames(6)
	# A full rack asks which piece to swap.
	e.gear.clear()
	for g in [&"chalk_bag", &"old_cams", &"crimp_tape", &"jug_gloves", &"ice_axe"]:
		e.add_gear(g)
	if game.has_method("_rack_gear"):
		game.call("_rack_gear", &"headlamp")
		await _frames(20)
		await _shot("full_rack_swap")
		_press(KEY_S)
		await _frames(10)
	# A kit unlock on the end screen.
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	var bg := ColorRect.new()
	bg.color = UIStyle.CHARCOAL
	bg.size = holder.size
	holder.add_child(bg)
	var reveal := UnlockReveal.new()
	reveal.position = Vector2(340, 240)
	reveal.size = Vector2(600, 240)
	holder.add_child(reveal)
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.add_child(holder)
	root.add_child(layer)
	reveal.set_items([{"kind": "milestone", "id": &"clear_act_1"}])
	reveal.show_all()
	await _secs(2.5)
	await _shot("end_screen_kit_unlock")
	quit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)


func _press(key: Key) -> void:
	for p in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.pressed = p
		root.push_input(ev)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _secs(s: float) -> void:
	await create_timer(s).timeout
