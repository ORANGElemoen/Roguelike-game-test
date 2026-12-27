extends SceneTree
## Makes the pictures for v0.3's How to play pages (TutorialPages.pitch_guide):
## plays a real v0.3 run on the guided seed from the main menu, stops at the
## moment each page talks about (the map, a pitch's first turn, a Brace, a
## picked move and its count, the reward pick, the deck, Prue's stall, a
## pitch above the summit, the pause menu) and saves a 16:9 picture of the
## screen, cropped in where a page is about one part of it.
##
##   GALLIUM_DRIVER=softpipe xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . \
##       --resolution 1920x1080 --rendering-driver opengl3 \
##       --script res://scripts/debug/guide_picture_capture_v03.gd -- --out=/tmp/guide_v03
##
## Pictures go to res://assets/ui/how_to_play_v03/<page id>.webp and the
## numbered marks to pictures.json there, as fractions of the picture (from
## the live UI). The --out folder gets a check copy of each picture with its
## marks outlined. Development tool only; uses its own profiles and saves.

const OUT := "res://assets/ui/how_to_play_v03"
const PICTURE_SIZE := Vector2i(1440, 810)
const FULL := Rect2(0, 0, 1280, 720)

var out_dir := "/tmp/guide_v03"
var shell: GameShell
var _pictures: Dictionary = {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	ExpeditionGame.use_pitch = true
	StoryScene.auto_skip = true
	SaveProfiles.root = "user://capture_guide_v03_profiles"
	SaveProfiles.legacy_dir = "user://capture_guide_v03_legacy/"
	SaveProfiles.wipe_all()
	RunSave.delete()
	PlayerProfile.delete()
	TutorialProgress.delete()
	GameSettings.card_tips = false
	shell = load("res://scenes/main/main_menu.tscn").instantiate()
	root.add_child(shell)
	await _frames(60)
	var p := shell.profile
	p.see_opening()
	p.pitch_lesson_done = true
	p.runs_started = 1
	p.save()
	if shell.mags_tips != null:
		shell.mags_tips.set_process(false)
		shell.mags_tips.visible = false
	await shell.start_new_run(GameShell.GUIDED_SEED)
	await _until(func() -> bool: return shell.game != null and shell.game.map_screen != null and shell.game.map_screen.is_inside_tree() and not shell.loading.is_busy())
	var game := shell.game
	var ms := game.map_screen
	var e := game.expedition
	await _wait(2.0)

	# The goal: the mountain from base camp up to Act I's major challenge.
	var crux := e.map.node(e.map.crux_ids[0])
	ms.view.set_focus(lerpf(ms.view.node_world(-1).y, ms.view.node_world(crux.id).y, 0.5) - 1.0, false)
	await _wait(1.0)
	_save(&"goal", await _shot(), FULL, {
		"start": _around(ms.view.screen_pos(-1), Vector2(120, 70), Vector2(0, 8)),
		"crux": _around(ms.view.screen_pos(crux.id), Vector2(150, 70), Vector2(0, 8)),
		"act": _rect(ms.weather_panel),
		"metres": _right_part(_rect(ms.top_bar), 170),
	})
	ms.view.focus_on_current(false)
	await _wait(0.8)

	# The route map: a pitch in reach, hovered.
	var first := _first_reachable(MapNode.Kind.CLIMB)
	ms._on_hover(first.id)
	ms.markers.hovered_id = first.id
	await _wait(0.6)
	var reach := Rect2()
	for n in e.reachable():
		if n.id != first.id:
			reach = _merge(reach, _around(ms.view.screen_pos(n.id), Vector2(50, 50)))
	_save(&"map", await _shot(), FULL, {
		"hover": _around(ms.view.screen_pos(first.id), Vector2(56, 56)),
		"panel": _rect(ms.node_panel),
		"reach": reach,
		"legend": _rect(ms.legend),
	})
	ms._on_hover(-1)
	ms.markers.hovered_id = -1

	# Two pieces of gear so the rack and the count have something to show.
	e.add_gear(&"chalk_bag")
	e.add_gear(&"ice_axe")
	game._on_node_confirmed(first.id)
	await _until(func() -> bool: return game.encounter is PitchScreen and not shell.loading.is_busy())
	var ps := game.encounter as PitchScreen
	await _until(func() -> bool: return ps.runner.turn >= 1 and not ps.busy)
	# A build card in the hand, so the cards page shows a build's ribbon.
	ps.runner.hand[ps.runner.hand.size() - 1] = PitchCardLibrary.make(&"flash")
	ps._refresh_hand()
	await _wait(1.2)

	# A turn: the hand, Stamina, a card's cost, End turn.
	var stats := _rect(ps._stats)
	var end := _rect(ps._end_btn)
	var cards := _hand_cards(ps)
	var shot_a := await _shot()
	_save(&"turn", shot_a, FULL, {
		"hand": cards,
		"stamina": Rect2(stats.position + Vector2(0, 94), Vector2(stats.size.x, 60)),
		"cost": Rect2(ps.views[1].get_global_rect().position, Vector2(44, 44)),
		"end": end,
	})
	var intent := _rect(ps._intent)
	_save(&"mountain", shot_a, FULL, {
		"now": Rect2(intent.position, Vector2(intent.size.x, intent.size.y * 0.66)),
		"next": Rect2(intent.position + Vector2(0, intent.size.y * 0.66), Vector2(intent.size.x, intent.size.y * 0.34)),
		"end": end,
	})
	var keys := Rect2()
	for v in ps.views:
		var r: Rect2 = v.get_global_rect()
		keys = _merge(keys, Rect2(r.end.x - 40, r.end.y - 38, 36, 32))
	_save(&"keys", shot_a, FULL, {
		"cards": keys,
		"end": end,
		"hint": _rect(ps._hint_btn),
	})

	# Grip and Brace: after Chalk Up, End turn shows what the Brace blocks.
	var chalk := _index_of(ps, func(c: PitchCard) -> bool: return int(c.fx.get("brace", 0)) > 0 and c.kind == PitchCard.Kind.SKILL)
	if chalk >= 0:
		ps.play_card(chalk)
		await _until(func() -> bool: return not ps.busy)
		await _wait(1.4)
	stats = _rect(ps._stats)
	_save(&"grip", await _shot(), FULL, {
		"grip": Rect2(stats.position, Vector2(stats.size.x, 90)),
		"brace": Rect2(stats.position + Vector2(0, 156), Vector2(stats.size.x, 50)),
		"end": _rect(ps._end_btn),
	})

	# A move picked: its count step by step, the band, Flow and the gear.
	var move := _index_of(ps, func(c: PitchCard) -> bool: return c.kind == PitchCard.Kind.MOVE and ps.runner.can_play(ps.runner.hand.find(c)))
	if move < 0:
		move = 0
	ps.selected = move
	ps._update_cards()
	for v in ps.views:
		v.set_lift(1.0 if v.selected else 0.0)
	ps._hover_index = move
	ps._update_ghost()
	ps._count.queue_redraw()
	await _wait(1.0)
	var shot_c := await _shot()
	var wall := _rect(ps.wall)
	var count := _rect(ps._count)
	var picked: Rect2 = ps.views[move].get_global_rect()
	_save(&"metres", shot_c, FULL, {
		"card": picked,
		"count": count,
		"band": Rect2(wall.position + Vector2(0, wall.size.y * 0.7), Vector2(wall.size.x, wall.size.y * 0.3)),
		"flow": Rect2(stats.position + Vector2(0, 198), Vector2(stats.size.x, 88)),
	})
	var rack := _rect(ps._rack)
	_save(&"gear", shot_c, FULL, {
		"rack": rack,
		"first": Rect2(rack.position + Vector2(14, 30), Vector2(106, rack.size.y - 40)),
		"count": count,
	})
	var skill := _index_of(ps, func(c: PitchCard) -> bool: return c.kind != PitchCard.Kind.MOVE)
	var other_move := _index_of(ps, func(c: PitchCard) -> bool: return c.id == &"flash")
	var mv: Rect2 = ps.views[maxi(other_move, 0)].get_global_rect()
	var sk: Rect2 = ps.views[skill].get_global_rect() if skill >= 0 else ps.views[ps.views.size() - 1].get_global_rect()
	_save(&"cards", shot_c, FULL, {
		"move": mv,
		"skill": sk,
		"kind": Rect2(mv.position.x, mv.position.y + mv.size.y * 0.53, mv.size.x, 24),
	})

	# Topping out: the bot climbs the rest, then the card pick.
	ps.selected = -1
	ps._hover_index = -1
	ps.auto_play = true
	ps.auto_delay = 0.0
	ps._bot = PitchBot.new(PitchBot.Style.SKILLED, ps.pitch.seed)
	ps._autoplay.call_deferred()
	await _until(func() -> bool: return game.pick_screen.is_open() or (game.encounter is PitchScreen and (game.encounter as PitchScreen).is_section_over()), 120.0)
	while not game.pick_screen.is_open():
		if game.encounter is PitchScreen and (game.encounter as PitchScreen).is_section_over():
			_key(KEY_ENTER)
		await _frames(10)
	await _wait(1.0)
	var pk := game.pick_screen
	var vs := pk.size
	var picks := Rect2()
	for n in pk._nodes:
		picks = _merge(picks, n.get_global_rect())
	_save(&"topout", await _shot(), FULL, {
		"head": Rect2(vs.x * 0.5 - 330, vs.y * 0.5 - 250, 660, 92),
		"cards": picks,
		"skip": _rect(pk._skip),
	})
	_key(KEY_S)
	await _until(func() -> bool: return not game.pick_screen.is_open())
	await _until(func() -> bool: return game.encounter == null and ms.is_inside_tree() and not shell.loading.is_busy())
	await _wait(1.5)

	# Your deck: D on the map.
	game.pitch_deck_view.open(e)
	await _wait(0.8)
	var dv := game.pitch_deck_view
	var deck := Rect2()
	for n in dv._cards:
		deck = _merge(deck, n.get_global_rect())
	_save(&"deck", await _shot(), FULL, {
		"deck": deck,
		"upgrades": _rect(dv._up_btn),
		"rack": dv.slot_rect(0).merge(dv.slot_rect(PitchGear.RACK_SIZE - 1)),
		"close": _rect(dv._close_btn),
	})
	dv.close()
	await _wait(0.4)

	# Camps, Prue and events: Prue's stall.
	var shop: MapNode = null
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.SHOP:
			shop = n
			break
	e.deck.add_supplies(120)
	game._visit_prue(shop)
	await _until(func() -> bool: return game.pick_screen.is_open())
	await _wait(1.0)
	var pcards := Rect2()
	var pgear := Rect2()
	for i in pk.items.size():
		var r: Rect2 = pk._nodes[i].get_global_rect()
		r = Rect2(r.position, r.size + Vector2(0, 40))
		if pk.items[i].kind == "card":
			pcards = _merge(pcards, r)
		else:
			pgear = _merge(pgear, r)
	_save(&"stops", await _shot(), FULL, {
		"cards": pcards,
		"gear": pgear,
		"supplies": Rect2(pk.size.x * 0.5 - 120, pk.size.y - 146, 240, 26),
		"leave": _rect(pk._skip),
	})
	_key(KEY_ESCAPE)
	await _until(func() -> bool: return not game.pick_screen.is_open())
	await _wait(1.0)

	# Pausing and saving: the pause menu over the map.
	shell.open_pause()
	await _wait(0.6)
	var pm := shell.pause_menu
	_save(&"saving", await _shot(), FULL, {
		"resume": _rect(pm.buttons[0]),
		"how": _rect(pm.buttons[2]),
		"quit": _rect(pm.buttons[pm.buttons.size() - 1]),
	})
	shell.close_pause()
	await _wait(0.6)

	# Above the summit: a real pitch screen on a pitch above it.
	var above: PitchScreen = load(ExpeditionGame.PITCH_SCENE).instantiate()
	var an := e.above_node(2)
	above.pitch = e.make_pitch(an)
	above.deck_keys = e.climb_deck.duplicate()
	above.gear = e.gear.duplicate()
	above.grip = 31
	above.max_grip = e.max_grip
	above.act = 2
	above.header_kicker = "ABOVE THE SUMMIT  ·  PITCH 3  ·  412 M ABOVE"
	above.header_title = an.title()
	above.hints_allowed = false
	game.remove_child(ms)
	game.add_child(above)
	await _until(func() -> bool: return above.runner != null and above.runner.turn >= 1)
	await _wait(1.2)
	var ast := _rect(above._stats)
	_save(&"above", await _shot(), FULL, {
		"kicker": Rect2(20, 4, 520, 22),
		"wall": _rect(above.wall),
		"grip": Rect2(ast.position, Vector2(ast.size.x, 90)),
	})
	game.remove_child(above)
	above.queue_free()
	game.add_child(ms)

	var f := FileAccess.open(OUT.path_join("pictures.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(_pictures, "\t", true))
	f.close()
	RunSave.delete()
	TutorialProgress.delete()
	print("CAPTURE DONE: %d pictures" % _pictures.size())
	quit(0)


# ---- Saving ------------------------------------------------------------------------

func _shot() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _save(id: StringName, img: Image, crop: Rect2, marks: Dictionary) -> void:
	var vp_size := root.get_visible_rect().size
	var scale := Vector2(img.get_width(), img.get_height()) / vp_size
	var px := Rect2i(Vector2i((crop.position * scale).round()), Vector2i((crop.size * scale).round()))
	px = px.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var pic := img.get_region(px)
	pic.resize(PICTURE_SIZE.x, PICTURE_SIZE.y, Image.INTERPOLATE_LANCZOS)
	pic.save_webp(ProjectSettings.globalize_path(OUT.path_join("%s.webp" % id)), true, 0.86)
	var out := {}
	var check := pic.duplicate()
	for key in marks:
		var r: Rect2 = marks[key]
		r = r.intersection(crop)
		if not r.has_area():
			push_warning("guide picture %s: mark %s is off the picture" % [id, key])
			continue
		var n := Rect2((r.position - crop.position) / crop.size, r.size / crop.size)
		out[key] = [snappedf(n.position.x, 0.0001), snappedf(n.position.y, 0.0001), snappedf(n.size.x, 0.0001), snappedf(n.size.y, 0.0001)]
		_outline(check, Rect2i(Vector2i((n.position * Vector2(PICTURE_SIZE)).round()), Vector2i((n.size * Vector2(PICTURE_SIZE)).round())))
	_pictures[String(id)] = {"marks": out}
	check.save_png(out_dir.path_join("%s_check.png" % id))
	print("saved picture %s (%d marks)" % [id, out.size()])


func _outline(img: Image, r: Rect2i) -> void:
	r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size() - Vector2i.ONE))
	for t in 3:
		for x in range(r.position.x, r.end.x):
			img.set_pixel(x, mini(r.position.y + t, img.get_height() - 1), Color.YELLOW)
			img.set_pixel(x, maxi(r.end.y - t, 0), Color.YELLOW)
		for y in range(r.position.y, r.end.y):
			img.set_pixel(mini(r.position.x + t, img.get_width() - 1), y, Color.YELLOW)
			img.set_pixel(maxi(r.end.x - t, 0), y, Color.YELLOW)


# ---- Helpers -----------------------------------------------------------------------

func _rect(c: Control) -> Rect2:
	if c == null or not c.is_visible_in_tree():
		return Rect2()
	if c.size.x >= 2.0 and c.size.y >= 2.0:
		return c.get_global_rect()
	var r := Rect2()
	for child in c.get_children():
		if child is Control and child.is_visible_in_tree() and child.size.x >= 2.0:
			r = _merge(r, child.get_global_rect())
	return r


func _hand_cards(ps: PitchScreen) -> Rect2:
	var r := Rect2()
	for v in ps.views:
		r = _merge(r, v.get_global_rect())
	return r


## The hand index of the first card [param want] accepts, or -1.
func _index_of(ps: PitchScreen, want: Callable) -> int:
	for i in ps.runner.hand.size():
		if want.call(ps.runner.hand[i]):
			return i
	return -1


func _merge(a: Rect2, b: Rect2) -> Rect2:
	if not a.has_area():
		return b
	if not b.has_area():
		return a
	return a.merge(b)


func _around(p: Vector2, s: Vector2, offset: Vector2 = Vector2.ZERO) -> Rect2:
	return Rect2(p + offset - s * 0.5, s)


func _right_part(r: Rect2, w: float) -> Rect2:
	return Rect2(r.end.x - w, r.position.y, w, r.size.y)


func _first_reachable(kind: MapNode.Kind) -> MapNode:
	var reach := shell.game.expedition.reachable()
	for n in reach:
		if n.kind == kind and not n.is_set_piece:
			return n
	return reach[0]


func _key(k: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.pressed = pressed
		root.push_input(ev)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _until(cond: Callable, timeout: float = 60.0) -> void:
	var start := Time.get_ticks_msec()
	while not cond.call():
		await process_frame
		if Time.get_ticks_msec() - start > timeout * 1000.0:
			push_error("guide picture capture v0.3: timed out")
			return
