extends Node
## Saves screenshots of the loading screens (part way through, so the bar
## and its numbers show) and of the screens with full-screen paintings
## (needs a display; on a server use xvfb-run with --rendering-driver opengl3):
##
##   godot --resolution 1920x1080 -- --capture-loading=/tmp/loading

var out_dir: String = "/tmp/loading"
var shell: GameShell


func _ready() -> void:
	shell = get_parent()
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved %s" % name)


func _shot(name: String, frames: int = 8) -> void:
	for i in frames:
		await get_tree().process_frame
	await _save(name)


## Saves one picture while the loading screen is part way (between
## [param lo] and [param hi]), then waits for the load to end.
func _catch_loading(name: String, lo: float = 0.05, hi: float = 0.95) -> void:
	var saved := false
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 60000:
		await get_tree().process_frame
		var l := shell.loading
		if not saved and l.is_showing() and l.progress >= lo and l.progress <= hi and l._view.modulate.a > 0.95:
			await _save(name)
			saved = true
		if saved and not l.is_busy():
			return
		if not saved and not l.is_busy() and Time.get_ticks_msec() - t > 400:
			print("no loading screen for %s" % name)
			return


func _run() -> void:
	RunSave.delete()
	await _shot("_skip", 20)
	# Start run: the files load on threads (the bar follows them).
	shell.start_new_run(7)
	await _catch_loading("01_start_run_loading", 0.0, 0.99)
	await _shot("_skip", 10)
	# Into a climb: first climb of Act I shows its loading screen.
	for n in shell.game.expedition.reachable():
		if n.is_climb():
			shell.game.map_screen.select(n.id)
			shell.game.map_screen.handle_key(KEY_ENTER)
			break
	await _catch_loading("02_first_climb_of_act_loading", 0.55, 0.99)
	await _shot("03_climb_after_loading", 12)
	shell.back_to_menu()
	await _shot("_skip", 6)
	# Load save: the timing from last time gives "about ... left".
	RunSave.delete()
	await shell.start_new_run(9)
	shell.save_run()
	shell.back_to_menu()
	await _shot("_skip", 6)
	shell.load_saved_run()
	await _catch_loading("04_load_save_loading", 0.6, 0.99)
	await _shot("_skip", 10)
	# The trader screen with the stall painting.
	var e := shell.game.expedition
	var shop: MapNode = null
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.SHOP:
			shop = n
			break
	if shop != null:
		shell.game.trader_screen.open(e, e.trader_stock(shop, CardPool.load_all()))
		await _shot("05_trader_with_stall_painting", 20)
		shell.game.trader_screen.visible = false
		shell.game.trader_screen._open = false
	# The end screens over their paintings.
	e.current_id = e.map.crux_ids[2]
	e.status = ExpeditionState.Status.WON
	e.end_reason = LoreText.SUMMIT_REASON
	shell.end_screen.show_run(e, shell.stats if shell.stats != null else RunStats.begin(e))
	await _shot("06_end_success_painting", 20)
	shell.end_screen.close()
	e.status = ExpeditionState.Status.LOST
	e.end_reason = LoreText.FALL_REASON % ["The Old Buttress", "Grip ran out on a difficult move."]
	shell.end_screen.show_run(e, shell.stats if shell.stats != null else RunStats.begin(e))
	await _shot("07_end_failed_painting", 20)
	shell.end_screen.close()
	shell.back_to_menu()
	RunSave.delete()
	DirAccess.remove_absolute(out_dir.path_join("_skip.png"))
	get_tree().quit(0)
