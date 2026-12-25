extends SceneTree
## Screenshots of the v0.3 camp choice (Rest or Train), the Train pick and
## Prue's stall with "Lighten the pack", for reports.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 \
##       --script res://scripts/debug/camp_choice_capture.gd -- --out=DIR

var out_dir := "user://camp_choice"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	ExpeditionGame.use_pitch = true
	var config: ExpeditionConfig = load("res://resources/expedition/expedition_config.tres")
	var e := RunSetup.make(config, 5, 0, &"alpinist")
	e.begin_pitch_run()
	e.grip = 41
	var bg := ColorRect.new()
	bg.color = Color(0.18, 0.15, 0.14)
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	var pick := PitchPickScreen.new()
	root.add_child(pick)
	var items: Array = [
		{"kind": "service", "id": &"rest", "text": "+18 Grip.\nYou have %d of %d." % [e.grip, e.max_grip]},
		{"kind": "service", "id": &"train", "text": "Upgrade one card in your deck. No Grip back."},
	]
	pick.choose.call_deferred("REST CAMP", "Rest by the fire, or spend the evening training.", items, "Rest")
	await _shot("1_rest_or_train")
	pick.chosen.emit(1)
	await _frames(3)
	var cards: Array = e.train_options().map(func(k: String) -> Dictionary: return {"kind": "card", "id": k + "+"})
	pick.choose.call_deferred("TRAIN", "Pick a card to upgrade. Each shows how it climbs once trained.", cards, "Rest instead")
	await _shot("2_train_pick")
	pick.chosen.emit(-1)
	await _frames(3)
	e.deck.add_supplies(160)
	var node := MapNode.new()
	node.kind = MapNode.Kind.SHOP
	node.id = 9
	var stock := e.prue_stock(node)
	pick.choose.call_deferred("PRUE'S STALL", "\"Something for the climb?\"", stock, "Leave", e.deck.supplies)
	await _shot("3_prue_lighten")
	quit()


func _shot(name: String) -> void:
	await _frames(12)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))


func _frames(n: int) -> void:
	for i in n:
		await process_frame
