extends Node
## Saves stills of the walk out of the inn (WalkOutFilm) on a real run's
## morning, full and short, then (with --film-video) plays both versions
## full screen for Godot's movie maker. Throwaway profile. Needs a display;
## on a server use xvfb-run with --rendering-driver opengl3:
##
##   godot --resolution 1280x720 -- --capture-film=/tmp/film
##   godot --resolution 1280x720 --write-movie /tmp/film/film.avi --fixed-fps 30 -- --capture-film=/tmp/film --film-video

var out_dir: String = "/tmp/film"
var video: bool = false
var shell: GameShell

const FULL_STILLS := [0.15, 0.7, 1.15, 1.6, 2.3, 3.1, 4.0, 4.9, 5.8, 6.4, 6.85]
const SHORT_STILLS := [0.4, 1.4, 2.4, 3.2]


func _ready() -> void:
	shell = get_parent()
	video = "--film-video" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved %s" % name)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	SaveProfiles.root = "user://capture_film_profiles"
	SaveProfiles.legacy_dir = "user://capture_film_legacy/"
	SaveProfiles.wipe_all()
	PlayerProfile.delete()
	shell.profile = PlayerProfile.current()
	shell.profile.opening_seen = true
	StoryScene.auto_skip = false
	var story := shell.story
	shell.start_new_run(7)
	var guard := 0
	while not story.is_open() and guard < 3000:
		await get_tree().process_frame
		guard += 1
	await _frames(10)
	var mountain: Mesh = null
	for p: Dictionary in story.panels:
		if p.has("mountain"):
			mountain = p.mountain
	if not video:
		await _stills(story, "full", FULL_STILLS)
	story.skip()
	await _frames(3)
	var view := shell.game.map_screen.view
	if not video:
		# The glide: Jeff walks from the inn's door to base camp.
		var guard2 := 0
		while not view.is_gliding() and guard2 < 200:
			await get_tree().process_frame
			guard2 += 1
		if view._glide_tween != null:
			view._glide_tween.kill()
		for g in [0.12, 0.35, 0.6, 0.85]:
			view._glide = g
			await _frames(8)
			await _save("glide_%02d_jeff_walks_to_base_camp" % int(g * 100))
	view.skip_glide()
	await _frames(5)
	if not video:
		await _save("glide_100_at_base_camp")
	# The short one, as a later run sees it.
	var panels := RunOpening.panels(shell.profile, 0, Unlocks.STARTER_KIT, RunOpening.Mode.SHORT)
	for p: Dictionary in panels:
		if String(p.get("kind", "")) == "film":
			p["mountain"] = mountain
	story.play(panels)
	await _frames(4)
	if not video:
		await _stills(story, "short", SHORT_STILLS)
	story.skip()
	await _frames(5)
	if video:
		# Both films full screen, in real time, for the movie maker.
		var frames_from := Engine.get_frames_drawn()
		for full in [true, false]:
			var f := WalkOutFilm.new()
			f.full = full
			f.mountain = mountain
			f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			shell.overlay.add_child(f)
			await _frames(3)
			f.play()
			while not f.is_done():
				await get_tree().process_frame
			await _frames(8)
			f.queue_free()
			await _frames(2)
		print("film frames %d to %d" % [frames_from, Engine.get_frames_drawn()])
	SaveProfiles.wipe_all()
	PlayerProfile.delete()
	get_tree().quit()


## Turns to the film panel, holds the film still and saves it at each time.
func _stills(story: StoryScene, tag: String, times: Array) -> void:
	var guard := 0
	while story.film() == null and guard < 10:
		story.next()
		await _frames(2)
		guard += 1
	var film := story.film()
	if film == null:
		push_error("no film panel")
		return
	film.playing = false
	for i in times.size():
		var t: float = times[i]
		# Run up to the moment so Jeff's joints settle into the pose.
		film.seek(maxf(t - 0.4, 0.0))
		for k in 12:
			film.seek(maxf(t - 0.4, 0.0) + 0.4 * (k + 1) / 12.0)
			await get_tree().process_frame
		await _save("%s_%02d_%.1fs" % [tag, i + 1, t])
