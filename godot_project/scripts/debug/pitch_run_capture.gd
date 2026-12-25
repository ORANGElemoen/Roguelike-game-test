extends SceneTree
## Screenshots of the v0.3 run for reports: the map, a pitch in the run,
## the card pick after it, Prue's stall and the deck view.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 \
##       --script res://scripts/debug/pitch_run_capture.gd -- --out=DIR

const EXPEDITION_SCENE := "res://scenes/main/expedition.tscn"

var game: ExpeditionGame
var out_dir := "user://pitch_run_capture"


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
	await _shot("1_map")
	var first: MapNode = null
	for n in game.expedition.reachable():
		if n.is_climb():
			first = n
			break
	game.map_screen.select(first.id)
	await _frames(20)
	await _shot("1b_map_pitch_panel")
	game.map_screen.handle_key(KEY_ENTER)
	while game.encounter == null or game.loading.is_busy():
		await process_frame
	await _frames(30)
	await _shot("2_pitch_turn")
	var enc := game.encounter as PitchScreen
	_press(KEY_1)
	await _frames(20)
	await _shot("3_pitch_card_picked")
	var bot := PitchBot.new(PitchBot.Style.SKILLED, enc.pitch.seed)
	enc.selected = -1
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
	while not enc.is_section_over():
		await process_frame
	await _frames(20)
	await _shot("4_pitch_result")
	enc._leave()
	while not game.pick_screen.is_open():
		await process_frame
	await _frames(30)
	await _shot("5_card_pick")
	_press(KEY_1)
	await _frames(4)
	_press(KEY_1)
	while game.encounter != null or game.loading.is_busy():
		await process_frame
	await _frames(40)
	await _shot("6_map_after_pitch")
	for n in game.expedition.reachable():
		if n.kind == MapNode.Kind.REST_CAMP or n.kind == MapNode.Kind.SUPPLY_CACHE:
			game.map_screen.select(n.id)
			await _frames(20)
			await _shot("6b_map_camp_panel")
			game.map_screen.select(-1)
			break
	game.map_screen.handle_key(KEY_D)
	await _frames(30)
	await _shot("7_deck_view")
	_press(KEY_ESCAPE)
	await _frames(5)
	game.expedition.deck.add_supplies(200)
	for n in game.expedition.map.nodes:
		if n.kind == MapNode.Kind.SHOP:
			game.visit_trader(n)
			break
	await _frames(30)
	await _shot("8_prue_stall")
	print("saved to %s" % ProjectSettings.globalize_path(out_dir))
	quit(0)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))


func _press(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = true
	root.push_input(ev)
	var up := ev.duplicate()
	up.pressed = false
	root.push_input(up)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
