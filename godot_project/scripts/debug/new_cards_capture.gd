extends SceneTree
## Preview screenshots for card batch 3 and the new hazard kinds (22 Dec
## 2026): the 13 new cards, their "+" versions, and a climb in each act
## paused before a Draining, Rattling or Numbing hazard (and after a hit).
## Development tool only:
##
##   godot --path godot_project --resolution 1280x720 -s res://scripts/debug/new_cards_capture.gd -- --out=/tmp/new_cards
##   (on a headless machine: xvfb-run -a ... --rendering-driver opengl3)

const CLIMBING := "res://scenes/climbing/climbing_encounter.tscn"
const CONFIG := "res://resources/expedition/expedition_config.tres"
const NEW_CARDS: Array[StringName] = [
	&"mirror_move", &"ice_in_the_veins", &"pitch_by_pitch", &"grit", &"patient_line",
	&"climbing_helmet", &"down_mittens", &"insulated_boots", &"locking_carabiner",
	&"dig_deep", &"send_it", &"warm_hands", &"pace_yourself",
]
const HK := BeatDefinition.HazardKind

var out_dir := "user://previews/new_cards"
var ok := true


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	var keep := root.get_children()
	var pool := CardPool.load_all()
	var cards: Array[CardDefinition] = []
	for id in NEW_CARDS:
		cards.append(pool.get_card(id))
	await _gallery(cards, "THIRTEEN NEW CARDS", "01_new_cards")
	_clear(keep)
	var plus: Array[CardDefinition] = []
	for c in cards:
		plus.append(CardUpgrades.upgraded(c))
	await _gallery(plus, "THEIR UPGRADED + VERSIONS", "02_new_cards_upgraded")
	_clear(keep)

	var cfg: ExpeditionConfig = load(CONFIG)
	var gen := EncounterGenerator.new(cfg)
	# [act, hazard kind, shot name, cards for the build and the hand]
	var climbs := [
		[0, HK.DRAINING, "03_act1_draining_midday_heat", [&"insulated_boots", &"climbing_helmet"], [&"pace_yourself", &"dig_deep"]],
		[0, HK.RATTLING, "05_act1_rattling_snagged_rope", [&"grit", &"locking_carabiner"], [&"send_it", &"dig_deep"]],
		[1, HK.NUMBING, "07_act2_numbing_verglas", [&"mirror_move"], [&"warm_hands", &"dig_deep"]],
		[2, HK.DRAINING, "09_act3_draining_altitude", [&"ice_in_the_veins", &"pitch_by_pitch"], [&"pace_yourself", &"send_it"]],
	]
	for c in climbs:
		await _climb(gen, cfg, pool, c[0], c[1], c[2], c[3], c[4], keep)
	print("CAPTURE OK" if ok else "CAPTURE FAIL")
	quit(0 if ok else 1)


func _gallery(cards: Array[CardDefinition], heading: String, shot: String) -> void:
	var bg := ColorRect.new()
	bg.color = UIStyle.EARTH_DEEP
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	var title := Label.new()
	title.text = heading
	title.add_theme_font_override("font", UIStyle.display_font(900))
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UIStyle.SANDSTONE_LIGHT)
	title.position = Vector2(40, 14)
	bg.add_child(title)
	for i in cards.size():
		var v := CardView.new()
		v.setup(cards[i], CardView.Layout.FULL, i)
		var col := i % 7
		var row := i / 7
		v.position = Vector2(26 + col * 178, 52 + row * 262)
		v.size = CardView.FULL_SIZE
		bg.add_child(v)
	await _wait(0.6)
	await _shot(shot)


func _climb(gen: EncounterGenerator, cfg: ExpeditionConfig, pool: CardPool, act_index: int, kind: int, shot: String, build_ids: Array, hand_ids: Array, keep: Array) -> void:
	var act: ActDefinition = cfg.acts[act_index]
	var route: RouteDefinition = null
	for seed in 400:
		var r := gen.generate(act_index, 2, MapNode.Kind.CLIMB, act.weathers[0], seed)
		if r == null:
			continue
		# The wanted hazard, and the first hazard on the route.
		for b in r.beats:
			if b.has_hazard():
				if b.hazard_kind == kind:
					route = r
				break
		if route != null:
			break
	if route == null:
		printerr("no route with hazard kind %d in act %d" % [kind, act_index + 1])
		ok = false
		return
	var enc: Node = load(CLIMBING).instantiate()
	enc.route = route
	enc.act = act
	enc.act_text = "Act %s: %s" % [["I", "II", "III"][act_index], act.display_name]
	var deck := PlayerDeck.from_preset(load(enc.STARTER_DECK_PATH))
	# Make room in the passive row: bench Chalk Up, then Flow State.
	var spare: Array = [&"chalk_up", &"flow_state"]
	for id in build_ids:
		var card := pool.get_card(id)
		if card.is_technique() and deck.technique_count() >= PlayerDeck.MAX_TECHNIQUES and not spare.is_empty():
			deck.bench_card(pool.get_card(spare.pop_front()))
		elif card.is_equipment() and deck.equipped(card.equipment_slot) != null:
			deck.bench_card(deck.equipped(card.equipment_slot))
		deck.add_card(card)
	for id in hand_ids:
		deck.add_card(pool.get_card(id))
	# Put the two hand cards in, whatever the deal.
	enc.deck = deck
	enc.hand_seed = _seed_with(deck, hand_ids)
	var s := RunState.new()
	s.momentum = 0
	enc.start_state = s
	root.add_child(enc)
	var hud: ExpeditionHUD = enc.hud
	await _until(func() -> bool: return hud.window_open())
	await _wait(0.4)
	# Climb on until the hazard's pause.
	var guard := 0
	while guard < 30:
		guard += 1
		if hud.window_open() and enc.runner.window != null and enc.runner.window.kind == DecisionWindow.Kind.HAZARD:
			break
		if hud.window_open():
			enc.handle_key(KEY_ENTER)
		await _wait(0.5)
	await _wait(1.0)
	await _shot(shot)
	# Climb into it unprepared, to show the hit.
	var hazard_index: int = enc.runner.window.next_beat_index
	var shown := [false]
	enc.beat_presented.connect(func(r: BeatResolution) -> void:
		if r.beat_index == hazard_index:
			shown[0] = true)
	enc.handle_key(KEY_ENTER)
	await _wait(0.3)
	if hud.window_open():
		enc.handle_key(KEY_ENTER)  # second press before an avoidable fall
	await _until(func() -> bool: return shown[0], 30.0)
	await _wait(0.5)
	var name := shot.replace("03_", "04_").replace("05_", "06_").replace("07_", "08_").replace("09_", "10_") + "_after_hit"
	await _shot(name)
	_clear(keep)
	await _wait(0.3)


func _seed_with(deck: PlayerDeck, ids: Array) -> int:
	for seed in 2000:
		var got: Array = deck.draw_hand(seed).map(func(c: CardDefinition) -> StringName: return c.id)
		var all := true
		for id in ids:
			all = all and got.has(id)
		if all:
			return seed
	return 0


func _clear(keep: Array) -> void:
	for c in root.get_children():
		if not keep.has(c):
			c.queue_free()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	var path := out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _until(cond: Callable, timeout: float = 40.0) -> void:
	var t := 0.0
	while not cond.call():
		await process_frame
		t += 1.0 / 60.0
		if t > timeout:
			printerr("CAPTURE: timed out")
			ok = false
			return
