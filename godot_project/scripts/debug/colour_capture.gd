extends Node
## Pictures for colour-blind help and the frame-rate counter (v0.2): a
## climb's decision window and its floating words, with Colour-blind help
## off and on, and the counter in the corner. Development tool only:
##
##   xvfb-run -a godot --path godot_project --rendering-driver opengl3 \
##       --resolution 1280x720 res://scenes/main/expedition_game.tscn \
##       -- --seed=7 --capture-colour=/tmp/colour

var out_dir: String = "user://previews/colour"

@onready var game: ExpeditionGame = get_parent()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	var ms := game.map_screen
	await _wait(1.6)
	game.expedition.grip = 46
	var first := _first_reachable(MapNode.Kind.CLIMB)
	ms._on_click(first.id)
	ms._confirm_selected()
	await _until(func() -> bool: return game.encounter != null and game.encounter.is_inside_tree())
	var enc: Node = game.encounter
	var hud: ExpeditionHUD = enc.hud
	await _until(func() -> bool: return hud.window_open())
	await _wait(1.2)
	# A loss preview on both bars, so the arrows show.
	hud.top.grip_bar.set_preview(maxi(0, hud.top.grip_bar.value - 12))
	hud.top.stamina_bar.set_preview(maxi(0, hud.top.stamina_bar.value - 8))
	for on in [false, true]:
		GameSettings.set_colour_blind(on)
		GameSettings.set_show_fps(on)
		await _wait(0.4)
		var tag := "on" if on else "off"
		await _shot("window_colour_" + tag)
		var p := Vector2(get_viewport().get_visible_rect().size.x * 0.5, 430)
		hud.feedback.popup("PERFECT", UIStyle.GOLD, p + Vector2(-330, -80), 36, 0.0, 2.0, 0.0, ColourMarks.Mark.STAR)
		hud.feedback.popup("SLIP!", UIStyle.BAD, p + Vector2(0, -80), 38, 0.0, 2.0, 0.0, ColourMarks.Mark.DOWN)
		hud.feedback.popup("FALL!", UIStyle.BAD, p + Vector2(330, -80), 44, 0.0, 2.0, 0.0, ColourMarks.Mark.CROSS)
		hud.feedback.popup("SAFER ROUTE  +40", UIStyle.COOL, p + Vector2(-160, 20), 24, 0.0, 2.0, 0.0, ColourMarks.Mark.DIAMOND)
		hud.feedback.popup("HAZARD BLOCKED", UIStyle.COOL, p + Vector2(200, 20), 24, 0.0, 2.0, 0.0, ColourMarks.Mark.TICK)
		await _wait(0.5)
		await _shot("words_colour_" + tag)
		await _wait(2.6)
	GameSettings.set_colour_blind(false)
	GameSettings.set_show_fps(false)
	get_tree().quit(0)


func _first_reachable(kind: MapNode.Kind) -> MapNode:
	var reach := game.expedition.reachable()
	for n in reach:
		if n.kind == kind and not n.is_set_piece:
			return n
	return reach[0]


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(cond: Callable, timeout: float = 25.0) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().process_frame
		t += get_process_delta_time()
