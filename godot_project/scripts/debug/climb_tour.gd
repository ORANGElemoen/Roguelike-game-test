extends SceneTree
## Plays whole generated climbs, one from each act, and saves close-ups of
## the climber every half second (clearance pass, 22 Dec 2026), to check by
## eye that he goes beside, over and onto ledges and never into the rock.
## Development tool only:
##
##   xvfb-run -a godot --path godot_project --rendering-driver opengl3 --resolution 1280x720 \
##       -s res://scripts/debug/climb_tour.gd -- --out=/tmp/tour --seed=2
##   (--act=2 plays only that act; add --write-movie /tmp/tour/act2.avi
##   --fixed-fps 30 before -s for a clip)
##
## Every move succeeds except one hazard, which slips; outcomes are made up
## here, not simulated.

const EXPEDITION := "res://scenes/main/expedition.tscn"
const CLIMBING := "res://scenes/climbing/climbing_encounter.tscn"

var out_dir := "user://previews/tour"
var seed_value := 2
var only_act := -1
var enc: Node
var presenter: ClimbPresenter
var _tag := ""
var _shot_i := 0
var _shooting := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--seed="):
			seed_value = int(a.trim_prefix("--seed="))
		elif a.begins_with("--act="):
			only_act = int(a.trim_prefix("--act=")) - 1
	DirAccess.make_dir_recursive_absolute(out_dir.path_join("close"))
	_run.call_deferred()


func _run() -> void:
	var keep := root.get_children()
	var game: Node = load(EXPEDITION).instantiate()
	game.set("_seed", seed_value)
	root.add_child(game)
	await _wait(0.6)
	var expedition: ExpeditionState = game.get("expedition")
	var config: Object = game.get("config")
	for c in root.get_children():
		if not keep.has(c):
			c.free()
	await _wait(0.1)
	for act in 3:
		if only_act >= 0 and act != only_act:
			continue
		var node := _pick(expedition, act)
		if node == null:
			continue
		enc = load(CLIMBING).instantiate()
		enc.route = node.route
		enc.deck = expedition.deck
		enc.hand_seed = 1
		enc.standalone_rewards = false
		enc.expedition_mode = true
		enc.start_state = expedition.make_run_state()
		enc.act = config.acts[node.act]
		root.add_child(enc)
		await _wait(0.6)
		enc.set("_run_id", int(enc.get("_run_id")) + 1)  # we drive the climb
		var hud: Node = enc.get("hud")
		if hud.call("window_open"):
			hud.call("close_window")
		presenter = enc.get("presenter")
		presenter.playback_speed = 1.0
		presenter.reset_to_start()
		var cam: Node = enc.get("camera")
		cam.set("focus", null)
		cam.call("snap")
		_tag = "act%d" % (act + 1)
		_shot_i = 0
		print("%s: %s (%s)" % [_tag, node.route.display_name, ", ".join(node.route.beats.map(func(b: BeatDefinition) -> String: return _kind(b)))])
		await _wait(0.8)
		_shooting = true
		_shoot_loop()
		var slipped := false
		for i in node.route.beat_count():
			var b: BeatDefinition = node.route.beats[i]
			var r := BeatResolution.new(i, b)
			r.outcome = BeatResolution.Outcome.REST if b.is_rest() else BeatResolution.Outcome.SUCCESS
			if b.has_hazard() and not slipped and i < node.route.beat_count() - 1:
				r.outcome = BeatResolution.Outcome.SLIP
				slipped = true
			await presenter.play_beat(r)
		await presenter.play_finish(true, null, false)
		await _wait(0.6)
		_shooting = false
		await _wait(0.6)
		enc.free()
		await _wait(0.1)
	quit(0)


## A climb in [param act] with a rest ledge and a hazard if there is one.
func _pick(expedition: ExpeditionState, act: int) -> MapNode:
	var best: MapNode = null
	var best_score := -1
	for node in expedition.map.nodes:
		if node.kind != MapNode.Kind.CLIMB or node.route == null or node.act != act:
			continue
		var score := 0
		for b in node.route.beats:
			if b.is_rest():
				score += 2
			if b.has_hazard():
				score += 1
			if b.is_difficult:
				score += 1
		if score > best_score:
			best = node
			best_score = score
	return best


static func _kind(b: BeatDefinition) -> String:
	if b.is_rest():
		return "rest"
	if b.has_hazard():
		return "hazard"
	return "hard" if b.is_difficult else "move"


func _shoot_loop() -> void:
	while _shooting:
		await _shot()
		await _wait(0.5)


func _shot() -> void:
	await RenderingServer.frame_post_draw
	if enc == null or not is_instance_valid(enc):
		return
	var img := root.get_texture().get_image()
	var name := "%s_%03d" % [_tag, _shot_i]
	_shot_i += 1
	if _shot_i % 4 == 1:
		img.save_png(out_dir.path_join(name + ".png"))
	var c: Vector2 = enc.call("_climber_screen_pos")
	var half := int(img.get_height() * 0.2)
	var rect := Rect2i(int(c.x) - half, int(c.y) - half + int(half * 0.35), half * 2, half * 2)
	rect = rect.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if rect.size.x > 8 and rect.size.y > 8:
		var crop := img.get_region(rect)
		crop.resize(320, int(320.0 * rect.size.y / rect.size.x), Image.INTERPOLATE_LANCZOS)
		crop.save_png(out_dir.path_join("close").path_join(name + ".png"))


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
