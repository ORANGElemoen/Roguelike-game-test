extends SceneTree
## Screenshots of How to play from the main menu, one per page, to look the
## pages over (before and after a change to their words or pictures).
##
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 \
##       --rendering-driver opengl3 --script res://scripts/debug/how_to_play_capture.gd -- --out=DIR [--pages=0,2,5]
##
## Uses a throwaway profile. Development tool only.

var out_dir := "/tmp/how_to_play"
var pages: Array[int] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--pages="):
			for p in a.substr(8).split(","):
				pages.append(int(p))
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	StoryScene.auto_skip = true
	SaveProfiles.root = "user://capture_howto_profiles"
	SaveProfiles.legacy_dir = "user://capture_howto_legacy/"
	SaveProfiles.wipe_all()
	var shell: GameShell = load("res://scenes/main/main_menu.tscn").instantiate()
	root.add_child(shell)
	for i in 60:
		await process_frame
	shell.profile.see_opening()
	shell.profile.save()
	shell.open_how_to(false)
	for i in 30:
		await process_frame
	var h := shell.how_to
	if pages.is_empty():
		for i in h.pages.size():
			pages.append(i)
	for i in pages:
		h._show_page(i)
		await create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out_dir.path_join("page_%02d_%s.png" % [i, h.pages[i].id]))
		print("saved page %d %s" % [i, h.pages[i].id])
	quit(0)
