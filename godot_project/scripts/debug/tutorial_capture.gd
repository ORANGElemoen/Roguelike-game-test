extends Node
## Saves screenshots of How to play and of every tip in the guided climb's
## first climb (needs a display; on a server use xvfb-run with
## --rendering-driver opengl3):
##
##   godot --resolution 1280x720 -- --capture-tutorial=/tmp/tutorial
##
## Uses its own tutorial progress file, so the player's is never touched.

var out_dir: String = "/tmp/tutorial"
var shell: GameShell
var _n: int = 0


func _ready() -> void:
	shell = get_parent()
	DirAccess.make_dir_recursive_absolute(out_dir)
	# Profiles, saves and tips in a capture folder, never the player's own.
	SaveProfiles.root = "user://capture_tutorial_profiles"
	SaveProfiles.legacy_dir = "user://capture_tutorial_legacy/"
	SaveProfiles.wipe_all()
	TutorialProgress.delete()
	_run.call_deferred()


func _shot(name: String, frames: int = 8) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_n += 1
	var file := "%02d_%s.png" % [_n, name]
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(file))
	print("saved %s" % file)


func _run() -> void:
	RunSave.delete()
	shell.refresh_menu()
	shell.menu._set_focus(shell.menu.buttons.find(shell.menu.how_button))
	await _shot("main_menu_how_to_play", 30)
	shell.open_how_to(false)
	await _shot("how_to_play_goal")
	for want in [&"windows", &"build", &"targets", &"keys"]:
		for i in shell.how_to.pages.size():
			if shell.how_to.pages[i].id == want:
				shell.how_to._show_page(i)
		await _shot("how_to_play_%s" % want)
	# The guided climb.

	shell.how_to.handle_key(KEY_ENTER)
	await _lesson_shots()
	for n in shell.game.expedition.reachable():
		if n.is_climb():
			shell.game.map_screen.select(n.id)
			shell.game.map_screen.handle_key(KEY_ENTER)
			break
	# Every lesson until back on the mountain.
	while not TutorialProgress.has_seen(&"map_back"):
		await _drive_to_lesson()
		await _lesson_shots()
	shell.game.map_screen.handle_key(KEY_D)
	await _drive_to_lesson()
	await _lesson_shots()
	shell.game.deck_editor.close()
	await _frames(10)
	shell.open_pause()
	await _shot("pause_menu")
	shell.pause_menu.handle_key(KEY_DOWN)
	shell.pause_menu.handle_key(KEY_DOWN)
	shell.pause_menu.handle_key(KEY_ENTER)
	await _shot("how_to_play_from_pause")
	TutorialProgress.delete()
	RunSave.delete()
	print("CAPTURE DONE")
	get_tree().quit(0)


## Plays on (continue, the safer route at a hazard, Supplies as the reward)
## until the coach shows its next lesson.
func _drive_to_lesson() -> void:
	for f in 20000:
		await get_tree().process_frame
		if shell.coach.is_showing():
			return
		if shell.coach.moment() != &"" or shell.game == null:
			continue
		var g := shell.game
		if g.reward_screen.is_open():
			_press(KEY_4)
			_press(KEY_ENTER)
			continue
		var enc = g.encounter
		if enc == null:
			continue
		enc.presenter.playback_speed = 2.0
		if enc.hud.window_open():
			if enc.runner.window.kind == DecisionWindow.Kind.HAZARD and not enc.runner.window.acted:
				enc.handle_key(KEY_S)
				enc.handle_key(KEY_S)
			else:
				enc.handle_key(KEY_ENTER)
		elif enc.is_section_over():
			enc.handle_key(KEY_ENTER)


## Waits for the coach, then saves a picture of each tip in its lesson.
func _lesson_shots() -> void:
	for f in 600:
		if shell.coach.is_showing():
			break
		await get_tree().process_frame
	var lesson := shell.coach.lesson_id
	while shell.coach.is_showing() and shell.coach.lesson_id == lesson:
		await _shot("tip_%s_%d" % [lesson, shell.coach.tip_index + 1], 12)
		shell.coach.next_tip()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _press(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = true
	get_viewport().push_input(ev)
	var up := ev.duplicate()
	up.pressed = false
	get_viewport().push_input(up)
