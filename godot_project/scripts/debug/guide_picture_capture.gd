extends Node
## Makes the pictures in How to play: plays a real run on a fixed seed,
## stops at the moment each guide page talks about (the map, a decision
## window, a hazard, mid-climb, the result, rewards, the deck editor, a
## trader, the pause menu), and saves a 16:9 picture of the screen for that
## page, cropped in where a page is about one part of the screen.
##
##   xvfb-run -a godot --resolution 1920x1080 -- --capture-guide-pictures=/tmp/guide_pictures
##
## Pictures go to res://assets/ui/how_to_play/<page id>.webp, and the
## numbered marks each page puts on its picture go to pictures.json there:
## for every mark, its rect as fractions of the picture (taken from the
## live UI, so they stay right when the layout changes). The labels for the
## marks are in TutorialPages. The folder in the flag gets a check copy of
## every picture with its marks drawn on, to look over.
##
## Development tool only; uses its own save and tutorial files.

const OUT := "res://assets/ui/how_to_play"
const SEED := GameShell.GUIDED_SEED
const PICTURE_SIZE := Vector2i(1440, 810)

var out_dir: String = "/tmp/guide_pictures"
var shell: GameShell
## page id -> {marks: {key: [x, y, w, h]}}
var _pictures: Dictionary = {}


func _ready() -> void:
	shell = get_parent()
	DirAccess.make_dir_recursive_absolute(out_dir)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	# Profiles, saves and tips in a capture folder, never the player's own.
	SaveProfiles.root = "user://capture_guide_profiles"
	SaveProfiles.legacy_dir = "user://capture_guide_legacy/"
	SaveProfiles.wipe_all()
	RunSave.delete()
	TutorialProgress.delete()
	# No keyword tips over the cards: the capture's pointer rests on them.
	# Not saved, so the player's own setting stays as it is.
	GameSettings.card_tips = false
	# No first-time notes from Mags over the pictures either (v0.2): she
	# has her own capture.
	if shell.mags_tips != null:
		shell.mags_tips.set_process(false)
		shell.mags_tips.visible = false
	_run.call_deferred()


func _run() -> void:
	await shell.start_new_run(SEED)
	await _until(func() -> bool: return shell.game != null and shell.game.map_screen != null)
	var game := shell.game
	var ms := game.map_screen
	await _wait(2.0)

	# The goal: the mountain from base camp.
	var crux := game.expedition.map.node(game.expedition.map.crux_ids[0])
	ms.view.set_focus(lerpf(ms.view.node_world(-1).y, ms.view.node_world(crux.id).y, 0.5) - 1.0, false)
	await _wait(1.0)
	_save(&"goal", await _shot(), Rect2(0, 0, 1280, 720), {
		"start": _around(ms.view.screen_pos(-1), Vector2(120, 70), Vector2(0, 8)),
		"crux": _around(ms.view.screen_pos(crux.id), Vector2(150, 70), Vector2(0, 8)),
		"act": _rect(ms.weather_panel),
		"score": _right_part(_rect(ms.top_bar), 170),
	})
	ms.view.focus_on_current(false)
	await _wait(0.8)

	# The route map: a climb in reach, hovered.
	var first := _first_reachable(MapNode.Kind.CLIMB)
	ms._on_hover(first.id)
	ms.markers.hovered_id = first.id
	await _wait(0.6)
	var reach: Rect2 = Rect2()
	for n in game.expedition.reachable():
		if n.id != first.id:
			reach = _merge(reach, _around(ms.view.screen_pos(n.id), Vector2(50, 50)))
	_save(&"map", await _shot(), Rect2(0, 0, 1280, 720), {
		"hover": _around(ms.view.screen_pos(first.id), Vector2(56, 56)),
		"panel": _rect(ms.node_panel),
		"reach": reach,
		"legend": _rect(ms.legend),
	})
	ms._on_hover(-2)
	ms.markers.hovered_id = -2

	# Into the first climb.
	ms._on_click(first.id)
	ms._confirm_selected()
	await _until(func() -> bool: return game.encounter != null and game.encounter.is_inside_tree())
	var enc: Node = game.encounter
	var hud: ExpeditionHUD = enc.hud
	await _until(func() -> bool: return hud.window_open())
	await _wait(1.2)

	# The pause before the climb: climb on.
	var dw := hud.decision
	enc.handle_key(KEY_ENTER)

	# Mid-climb: the climb, the bars and the score, all from one frame.
	await _until(func() -> bool: return enc.runner.resolutions.size() >= 2)
	await enc.beat_presented
	await _wait(0.35)
	var climber: Vector2 = hud.climber_screen_pos.call()
	var header := _rect(hud.top.header)
	var combo := _rect(hud.top.combo)
	var target_chip := Rect2(combo.end.x - 150, combo.position.y + 58, 150, 32)
	var frame := await _shot()
	_save(&"climb", frame, Rect2(0, 0, 1280, 720), {
		"header": header.merge(Rect2(header.position.x + 40, header.end.y, 260, 30)),
		"climber": Rect2(climber - Vector2(60, 100), Vector2(120, 145)),
		"next": _rect(hud.next_plate),
		"speed": _rect(hud._hint),
	})
	_save(&"resources", frame, Rect2(200, 0, 854, 480), {
		"grip": _rect(hud.top.grip_bar),
		"stamina": _rect(hud.top.stamina_bar),
		"momentum": _rect(hud.top.momentum),
	})
	_save(&"score", frame, Rect2(426, 0, 854, 480), {
		"popup": Rect2(climber.x - 110, climber.y - 155, 220, 100),
		"score": Rect2(combo.end.x - 196, combo.position.y + 2, 120, 56),
		"multiplier": Rect2(combo.end.x - 80, combo.position.y + 2, 80, 56),
		"target": target_chip,
	})

	# Hazards and keys: the first hazard window.
	enc.presenter.playback_speed = 2.0
	await _until(func() -> bool:
		if hud.window_open() and enc.runner.window.kind != DecisionWindow.Kind.HAZARD:
			enc.handle_key(KEY_ENTER)
		return hud.window_open() and enc.runner.window.kind == DecisionWindow.Kind.HAZARD, 60.0)
	await _wait(1.2)
	var keys_frame := await _shot()
	_save(&"keys", keys_frame, Rect2(0, 0, 1280, 720), {
		"card_keys": _key_strip(dw),
		"safer_key": _rect(dw._option("s").view),
		"enter": _rect(dw._option("continue").view),
		"list": _rect(dw._preview),
		"hint": _rect(hud._hint),
	})
	var ward := ""
	for opt in dw._options:
		if opt.card != null and ward == "" and String(opt.card.id) in ["calculated_risk", "brace"]:
			ward = opt.id
	if ward != "":
		dw.debug_hover(ward)
	await _wait(0.5)
	var hazard_marks := {
		"ahead": _rect(dw._ahead),
		"safer": _rect(dw._option("s").view),
		"preview": _rect(dw._preview),
	}
	if ward != "":
		hazard_marks["ward"] = _rect(dw._option(ward).view)
	_save(&"hazards", await _shot(), Rect2(0, 0, 1280, 720), hazard_marks)
	_unhover(dw)
	await _wait(0.3)
	enc.handle_key(KEY_S)
	await _frames(2)
	enc.handle_key(KEY_S)
	print("took the safer route; waiting for the ledge")

	# Your hand: the resting ledge's pause, a card you can play hovered.
	await _until(func() -> bool:
		if hud.window_open() and enc.runner.window.kind != DecisionWindow.Kind.REST and enc.runner.window.acted:
			enc.handle_key(KEY_ENTER)
		return hud.window_open() and enc.runner.window.kind == DecisionWindow.Kind.REST, 60.0)
	await _wait(1.2)
	var playable := ""
	for opt in dw._options:
		if opt.card != null and playable == "" and String(opt.card.id) == "rest_step":
			playable = opt.id
	if playable == "":
		playable = dw._options[0].id
	dw.debug_hover(playable)
	await _wait(0.5)
	var hovered := _rect(dw._option(playable).view)
	_save(&"windows", await _shot(), Rect2(0, 0, 1280, 720), {
		"hand": _hand_cards(dw),
		"cost": Rect2(hovered.position + Vector2(-4, -4), Vector2(46, 46)),
		"preview": _rect(dw._preview),
		"continue": _rect(dw._option("continue").view),
	})
	_unhover(dw)
	await _wait(0.3)

	# Play the rest of the climb out to its result.
	enc.presenter.playback_speed = 6.0
	await _until(func() -> bool:
		if hud.window_open():
			if enc.runner.window.kind == DecisionWindow.Kind.HAZARD and not enc.runner.window.acted:
				enc.handle_key(KEY_S)
				enc.handle_key(KEY_S)
			else:
				enc.handle_key(KEY_ENTER)
		return enc.is_section_over() and not enc.overlay_open() and hud.result_panel.visible, 120.0)
	# The rewards open by themselves 1.6 s after the top (AUTO_REWARD_DELAY).
	await _wait(1.2)
	var result := await _shot()
	_save(&"targets", result, Rect2(0, 0, 1280, 720), {
		"result": _rect(hud.result_panel),
		"target": target_chip,
	})
	_save(&"build", result, Rect2(187, 100, 1093, 615), _build_marks(hud))

	# Rewards: the first card picked.
	enc.handle_key(KEY_ENTER)
	await _until(func() -> bool: return game.reward_screen.is_open())
	await _wait(1.0)
	var rs := game.reward_screen
	var taken: StringName = rs.offer.cards[0].id
	rs.debug_select(0)
	await _wait(0.5)
	var offers := Rect2()
	for v in rs._views:
		offers = _merge(offers, _rect(v))
	_save(&"rewards", await _shot(), Rect2(0, 0, 1280, 720), {
		"cards": offers,
		"supplies": _rect(rs._cache),
		"next": _rect(rs._confirm),
	})
	rs._confirm_selected()
	await _until(func() -> bool: return game.encounter == null and shell._map_idle(), 30.0)
	await _wait(1.2)

	# The deck editor, from the map, the new card selected.
	game.map_screen.handle_key(KEY_D)
	await _until(func() -> bool: return game.deck_editor.is_open())
	await _wait(0.6)
	var de := game.deck_editor
	de.debug_select(taken)
	await _wait(0.5)
	var xf := de.get_global_transform()
	_save(&"deck", await _shot(), Rect2(0, 0, 1280, 720), {
		"row": xf * (de._rows["build"] as Rect2),
		"deck": xf * (de._rows["hand"] as Rect2),
		"bench": xf * (de._rows["bench"] as Rect2),
		"detail": xf * (de._rows["side"] as Rect2),
	})
	de.close()
	await _wait(0.6)

	# A trader.
	await _trader_picture()

	# Pausing and saving: the pause menu over the map.
	shell.open_pause()
	await _wait(0.6)
	var pm := shell.pause_menu
	var pause_marks := {
		"resume": _rect(pm.buttons[0]),
		"how": _rect(pm.buttons[2]),
		"quit": _rect(pm.buttons[pm.buttons.size() - 1]),
	}
	if pm._note != null and pm._note.visible and pm._note.text != "":
		pause_marks["note"] = _rect(pm._note)
	_save(&"saving", await _shot(), Rect2(0, 0, 1280, 720), pause_marks)
	shell.close_pause()

	var f := FileAccess.open(OUT.path_join("pictures.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(_pictures, "\t", true))
	f.close()
	RunSave.delete()
	TutorialProgress.delete()
	print("CAPTURE DONE")
	get_tree().quit(0)


## A trader stall, reached from the stop before it (like map_capture does).
func _trader_picture() -> void:
	var game := shell.game
	var e := game.expedition
	var trader: MapNode = null
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.SHOP and n.act == 0 and not n.prev.is_empty():
			trader = n
			break
	if trader == null:
		push_error("no trader in act I")
		return
	var back := e.current_id
	e.current_id = trader.prev[0]
	e.deck.add_supplies(140)
	var ms := game.map_screen
	ms.refresh(false)
	ms.view.focus_on_current(false)
	ms._on_click(trader.id)
	ms._confirm_selected()
	await _until(func() -> bool: return game.trader_screen.is_open())
	await _wait(1.0)
	var ts := game.trader_screen
	var cards := Rect2()
	for v in ts._views:
		cards = _merge(cards, _rect(v))
	var sale := Rect2()
	for t in ts._sale_tags:
		if t.visible and t.text != "":
			sale = _rect(t).grow(4)
	var marks := {
		"cards": cards,
		"meal": _rect(ts._meal),
		"supplies": _rect(ts._sub),
	}
	if sale.has_area():
		marks["sale"] = sale
	_save(&"stops", await _shot(), Rect2(0, 0, 1280, 720), marks)
	ts.close()
	await _wait(0.4)
	e.current_id = back
	ms.refresh(false)
	ms.view.focus_on_current(false)
	await _wait(0.6)


func _build_marks(hud: ExpeditionHUD) -> Dictionary:
	var row := _rect(hud.row)
	var marks := {"row": row}
	# The order numbers sit on the row's top edge, one per card.
	var nums := Rect2()
	for v in hud.row.views:
		var r := _rect(v)
		nums = _merge(nums, Rect2(r.get_center().x - 16, r.position.y - 28, 32, 32))
	if nums.has_area():
		marks["order"] = nums
	if hud.ticker != null and hud.ticker.is_visible_in_tree():
		var t := _rect(hud.ticker)
		if t.has_area():
			marks["ticker"] = t
	return marks


func _unhover(dw: DecisionWindowUI) -> void:
	for opt in dw._options:
		var v: Control = opt.view
		if v.has_method("force_hover"):
			v.call("force_hover", false)


## The cards in the hand (not the signpost or the seal).
func _hand_cards(dw: DecisionWindowUI) -> Rect2:
	var r := Rect2()
	for opt in dw._options:
		if opt.card != null:
			r = _merge(r, _rect(opt.view))
	return r


## The strip along the bottom of the hand where the card keys show.
func _key_strip(dw: DecisionWindowUI) -> Rect2:
	var r := _hand_cards(dw)
	return Rect2(r.position.x, r.end.y - 40, r.size.x, 44)


# ---- Saving ------------------------------------------------------------------------

## The screen as it is now.
func _shot() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


func _save(id: StringName, img: Image, crop: Rect2, marks: Dictionary) -> void:
	var vp_size := get_viewport().get_visible_rect().size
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

## [param c]'s screen rect; for a holder with no size of its own, the rect
## around its visible children.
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


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _until(cond: Callable, timeout: float = 20.0) -> void:
	var start := Time.get_ticks_msec()
	while not cond.call():
		await get_tree().process_frame
		if Time.get_ticks_msec() - start > timeout * 1000.0:
			push_error("guide picture capture: timed out")
			return
