extends Node
## Pictures for Stage 3 of the builds plan (24 Dec 2026): the four builds'
## new cards, build names on card faces, a reward leaning toward a build,
## and lightening your pack at Prue's stall. Development tool only:
##
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 \
##       -- --seed=7 --capture-builds=/tmp/builds
##
## Works on builds without Stage 3 too (it skips what isn't there), so the
## same script takes the before pictures.

var out_dir: String = "/tmp/builds"

@onready var game: ExpeditionGame = get_parent()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	await _wait(1.6)
	var pool := CardPool.load_all()
	# 1. The cards of each build, as the card faces show them.
	var rows: Array = [
		["iron_grip", "white_knuckles", "death_grip", "shake_out", "chalk_up", "chalk_bag"],
		["long_haul", "second_lungs", "grind", "big_push", "steady_breathing", "approach_shoes"],
		["ride_it_out", "unstoppable_pace", "send_it", "flow_state", "dynamic_climber", "all_in"],
		["hanging_on", "let_go", "nerves_of_steel", "ice_in_the_veins", "grit", "sticky_gloves"],
	]
	var names := ["1_iron_grip", "2_long_haul", "3_the_hum", "4_on_the_edge"]
	for r in rows.size():
		await _gallery(pool, rows[r], "cards_%s" % names[r])
	# 2. A reward once you own an On the Edge card.
	var hanging := pool.get_card(&"hanging_on")
	if hanging != null:
		game.expedition.deck.gain_card(hanging)
	var result := EncounterResult.new()
	result.completed = true
	result.score_gained = 620
	result.target_points = 500
	result.target_score = 620
	game.reward_screen.show_rewards(game.expedition.deck, result, 11, pool)
	await _wait(1.2)
	await _shot("5_reward")
	game.reward_screen.visible = false
	await _wait(0.3)
	# 3. Prue's stall.
	var e := game.expedition
	var trader: MapNode = null
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.SHOP and not n.prev.is_empty():
			trader = n
			break
	if trader != null:
		e.current_id = trader.prev[0]
		e.deck.add_supplies(180)
		game.map_screen.refresh(false)
		game.map_screen._on_click(trader.id)
		game.map_screen._confirm_selected()
		await _until(func() -> bool: return game.trader_screen.is_open())
		await _wait(1.0)
		await _shot("6_trader")
		if game.trader_screen.has_method("open_pack"):
			game.trader_screen.open_pack()
			await _wait(0.6)
			var picker: Object = game.trader_screen.call("pack_picker")
			var cards: Array = picker.call("cards_of", e.deck)
			var pick := 0
			for i in cards.size():
				if String(cards[i].id) == "rest_step":
					pick = i
			picker.call("debug_focus", pick)
			await _wait(0.5)
			await _shot("7_pack_picker")
			picker.call("handle_key", KEY_ENTER)
			await _wait(0.8)
			await _shot("8_trader_after")
	get_tree().quit(0)


## Six cards side by side, full size, on a dark panel.
func _gallery(pool: CardPool, ids: Array, name: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.05, 0.05, 0.94)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var x := 640.0 - (6 * CardView.FULL_SIZE.x + 5 * 18.0) * 0.5
	for id in ids:
		var c := pool.get_card(StringName(id))
		if c == null:
			x += CardView.FULL_SIZE.x + 18
			continue
		var v := CardView.new()
		v.setup(c, CardView.Layout.FULL, 0)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(v)
		v.home = Vector2(x, 236)
		v.position = v.home
		x += CardView.FULL_SIZE.x + 18
	await _wait(0.6)
	await _shot(name)
	layer.queue_free()
	await _wait(0.2)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(cond: Callable, timeout: float = 25.0) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().process_frame
		t += get_process_delta_time()
