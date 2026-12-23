extends Node
## Saves screenshots of the story scenes (LoreText, StoryScene): the
## opening, a summit with June's page and Juniper House, being sent down,
## the longest page and June's pages from Progress. Throwaway profile.
## Needs a display; on a server use xvfb-run with --rendering-driver opengl3:
##
##   godot --resolution 1280x720 -- --capture-story=/tmp/story

var out_dir: String = "/tmp/story"
var shell: GameShell


func _ready() -> void:
	shell = get_parent()
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _shot(name: String, frames: int = 14) -> void:
	for i in frames:
		await get_tree().process_frame
	# The words write themselves in: show them whole.
	shell.story._set_reveal(1.0)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved %s" % name)


func _run() -> void:
	# Profiles, saves and tips in a capture folder, never the player's own.
	SaveProfiles.root = "user://capture_story_profiles"
	SaveProfiles.legacy_dir = "user://capture_story_legacy/"
	SaveProfiles.wipe_all()
	PlayerProfile.delete()
	shell.profile = PlayerProfile.current()
	var story := shell.story
	story.play(LoreText.opening_panels())
	for i in LoreText.OPENING.size():
		await _shot("0%d_opening_%d" % [i + 1, i + 1])
		story.next()  # the line is whole, so this turns the panel
	story.play(LoreText.summit_panels(0, true, true))
	for i in 4:
		await _shot("1%d_summit_%d" % [i + 1, i + 1])
		story.next()  # the line is whole, so this turns the panel
	story.play([LoreText.page_panel(8)])
	await _shot("20_page_grade_8")
	story.skip()
	story.play([LoreText.SENT_DOWN])
	await _shot("21_sent_down")
	story.skip()
	shell.profile.pages_read.assign([0, 1, 2])
	shell.open_progress()
	await _shot("30_progress_with_pages_button", 40)
	shell.open_register()
	shell.register_book.select(1)
	await _shot("31_junes_pages")
	PlayerProfile.delete()
	get_tree().quit()
