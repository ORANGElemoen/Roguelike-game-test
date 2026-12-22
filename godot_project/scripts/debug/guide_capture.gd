extends Node
## Saves a screenshot of every How to play page, opened from the main menu
## (needs a display; on a server use xvfb-run -a, Forward+ needs Vulkan):
##
##   godot --resolution 1280x720 -- --capture-guide=/tmp/guide
##
## Add --guide-enlarge to also save each page's picture opened full size.

var out_dir: String = "/tmp/guide"
var enlarge: bool = false
var shell: GameShell


func _ready() -> void:
	shell = get_parent()
	enlarge = "--guide-enlarge" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _shot(name: String, frames: int = 10) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved %s.png" % name)


func _run() -> void:
	await _shot("00_main_menu", 30)
	shell.open_how_to(false)
	for i in shell.how_to.pages.size():
		shell.how_to._show_page(i)
		var id := String(shell.how_to.pages[i].id)
		await _shot("%02d_%s" % [i + 1, id])
		if enlarge and shell.how_to.picture_shown():
			# A mark lit up, as when the mouse points at its number.
			shell.how_to._picture.hovered = 1
			shell.how_to._picture.queue_redraw()
			await _shot("%02d_%s_mark_lit" % [i + 1, id])
			shell.how_to._picture.hovered = -1
			if shell.how_to.open_zoom():
				await _shot("%02d_%s_bigger" % [i + 1, id])
				shell.how_to.handle_key(KEY_ESCAPE)
	print("CAPTURE DONE")
	get_tree().quit(0)
