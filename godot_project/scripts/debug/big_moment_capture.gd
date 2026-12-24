extends Node
## Pictures for Stage 6, the big moment (24 Dec 2026): passive cards
## nudging the score with chips, the multiplier stepping up, and SMASHED IT
## at twice the target. The values are staged on the first climb's HUD
## (the renderer here runs about one frame a second, so time is slowed to
## catch each animation mid-way). Development tool only:
##
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 \
##       -- --seed=3 --capture-big-moment=/tmp/big_moment

var out_dir: String = "/tmp/big_moment"

@onready var game: ExpeditionGame = get_parent()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	await _wait(1.6)
	var e := game.expedition
	var first: MapNode = e.reachable()[0]
	game.map_screen._on_click(first.id)
	game.map_screen._confirm_selected()
	await _until(func() -> bool: return game.encounter != null and game.encounter.hud.window_open(), 1200)
	var enc = game.encounter
	var hud: ExpeditionHUD = enc.hud
	await _until(func() -> bool: return game.loading == null or not game.loading.is_showing(), 600)
	await _wait(1.0)
	hud.close_window()
	hud.hide_goal()
	await _wait(2.0)

	# 1. Passive nudges: three cards of the row fire left to right.
	var views := hud.row.views
	var records: Array[TriggerRecord] = []
	var staged: Array = [
		[ScoreNudge.make(&"points", "+", 15)],
		[ScoreNudge.make(&"points", "x", 2)],
		[ScoreNudge.make(&"mult", "+", 0.5)],
	]
	var effect_texts := ["Points +15 (20 → 35)", "Points x2 (35 → 70)", "Multiplier +0.5 (x1.0 → x1.5)"]
	for i in mini(views.size(), staged.size()):
		var c: CardDefinition = views[i].card
		var r := TriggerRecord.new(0, "Move", ClimbEvent.Type.MOVEMENT_SUCCEEDED, c.id, c.display_name, effect_texts[i], 0)
		r.card_index = i
		var nudges: Array[Dictionary] = []
		nudges.assign(staged[i])
		r.nudges = nudges
		records.append(r)
	hud.playback_speed = 4.0  # a short gap, so all three are up in one picture
	hud.show_triggers(records)
	Engine.time_scale = 0.25
	for i in 8:
		await _frames(1)
		await _shot("1_passive_nudges_%d" % i)
		print("t=%d" % Time.get_ticks_msec())
	Engine.time_scale = 1.0
	await _wait(1.5)

	# 2. The multiplier steps up twice (each rise punches harder and rings a
	# semitone higher).
	var s: Dictionary = hud._last_state.duplicate()
	s.multiplier = float(s.get("multiplier", 1.0)) + 0.5
	s.consecutive = 2
	hud.show_state(s)
	await _wait(0.9)
	s = s.duplicate()
	s.multiplier = float(s.multiplier) + 0.7
	s.consecutive = 3
	hud.show_state(s)
	hud.feedback.burst(hud.top.combo.multiplier_anchor(), UIStyle.BURNT.lightened(0.3), 16, 150.0)
	Engine.time_scale = 0.05
	await _frames(1)
	await _shot("2_multiplier_step")
	Engine.time_scale = 1.0
	await _wait(1.0)

	# 3. SMASHED IT: the count passes twice the target.
	var smashed := [false]
	hud.top.target_crossed.connect(func(level: int) -> void:
		if level == 3:
			smashed[0] = true)
	var target := hud.top.target if hud.top.target > 0 else 400
	if hud.top.target <= 0:
		hud.set_target(target, int(s.score))
	s = s.duplicate()
	s.score = int(hud.top._section_start) + target * 2 + 40
	hud.show_state(s)
	await _until(func() -> bool: return smashed[0], 300)
	await _wait(0.25)  # the freeze ends
	Engine.time_scale = 0.5
	await _frames(2)
	Engine.time_scale = 0.05
	await _shot("3_smashed_banner")
	Engine.time_scale = 1.0
	await _wait(2.0)

	# 4. The result panel names it.
	hud.feedback.fade_popups(0.01)
	await _wait(0.5)
	var result := EncounterResult.new()
	result.completed = true
	result.score_gained = target * 2 + 40
	result.completion_points_awarded = 60
	result.peak_multiplier = float(s.multiplier)
	result.trigger_count = 14
	result.target_points = target
	result.target_score = target * 2 + 40
	result.target_met = true
	result.smashed = true
	result.target_grip_back = EncounterRunner.TARGET_BEATEN_GRIP
	hud.show_result(result, "", "ONWARD")
	await _wait(1.0)
	await _shot("4_result_smashed")
	get_tree().quit(0)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _until(cond: Callable, max_frames: int = 600) -> void:
	var n := 0
	while not cond.call() and n < max_frames:
		await get_tree().process_frame
		n += 1
