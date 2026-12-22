extends SceneTree
## Plays the climber's animations on The Broken Ridge with chosen outcomes and
## saves stills at the key moments (animation pass, 22 Dec 2026). Use it with
## Godot's movie maker for a clip. Development tool only:
##
##   xvfb-run -a godot --path godot_project --resolution 1280x720 -s res://scripts/debug/animation_capture.gd -- --out=/tmp/anim
##   (add --write-movie /tmp/anim/clip.avi --fixed-fps 30 before -s for a video;
##   --only=fall plays one scene: climb, slip, fall, top_fall, summit)
##
## The outcomes are made up here, not simulated: this only shows how each
## one looks. It works with the older presenter too (for before/after).

const CLIMBING := "res://scenes/climbing/climbing_encounter.tscn"

var out_dir := "user://previews/animation"
var only := ""
var enc: Node
var presenter: Node
var route: Resource
var _shots := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	enc = load(CLIMBING).instantiate()
	enc.set("standalone_rewards", false)
	root.add_child(enc)
	await _wait(0.5)
	# Take the climb away from the encounter's own loop: it stops at its
	# next step, and this script drives the presenter itself.
	enc.set("_run_id", int(enc.get("_run_id")) + 1)
	var hud: Node = enc.get("hud")
	if hud.call("window_open"):
		hud.call("close_window")
	presenter = enc.get("presenter")
	presenter.set("playback_speed", 1.0)
	route = enc.get("route")
	for scene in ["climb", "slip", "fall", "top_fall", "summit"]:
		if only == "" or only == scene:
			await call("_scene_" + scene)
	quit(0)


func _scene_climb() -> void:
	await _start("climb")
	await _wait(1.6)
	await _shot("climb_00_ready")
	_later(0.25, "climb_01_reach")
	_later(0.75, "climb_02_pull")
	await _beat(0, BeatResolution.Outcome.SUCCESS)
	_later(0.45, "climb_03_big_reach")
	_later(0.8, "climb_04_big_pull")
	await _beat(1, BeatResolution.Outcome.PERFECT)
	_later(1.5, "climb_05_shake_out")
	await _wait(2.2)  # waiting at the hazard's decision window
	await _beat(2, BeatResolution.Outcome.SAFE)
	_later(1.4, "climb_06_rest_sit")
	_later(1.9, "climb_07_rest_chalk")
	await _beat(3, BeatResolution.Outcome.REST)
	await _beat(4, BeatResolution.Outcome.SUCCESS)
	_later(0.55, "climb_08_jump")
	_later(1.3, "climb_09_arms_up")
	await _finish(true, _result(true, 300, 200))
	await _wait(2.0)


func _scene_slip() -> void:
	await _start("slip")
	await _beat(0, BeatResolution.Outcome.SUCCESS)
	await _beat(1, BeatResolution.Outcome.SUCCESS)
	_later(0.62, "slip_01_foot_pops")
	_later(0.85, "slip_02_hanging")
	await _beat(2, BeatResolution.Outcome.SLIP)
	await _beat(3, BeatResolution.Outcome.REST)
	await _beat(4, BeatResolution.Outcome.SUCCESS)
	_later(0.35, "slip_03_top_stumble")
	_later(1.6, "slip_04_top_tired")
	await _finish(true, _result(true, 120, 200, 6))
	await _wait(2.4)


func _scene_fall() -> void:
	await _start("fall")
	await _beat(0, BeatResolution.Outcome.SUCCESS)
	await _beat(1, BeatResolution.Outcome.SUCCESS)
	_later(0.7, "fall_01_peel_off")
	_later(1.05, "fall_02_tumbling")
	_later(2.4, "fall_03_down")
	await _beat(2, BeatResolution.Outcome.FALL)
	await _finish(false, _result(false, 50, 200))
	_later(1.0, "fall_04_sent_down")
	await _wait(2.2)


func _scene_top_fall() -> void:
	await _start("top_fall")
	_jump_to(4)
	await _wait(0.8)
	await _beat(4, BeatResolution.Outcome.SUCCESS)
	_later(0.3, "top_fall_01_stumble")
	_later(0.9, "top_fall_02_over_the_edge")
	var r := _result(false, 80, 200, 8)
	await _finish(false, r)
	await _wait(2.0)


func _scene_summit() -> void:
	await _start("summit")
	_jump_to(4)
	await _wait(0.8)
	await _beat(4, BeatResolution.Outcome.PERFECT)
	_later(0.45, "summit_01_first_jump")
	_later(1.0, "summit_02_second_jump")
	_later(1.7, "summit_03_fist_pump")
	await _finish(true, _result(true, 400, 200), true)
	await _wait(2.5)
	await _shot("summit_04_v")


# ---- helpers -------------------------------------------------------------------------

func _start(_name: String) -> void:
	presenter.call("reset_to_start")
	var cam: Node = enc.get("camera")
	if "focus" in cam:
		cam.set("focus", null)
	cam.call("snap")
	await _wait(0.3)


## Puts the climber at the start of [param beat] on the wall.
func _jump_to(beat: int) -> void:
	presenter.call("reset_to_start")
	var follow: PathFollow3D = presenter.get("follow")
	follow.progress = presenter.call("offset_for_beat_end", beat - 1)
	var animator: Node = presenter.get("animator")
	if "HANG" in ClimberAnimator.State:
		animator.call("set_state", ClimberAnimator.State.get("HANG"))
	else:
		animator.call("set_state", ClimberAnimator.State.get("CLIMB"))
	enc.get("camera").call("snap")


func _beat(i: int, outcome: int) -> void:
	var r := BeatResolution.new(i, route.beats[i])
	r.outcome = outcome
	await presenter.call("play_beat", r)


func _finish(completed: bool, result: EncounterResult, grand: bool = false) -> void:
	var fn: Callable = presenter.play_finish
	if fn.get_argument_count() >= 3:
		await presenter.call("play_finish", completed, result, grand)
	else:
		await presenter.call("play_finish", completed)


func _result(completed: bool, score: int, target: int, slip: int = 0) -> EncounterResult:
	var r := EncounterResult.new()
	r.completed = completed
	r.target_points = target
	r.target_score = score
	r.target_met = score >= target
	r.slip_grip_lost = slip
	return r


func _later(seconds: float, shot_name: String) -> void:
	create_timer(seconds).timeout.connect(func() -> void: _shot(shot_name))


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(shot_name + ".png"))
	# A close-up around the climber as well.
	var c: Vector2 = enc.call("_climber_screen_pos")
	var half := int(img.get_height() * 0.22)
	var rect := Rect2i(int(c.x) - half, int(c.y) - half + int(half * 0.35), half * 2, half * 2)
	rect = rect.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if rect.size.x > 8 and rect.size.y > 8:
		var crop := img.get_region(rect)
		crop.resize(480, int(480.0 * rect.size.y / rect.size.x), Image.INTERPOLATE_LANCZOS)
		DirAccess.make_dir_recursive_absolute(out_dir.path_join("close"))
		crop.save_png(out_dir.path_join("close").path_join(shot_name + ".png"))
	_shots += 1
	print("saved ", shot_name)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
