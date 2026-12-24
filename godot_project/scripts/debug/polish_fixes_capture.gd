extends Node
## Before and after pictures for the polish fixes (24 Dec 2026): the card
## tooltip beside What's ahead in a pause, Prue's stall and the run setup.
## Development tool only, one part per run (climbs draw slowly here):
##
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 \
##       -- --capture-polishfix=/tmp/pf --polishfix-part=setup|trader|tooltip
##
## Uses a throwaway profile and save, so the player's own are never touched.

var out_dir: String = "/tmp/polishfix"
var part: String = "setup"
var prefix: String = ""
var shell: GameShell


func _ready() -> void:
	shell = get_parent()
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	StoryScene.auto_skip = true
	SaveProfiles.root = "user://capture_polishfix_profiles"
	SaveProfiles.legacy_dir = "user://capture_polishfix_legacy/"
	SaveProfiles.wipe_all()
	RunSave.delete()
	PlayerProfile.delete()
	shell.profile = PlayerProfile.current()
	shell.refresh_menu()
	var res := "%dx%d" % [_res().x, _res().y]
	match part:
		"setup":
			shell.profile.highest_grade = 8
			shell.open_run_setup()
			await _shot("run_setup_%s" % res, 90)
			shell.run_setup.set_grade(6)
			await _shot("run_setup_grade6_%s" % res, 60)
			shell.run_setup.handle_key(KEY_ESCAPE)
			await _frames(20)
			# Every kit open, each kit's text in turn.
			for id in Unlocks.KITS:
				var m := Unlocks.milestone_for_kit(id)
				if not m.is_empty() and not shell.profile.has_unlocked(m.id):
					shell.profile.unlocked.append(m.id)
			shell.open_run_setup()
			await _frames(90)
			for i in Unlocks.KITS.size():
				shell.run_setup.set_kit(i)
				await _shot("run_setup_kit%d_%s" % [i + 1, res], 50)
		"trader":
			await shell.start_new_run(7)
			await _frames(30)
			var game := shell.game
			var e := game.expedition
			for n in e.map.nodes:
				if n.kind == MapNode.Kind.SHOP and not n.prev.is_empty():
					e.current_id = n.prev[0]
					e.deck.add_supplies(180)
					game.map_screen.refresh(false)
					game.map_screen._on_click(n.id)
					game.map_screen._confirm_selected()
					break
			await _until(func() -> bool: return game.trader_screen.is_open(), 900)
			await _wait(1.2)
			await _shot("trader_%s" % res, 10)
			# Again once Mags's first-trader tip has gone.
			await _wait(14.0)
			await _shot("trader_notes_%s" % res, 10)
		"tooltip":
			await shell.start_new_run(5)
			await _frames(30)
			var game := shell.game
			for n in game.expedition.reachable():
				if n.is_climb():
					game.map_screen._on_click(n.id)
					game.map_screen._confirm_selected()
					break
			await _until(func() -> bool: return game.encounter != null and game.encounter.hud.window_open() and not game.loading.is_busy(), 2400)
			await _wait(1.5)
			var d: DecisionWindowUI = game.encounter.hud.decision
			InputMode.set_device(InputMode.Device.KEYBOARD)
			# Walk the hand: every card's tooltip, one picture each.
			var shot := 0
			for i in d._options.size():
				d.key_cycle(1)
				await _wait(0.5)
				if d.selected_id() != "" and get_node("/root/CardTips").is_showing():
					shot += 1
					await _shot("tooltip_card%d_%s" % [shot, res], 3)
	get_tree().quit(0)


func _shot(name: String, frames: int = 8) -> void:
	await _frames(frames)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(prefix + name + ".png"))
	print("saved %s" % name)


## The size the screen is drawn at (the window, not the 1280x720 canvas).
func _res() -> Vector2i:
	return get_viewport().get_texture().get_image().get_size()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(cond: Callable, max_frames: int) -> void:
	var n := 0
	while not cond.call() and n < max_frames:
		await get_tree().process_frame
		n += 1
