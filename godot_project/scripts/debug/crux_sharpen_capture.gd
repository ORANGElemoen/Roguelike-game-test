extends Node
## Pictures for the major challenge on the map's act panel and Prue's
## "Sharpen a card" (v0.2, 24 Dec 2026). Development tool only:
##
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 \
##       -- --seed=5 --capture-crux-sharpen=/tmp/crux_sharpen
##
## Works on builds without either feature too (it skips what isn't there),
## so the same script takes the before pictures.

var out_dir: String = "/tmp/crux_sharpen"

@onready var game: ExpeditionGame = get_parent()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	await _wait(1.6)
	var e := game.expedition
	# 1. The map at the start of each act: the act panel on the left.
	await _shot("1_map_act1")
	for act in [1, 2]:
		var first: MapNode = null
		for n in e.map.nodes:
			if n.act == act and n.row == 0:
				first = n
				break
		if first == null:
			continue
		e.current_id = first.id
		game.map_screen.refresh(false)
		await _wait(0.8)
		await _shot("%d_map_act%d" % [act + 1, act + 1])
	# 2. Prue's stall (Act I's first trader).
	var trader: MapNode = null
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.SHOP and not n.prev.is_empty():
			trader = n
			break
	if trader == null:
		get_tree().quit(0)
		return
	e.current_id = trader.prev[0]
	e.deck.add_supplies(200)
	game.map_screen.refresh(false)
	game.map_screen.select(trader.id)
	await _wait(0.6)
	await _shot("4b_map_trader_panel")
	game.map_screen._confirm_selected()
	await _until(func() -> bool: return game.trader_screen.is_open())
	await _wait(1.0)
	await _shot("4_trader")
	if game.trader_screen.has_method("open_sharpen"):
		game.trader_screen.call("open_sharpen")
		await _wait(0.6)
		var picker: Object = game.trader_screen.call("pack_picker")
		var cards: Array = picker.call("cards_of", e.deck)
		var pick := 0
		for i in cards.size():
			if String(cards[i].id) == "chalk_up":
				pick = i
		picker.call("debug_focus", pick)
		await _wait(0.5)
		await _shot("5_sharpen_picker")
		picker.call("handle_key", KEY_ENTER)
		await _wait(0.8)
		await _shot("6_trader_after_sharpen")
		# A "+" card in the picker: listed, dimmed, with the reason.
		game.trader_screen.stock.set("card_sharpened", false)
		game.trader_screen.call("open_sharpen")
		await _wait(0.6)
		cards = picker.call("cards_of", e.deck)
		for i in cards.size():
			if cards[i].is_plus:
				picker.call("debug_focus", i)
		await _wait(0.5)
		await _shot("7_sharpen_plus_card")
	get_tree().quit(0)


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
