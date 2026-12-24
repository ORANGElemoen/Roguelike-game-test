extends SceneTree
## Pictures of June's handwriting going down line by line (StoryScene,
## InkWriter). Needs a display; on a server:
##
##   xvfb-run -s "-screen 0 1280x720x24" godot --path godot_project \
##       --rendering-driver opengl3 --resolution 1280x720 \
##       --script res://scripts/debug/ink_capture.gd -- --out=/tmp/ink

var out_dir := "/tmp/ink"
## With --frames, also saves every frame of the first 10 seconds (for a clip).
var frames := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a == "--frames":
			frames = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	var story := StoryScene.new()
	root.add_child(story)
	story.play([LoreText.page_panel(8)])
	if frames:
		DirAccess.make_dir_recursive_absolute(out_dir.path_join("frames"))
		var n := 0
		while story._ink_time < 10.0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(out_dir.path_join("frames/%04d.jpg" % n), 0.85)
			n += 1
		quit()
		return
	for t in [1.5, 4.0, 9.0]:
		while story._ink_time < t:
			await process_frame
		await _shot(story, "ink_%04.1fs" % t)
	story._set_reveal(1.0)
	await _shot(story, "ink_done")
	story.play([LoreText.page_panel(0)])
	story._set_reveal(1.0)
	await _shot(story, "ink_grade_0")
	quit()


func _shot(story: StoryScene, name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name.replace(".", "_") + ".png"))
	print("saved %s (ink %.1f s of %.1f)" % [name, story._ink_time, story._ink_total()])
