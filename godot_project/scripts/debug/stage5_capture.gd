extends Node
## Pictures for Stage 5 (24 Dec 2026): raising the stakes before a climb,
## a technical climb's rare pick and the second pick for won stakes.
## Development tool only:
##
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 \
##       -- --seed=5 --capture-stage5=/tmp/stage5

var out_dir: String = "/tmp/stage5"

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
	await _wait(1.0)
	await _shot("1_stakes_offered")
	enc.hud.decision.key_stakes()
	await _wait(0.8)
	await _shot("2_stakes_raised")
	enc.hud.visible = false
	var pool := CardPool.load_all()
	var result := EncounterResult.new()
	result.completed = true
	result.score_gained = 1020
	result.target_points = 980
	result.target_score = 1020
	result.target_met = true
	game.reward_screen.heading = "TECHNICAL CLIMB DONE"
	game.reward_screen.subheading = "You met a technical climb's target: a rare card is in this pick."
	game.reward_screen.show_rewards(e.deck, result, 21, pool, 0, true)
	await _wait(1.2)
	await _shot("3_technical_rare_pick")
	game.reward_screen.visible = false
	game.reward_screen.heading = "STAKES WON"
	game.reward_screen.subheading = "You raised the stakes and met the target: one more pick."
	game.reward_screen.show_rewards(e.deck, result, 22, pool, 10, false)
	await _wait(1.2)
	await _shot("4_stakes_won_second_pick")
	get_tree().quit(0)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(cond: Callable, max_frames: int = 600) -> void:
	var n := 0
	while not cond.call() and n < max_frames:
		await get_tree().process_frame
		n += 1
