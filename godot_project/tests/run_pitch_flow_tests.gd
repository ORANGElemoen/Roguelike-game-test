extends SceneTree
## Flow tests for the v0.3 run: the real expedition scene with the
## turn-based pitch in it (map → pitch → reward picks → map, Prue's stall,
## the deck view, a fall, a save and load).
##
##   godot --headless --script res://tests/run_pitch_flow_tests.gd
##
## Exit code 0 = all passed.

const EXPEDITION_SCENE := "res://scenes/main/expedition.tscn"
const MAX_FRAMES := 20000

var game: ExpeditionGame
var failures: PackedStringArray = []
var _scenario: String = ""
var _total := 0


func _initialize() -> void:
	ExpeditionGame.use_pitch = true
	StoryScene.auto_skip = true
	_run.call_deferred()


func _run() -> void:
	for name in [
		"a_new_run_starts_with_the_pitch_deck",
		"keys_play_a_pitch_and_the_run_carries_on",
		"a_topped_pitch_offers_a_card_and_1_twice_takes_it",
		"clicks_during_a_count_wait_in_line",
		"cards_that_stay_keep_their_place_in_your_hand",
		"a_click_on_a_pile_shows_its_cards",
		"end_turn_sits_clear_above_the_discard",
		"view_upgrades_shows_every_card_upgraded",
		"the_map_opens_mid_climb_and_changes_nothing",
		"a_look_at_the_map_waits_for_the_count_and_end_turn",
		"the_map_and_deck_open_over_a_reward",
		"the_result_ignores_a_stray_click",
		"a_stray_click_cant_take_a_reward",
		"d_opens_the_deck_view_and_closes_it",
		"prue_sells_a_card_for_supplies",
		"a_fall_ends_the_run",
		"the_deck_and_rack_survive_a_save",
		"a_storm_pitch_offers_gear_first",
		"the_first_pitch_teaches_moves_brace_and_end_turn",
		"end_turn_says_what_the_hit_will_do",
		"h_shows_a_good_line_and_it_climbs_what_it_says",
		"after_the_summit_enter_climbs_above_until_a_fall",
		"arrows_pick_a_card_and_enter_plays_it",
		"the_rack_reorders_in_the_deck_view",
		"a_full_rack_asks_which_piece_to_swap",
		"a_played_card_flies_and_the_hand_closes_up",
		"dragging_a_card_up_plays_it_and_a_short_drag_puts_it_back",
	]:
		_total += 1
		_scenario = name
		var before := failures.size()
		await _start_game(7)
		await call(name)
		await _stop_game()
		if failures.size() == before:
			print("  PASS  pitch_flow::%s" % name)
	for f in failures:
		printerr("  FAIL  pitch_flow::%s" % f)
	print("%d pitch flow tests, %d failed" % [_total, failures.size()])
	quit(0 if failures.is_empty() else 1)


# ---- Scenarios -----------------------------------------------------------------

func a_new_run_starts_with_the_pitch_deck() -> void:
	var e := game.expedition
	_check(e.pitch_mode, "a new run is in pitch mode")
	_check(e.climb_deck.size() == PitchCardLibrary.starter_deck(&"").size(), "the starter deck has %d cards, got %d" % [PitchCardLibrary.starter_deck(&"").size(), e.climb_deck.size()])
	_check(e.gear.is_empty(), "the rack starts empty")
	_check(e.grip == ExpeditionState.PITCH_MAX_GRIP, "Grip starts full at %d, got %d" % [ExpeditionState.PITCH_MAX_GRIP, e.grip])


## Picks and plays cards by key, ends turns with Space, then Enter on the
## result; the run goes back to the map with metres counted.
func keys_play_a_pitch_and_the_run_carries_on() -> void:
	var log_before := game.expedition.climb_log.size()
	await _enter_first_climb()
	_check(game.encounter is PitchScreen, "a climb opens the pitch screen")
	var enc := game.encounter as PitchScreen
	if enc == null:
		return
	var frames := 0
	while not enc.is_section_over() and frames < MAX_FRAMES:
		frames += 1
		var played := false
		for i in enc.runner.hand.size():
			if enc.runner.can_play(i):
				_press(KEY_1 + i)
				_press(KEY_1 + i)
				await _frames(2)
				played = true
				break
		if not played:
			_press(KEY_SPACE)
			await _frames(2)
		while enc.busy and frames < MAX_FRAMES:
			frames += 1
			await process_frame
	_check(enc.is_section_over(), "the pitch ends")
	_press(KEY_ENTER)
	await _back_on_map(true)
	var e := game.expedition
	_check(e.climb_log.size() == log_before + 1, "the pitch is logged")
	if e.status == ExpeditionState.Status.CLIMBING:
		_check(e.metres > 0.0, "metres are counted")
		_check(e.score == int(e.metres), "score is the metres")
		_check(game.map_screen.accepting_input, "the map takes keys again")


func a_topped_pitch_offers_a_card_and_1_twice_takes_it() -> void:
	var size_before := game.expedition.climb_deck.size()
	await _enter_first_climb()
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	_auto(enc)
	var saw_pick := false
	var frames := 0
	while frames < MAX_FRAMES:
		frames += 1
		await process_frame
		if game.pick_screen.is_open():
			saw_pick = true
			_press(KEY_1)
			await _frames(3)
		elif game.encounter == null and game.map_screen.is_inside_tree() and game.map_screen.accepting_input:
			break
	var e := game.expedition
	if e.status != ExpeditionState.Status.CLIMBING:
		return  # a fall gets no reward
	_check(saw_pick, "a topped pitch opens the card pick")
	_check(e.climb_deck.size() == size_before + 1 or e.climb_deck.any(func(k: String) -> bool: return k.ends_with("+")), "the picked card is in the deck")


func the_rack_reorders_in_the_deck_view() -> void:
	var e := game.expedition
	for g in [&"chalk_bag", &"ice_axe", &"crimp_tape"]:
		e.add_gear(g)
	var before := float(PitchDeckView.rack_example(e).metres)
	game.map_screen.handle_key(KEY_D)
	await _frames(2)
	var dv := game.pitch_deck_view
	_check(dv.is_open(), "D opens the deck view")
	_press(KEY_TAB)
	await _frames(2)
	_check(dv.held == 0, "Tab picks up the first piece, got %d" % dv.held)
	_press(KEY_RIGHT)
	await _frames(2)
	_check(e.gear == ([&"ice_axe", &"chalk_bag", &"crimp_tape"] as Array[StringName]), "→ moves Chalk Bag after Ice Axe: %s" % [e.gear])
	var after := float(PitchDeckView.rack_example(e).metres)
	_check(after < before, "Chalk Bag after the x1.3 climbs less (%.2f, was %.2f)" % [after, before])
	_press(KEY_ENTER)
	await _frames(2)
	_check(dv.is_open() and dv.held == -1, "Enter puts the piece down and keeps the view open")
	_press(KEY_3)
	await _frames(2)
	_check(dv.held == 2, "3 picks up the third piece")
	_press(KEY_LEFT)
	_press(KEY_LEFT)
	await _frames(2)
	_check(e.gear[0] == &"crimp_tape", "← ← moves it to the front: %s" % [e.gear])
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(dv.is_open(), "Esc first puts the piece down")
	_press(KEY_ESCAPE)
	await _frames(3)
	_check(not dv.is_open() and game.map_screen.accepting_input, "Esc again closes it and the map takes keys")


func a_full_rack_asks_which_piece_to_swap() -> void:
	var e := game.expedition
	for g in [&"chalk_bag", &"old_cams", &"crimp_tape", &"jug_gloves", &"ice_axe"]:
		e.add_gear(g)
	_check(e.rack_full(), "five pieces fill the rack")
	var took := [null]
	var call_it := func() -> void: took[0] = await game._rack_gear(&"headlamp")
	call_it.call()
	await _frames(3)
	_check(game.pick_screen.is_open() and game.pick_screen.heading == "YOUR RACK IS FULL", "a full rack asks which piece to take off")
	_check(game.pick_screen.items.size() == 5, "it shows the five pieces on the rack")
	_press(KEY_2)
	await _frames(2)
	_press(KEY_2)
	await _frames(4)
	_check(took[0] == true, "taking a piece puts the new one on")
	_check(e.gear[1] == &"headlamp" and not &"old_cams" in e.gear and e.gear.size() == 5, "Headlamp takes Old Cams' place: %s" % [e.gear])
	took[0] = null
	call_it = func() -> void: took[0] = await game._rack_gear(&"belay_plate")
	call_it.call()
	await _frames(3)
	_press(KEY_S)
	await _frames(4)
	_check(took[0] == false and not &"belay_plate" in e.gear, "Keep my rack leaves it as it was")


func a_played_card_flies_and_the_hand_closes_up() -> void:
	await _enter_first_climb()
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	await _wait_idle(enc)
	var i := _hand_index(enc, func(c: PitchCard) -> bool: return c.kind == PitchCard.Kind.MOVE)
	var flown := enc.views[i]
	enc.play_card(i)
	await _frames(2)
	_check(flown.get_parent() == enc and flown.z_index > 0, "the played card leaves the hand and flies over the screen")
	_check(enc.views.size() == enc.runner.hand.size(), "the hand's cards match the hand while it flies (%d, %d)" % [enc.views.size(), enc.runner.hand.size()])
	await _wait_idle(enc)
	await create_timer(0.6).timeout
	_check(not is_instance_valid(flown), "the flown card is gone once it lands")
	for v in enc.views:
		_check(v.position.distance_to(v.home) < 1.0, "every card has slid home")
	_press(KEY_SPACE)
	await _frames(3)
	_check(enc.views.all(func(v: PitchCardView) -> bool: return v.mouse_filter == Control.MOUSE_FILTER_IGNORE), "End turn sweeps the hand away")
	await _wait_idle(enc)
	await create_timer(0.8).timeout
	if not enc.is_section_over():
		_check(enc.views.size() == enc.runner.hand.size() and enc.views.all(func(v: PitchCardView) -> bool: return v.position.distance_to(v.home) < 1.0), "the next hand is dealt in")


## Polish pass, 27 Dec 2026: a card clicked while another is still being
## counted used to be lost. Now it waits in line and plays next, and End
## turn pressed during a count ends the turn after it.
func clicks_during_a_count_wait_in_line() -> void:
	await _enter_first_climb()
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	await _wait_idle(enc)
	await create_timer(0.8).timeout
	var i := _hand_index(enc, func(c: PitchCard) -> bool: return c.cost == 1)
	enc.play_card(i)
	await _frames(2)
	_check(enc.busy, "the first card is being counted")
	var j := _hand_index(enc, func(c: PitchCard) -> bool: return c.cost == 1)
	var second: PitchCard = enc.runner.hand[j]
	_check(enc.views[j].card == second and enc.views[j].key_text == str(j + 1), "the cards left have their new keys at once")
	var view := enc.views[j]
	enc._on_card_pressed(view)
	_check(view.queued == 1, "the clicked card waits in line")
	enc._on_card_pressed(view)
	_check(enc._queue.size() == 1, "clicking it again doesn't line it up twice")
	_press(KEY_SPACE)
	await _frames(1)
	_check(enc._queue.size() == 2 and enc.runner.turn == 1, "End turn waits behind it")
	var t := Time.get_ticks_msec()
	while enc.runner.turn == 1 and not enc.done and Time.get_ticks_msec() - t < 6000:
		await process_frame
	_check(enc.runner.cards_played == 2, "both cards were played, got %d" % enc.runner.cards_played)
	_check(enc.runner.turn == 2 or enc.done, "and then the turn ended")
	_check(enc._queue.is_empty(), "nothing is left in line")


## Clicking the draw or discard pile shows its cards face up, sorted so
## the next draw isn't given away; right-click reads one; keys don't reach
## the hand behind it; Esc goes back to the climb without pausing.
func a_click_on_a_pile_shows_its_cards() -> void:
	await _enter_first_climb()
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	await _wait_idle(enc)
	await create_timer(0.8).timeout
	var pv := enc.pile_view
	var draw_at := enc._draw_pile.get_global_rect().get_center()
	_mouse_move(draw_at)
	await _frames(2)
	_mouse_button(draw_at, true)
	_mouse_button(draw_at, false)
	await _frames(2)
	_check(pv.is_open() and pv.pile == PitchPileView.Pile.DRAW, "a click on the draw pile opens it")
	_check(pv.views.size() == enc.runner.draw_pile.size(), "every card in it is shown, got %d of %d" % [pv.views.size(), enc.runner.draw_pile.size()])
	var shown: Array = pv.views.map(func(v: PitchCardView) -> PitchCard: return v.card)
	_check(shown == PitchPileView.sorted(enc.runner.draw_pile), "sorted, not in draw order")
	await create_timer(0.5).timeout
	var card_at := pv.views[1].get_global_rect().get_center()
	_mouse_move(card_at)
	await _frames(2)
	_mouse_button(card_at, true, MOUSE_BUTTON_RIGHT)
	_mouse_button(card_at, false, MOUSE_BUTTON_RIGHT)
	await _frames(2)
	_check(CardInspector.is_open() and CardInspector._current.card == pv.views[1].card, "right-click reads that card")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not CardInspector.is_open() and pv.is_open(), "Esc closes the card first, the pile stays")
	_press(KEY_1)
	_press(KEY_1)
	_press(KEY_SPACE)
	await _frames(2)
	_check(enc.runner.cards_played == 0 and enc.runner.turn == 1, "keys don't play the hand behind it")
	_press(KEY_TAB)
	await _frames(1)
	_check(pv.pile == PitchPileView.Pile.DISCARD and pv.views.is_empty(), "Tab shows the discard, empty on turn 1")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not pv.is_open() and is_instance_valid(enc) and enc.runner.turn == 1, "Esc goes back to the climb")
	enc.request_end_turn()
	await _wait_idle(enc)
	await _frames(4)
	_press(KEY_D)
	await _frames(1)
	_check(pv.is_open() and pv.pile == PitchPileView.Pile.DECK and pv.views.size() == game.expedition.climb_deck.size(), "D opens the whole deck")
	pv.show_pile(PitchPileView.Pile.DISCARD)
	_check(pv.views.size() == enc.runner.discard.size() and not pv.views.is_empty(), "the discard shows what was left at End turn")


## U in the deck shows each card as its upgraded version and back again;
## the deck itself isn't touched.
func view_upgrades_shows_every_card_upgraded() -> void:
	game.expedition.climb_deck[0] = "reach+"
	var keys := game.expedition.climb_deck.duplicate()
	await _enter_first_climb()
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	await _wait_idle(enc)
	enc.run_buttons.deck_btn.pressed.emit()
	await _frames(1)
	var pv := enc.pile_view
	_check(pv.is_open() and pv.pile == PitchPileView.Pile.DECK, "the Deck button opens the deck")
	_press(KEY_U)
	await _frames(1)
	_check(pv.views.size() == keys.size() and pv.views.all(func(v: PitchCardView) -> bool: return v.card.upgraded), "every card is shown upgraded")
	_check(pv.views.filter(func(v: PitchCardView) -> bool: return v.show_changes).size() == keys.size() - 1, "all but the one that already is show what changes")
	_press(KEY_U)
	await _frames(1)
	_check(pv.views.filter(func(v: PitchCardView) -> bool: return v.card.upgraded).size() == 1, "and back to the cards as they are")
	_check(game.expedition.climb_deck == keys and enc.deck_keys == keys, "the deck itself didn't change")
	# The map's deck view does the same.
	var dv := game.pitch_deck_view
	pv.close()
	dv.open(game.expedition)
	_press(KEY_U)
	await _frames(1)
	_check(dv._cards.size() == keys.size() and dv._cards.all(func(v: PitchCardView) -> bool: return v.card.upgraded), "the deck on the map too")
	_check(game.expedition.climb_deck == keys, "still the same deck")
	dv.close()


## Everything a save of the run would hold (without the time it was made).
func _run_state() -> String:
	var d := RunSave.to_dict(game.expedition, RunStats.new())
	d.erase("saved_at")
	d.erase("saved_unix")
	return JSON.stringify(d)


func _pitch_state(enc: PitchScreen) -> Array:
	var r := enc.runner
	return [r.turn, r.height, r.grip, r.brace, r.stamina, r.flow, r.pace, r.hand.duplicate(), r.draw_pile.duplicate(), r.discard.duplicate(), enc.views.duplicate(), enc.selected]


## The Map button shows the route ahead during a climb. Nothing on it can
## be chosen, and going back finds the climb and the run as they were.
func the_map_opens_mid_climb_and_changes_nothing() -> void:
	await _enter_first_climb()
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	await _wait_idle(enc)
	await _play_by_key(enc, _hand_index(enc, func(c: PitchCard) -> bool: return c.cost == 1))
	await create_timer(0.8).timeout
	var was := _pitch_state(enc)
	var run := _run_state()
	enc.run_buttons.map_btn.pressed.emit()
	await _frames(3)
	var map := game.map_screen
	_check(game.peeking and map.is_inside_tree() and map.looking and not enc.visible, "the Map button shows the map")
	_check(int(map.top_bar.grip_bar.value) == enc.runner.grip, "with the Grip you have in the climb")
	var ahead := game.expedition.reachable()
	_check(not ahead.is_empty(), "the next stops are known")
	map._on_click(ahead[0].id)
	map._on_click(ahead[0].id)
	map.handle_key(KEY_RIGHT)
	map.handle_key(KEY_N)
	_press(KEY_1)
	_press(KEY_1)
	_press(KEY_SPACE)
	await _frames(3)
	_check(game.peeking and game.encounter == enc and not map.go_button.visible, "no route can be picked from it")
	map._on_hover(ahead[0].id)
	_check(map.node_panel.title != "WHAT'S AHEAD", "hovering a point still tells you what it is")
	_press(KEY_ESCAPE)
	await _frames(3)
	_check(not game.peeking and not map.is_inside_tree() and enc.visible and not enc.done, "Esc goes back to the climb")
	_check(_pitch_state(enc) == was, "the climb is exactly as it was left")
	_check(_run_state() == run, "and so is the run")
	await _play_by_key(enc, _hand_index(enc, func(c: PitchCard) -> bool: return c.cost == 1))
	_check(enc.runner.cards_played == 2, "and it plays on")


## Asked for while a card is being counted with End turn waiting: both play
## out first, then the map opens, so no hit lands out of sight.
func a_look_at_the_map_waits_for_the_count_and_end_turn() -> void:
	await _enter_first_climb()
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	enc.runner.gear.assign([&"chalk_bag", &"ice_axe"])
	await _wait_idle(enc)
	await create_timer(0.8).timeout
	enc.play_card(_hand_index(enc, func(c: PitchCard) -> bool: return c.kind == PitchCard.Kind.MOVE))
	await _frames(2)
	_press(KEY_SPACE)
	_press(KEY_M)
	await _frames(2)
	_check(not game.peeking and enc.visible, "the map waits")
	var t := Time.get_ticks_msec()
	while not game.peeking and Time.get_ticks_msec() - t < 6000:
		await process_frame
	_check(game.peeking and enc.runner.turn == 2 and enc.runner.cards_played == 1, "the card and End turn played first, then it opens")
	_press(KEY_M)
	await _frames(3)
	_check(not game.peeking and enc.visible and enc.runner.turn == 2, "M closes it again")
	# Its deck does the same.
	enc.play_card(_hand_index(enc, func(_c: PitchCard) -> bool: return true))
	await _frames(1)
	_press(KEY_D)
	_check(not enc.pile_view.is_open(), "the deck waits for the count too")
	await _wait_idle(enc)
	await _frames(3)
	_check(enc.pile_view.is_open(), "then it opens")


## Over a reward the same two buttons work, and the reward is still there after.
func the_map_and_deck_open_over_a_reward() -> void:
	await _enter_first_climb()
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	_auto(enc)
	var n := 0
	while not game.pick_screen.is_open() and n < MAX_FRAMES:
		n += 1
		await process_frame
	await _frames(3)
	if not game.pick_screen.is_open():
		_check(false, "no reward came up")
		return
	var items := game.pick_screen.items.duplicate()
	var deck := game.expedition.climb_deck.size()
	_check(game.run_buttons.visible, "Map and Deck are there over the reward")
	_press(KEY_M)
	await _frames(3)
	_check(game.peeking and game.map_screen.is_inside_tree(), "M shows the map")
	_press(KEY_1)
	_press(KEY_1)
	_press(KEY_S)
	await _frames(2)
	_press(KEY_ESCAPE)
	await _frames(3)
	_check(not game.peeking and game.pick_screen.is_open() and game.pick_screen.items == items, "back at the same reward")
	_press(KEY_D)
	await _frames(2)
	_check(game.pitch_deck_view.is_open(), "D shows the deck")
	_press(KEY_S)
	_press(KEY_1)
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not game.pitch_deck_view.is_open() and game.pick_screen.is_open() and game.expedition.climb_deck.size() == deck, "and the reward still waits")


## End turn is bottom right, right above the discard pile, and touches
## neither the hand nor the panels, whatever the window's shape.
func end_turn_sits_clear_above_the_discard() -> void:
	await _enter_first_climb()
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	await _wait_idle(enc)
	await create_timer(0.9).timeout
	for vs in [Vector2(1280, 720), Vector2(1280, 800), Vector2(1720, 720)]:
		enc.set_anchors_preset(Control.PRESET_TOP_LEFT)
		enc.size = vs
		await _frames(2)
		var end := Rect2(enc._end_btn.position, enc._end_btn.size)
		var pile := Rect2(enc._discard_pile.position, enc._discard_pile.size)
		_check(Rect2(Vector2.ZERO, vs).encloses(end) and Rect2(Vector2.ZERO, vs).encloses(pile), "%s: both on screen" % vs)
		_check(end.end.y <= pile.position.y and pile.position.y - end.end.y < 12.0, "%s: right above the pile" % vs)
		_check(not end.intersects(Rect2(enc._count.position, enc._count.size)), "%s: clear of the count panel" % vs)
		for n in [5, 8]:
			var last: Array = enc._hand_slot(n - 1, n)
			_check(enc.hand_box.position.x + last[0].x + PitchCardView.SIZE.x <= end.position.x, "%s: clear of a hand of %d" % [vs, n])


## A card that stays in the hand keeps its view, so a hover isn't lost.
func cards_that_stay_keep_their_place_in_your_hand() -> void:
	await _enter_first_climb()
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	await _wait_idle(enc)
	var before := enc.views.duplicate()
	var i := _hand_index(enc, func(c: PitchCard) -> bool: return not c.fx.has("draw"))
	enc.play_card(i)
	await _wait_idle(enc)
	before.remove_at(i)
	_check(enc.views == before, "the other cards are the same views as before")


## The click that plays the last card can't also skip the result.
func the_result_ignores_a_stray_click() -> void:
	await _enter_first_climb()
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	await _wait_idle(enc)
	enc.runner.height = enc.pitch.height
	enc.runner.topped = true
	enc._finish()
	_press(KEY_ENTER)
	await _frames(1)
	_check(enc._result.visible, "Enter in the first moment doesn't skip the result")
	await create_timer(0.5).timeout
	_press(KEY_ENTER)
	await _frames(1)
	_check(not enc._result.visible, "a moment later it goes on")


## A double click on the result's Go on used to take whichever card was
## dealt under the pointer.
func a_stray_click_cant_take_a_reward() -> void:
	var items := [{"kind": "card", "id": &"dyno"}, {"kind": "card", "id": &"smear"}]
	var took := [-9]
	var run := func() -> void: took[0] = await game.pick_screen.choose("TOPPED OUT", "", items, "Skip")
	run.call()
	await _frames(2)
	var at: Vector2 = game.pick_screen._nodes[0].position + PitchCardView.SIZE * 0.5
	game.pick_screen._click(0)
	_check(took[0] == -9, "a click in the first moment takes nothing (%s)" % at)
	await create_timer(0.4).timeout
	game.pick_screen._click(1)
	await _frames(1)
	_check(took[0] == 1, "a click after that takes the card")


## Drag to play (UI and game feel pass, 26 Dec 2026), by real mouse events:
## a card let go over the wall is played; one let go in the hand drops back
## home, and a plain click still plays.
func dragging_a_card_up_plays_it_and_a_short_drag_puts_it_back() -> void:
	await _enter_first_climb()
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	await _wait_idle(enc)
	await create_timer(0.8).timeout
	var i := _hand_index(enc, func(c: PitchCard) -> bool: return true)
	if i < 0:
		_check(false, "nothing playable")
		return
	var n := enc.runner.hand.size()
	var v := enc.views[i]
	var start := v.get_global_rect().get_center()
	# A short drag that stays in the hand: back home, nothing played.
	_mouse_button(start, true)
	await _frames(1)
	_mouse_move(start + Vector2(30, -20))
	await _frames(2)
	_check(v.dragging, "moving past a few pixels picks the card up")
	_mouse_button(start + Vector2(30, -20), false)
	await create_timer(0.45).timeout
	_check(enc.runner.hand.size() == n, "let go in the hand: nothing is played")
	_check(v.position.distance_to(v.home) < 1.0, "and the card drops back home")
	# Dragged up over the wall: played.
	start = v.get_global_rect().get_center()
	var wall_at := enc.wall.get_global_rect().get_center()
	_mouse_button(start, true)
	await _frames(1)
	for k in 6:
		_mouse_move(start.lerp(wall_at, (k + 1) / 6.0))
		await _frames(1)
	_check(enc._drag_ready, "over the wall it's ready to play")
	_mouse_button(wall_at, false)
	await _wait_idle(enc)
	_check(enc.runner.hand.size() < n or enc.is_section_over(), "let go over the wall: the card is played")


func _mouse_move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	root.push_input(e, true)


func _mouse_button(at: Vector2, down: bool, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = at
	e.global_position = at
	e.button_index = button
	e.pressed = down
	root.push_input(e, true)


func d_opens_the_deck_view_and_closes_it() -> void:
	game.map_screen.handle_key(KEY_D)
	await _frames(2)
	_check(game.pitch_deck_view.is_open(), "D on the map opens the deck view")
	_check(not game.map_screen.accepting_input, "the map waits while it shows")
	_press(KEY_ESCAPE)
	await _frames(3)
	_check(not game.pitch_deck_view.is_open(), "Esc closes it")
	_check(game.map_screen.accepting_input, "the map takes keys again")


func prue_sells_a_card_for_supplies() -> void:
	var e := game.expedition
	e.deck.add_supplies(500)
	var node := _first_node_of(MapNode.Kind.SHOP)
	if node == null:
		_check(false, "the mountain has no trader")
		return
	var stock := game.prue_stock(node)
	_check(stock.size() == 6 and stock[5].kind == "service", "Prue has 3 cards, 2 gear and the pack lightening, got %d" % stock.size())
	var supplies := e.deck.supplies
	var size_before := e.climb_deck.size()
	game.visit_trader(node)
	await _frames(3)
	_check(game.pick_screen.is_open(), "Prue's stall opens")
	_press(KEY_1)
	await _frames(2)
	_check(e.deck.supplies == supplies, "the first press only picks")
	_press(KEY_1)
	await _frames(3)
	_check(e.deck.supplies == supplies - int(stock[0].price), "the card cost %d Supplies" % int(stock[0].price))
	_check(e.climb_deck.size() == size_before + 1 or e.climb_deck.any(func(k: String) -> bool: return k.ends_with("+")), "the card is in the deck")
	_press(KEY_S)
	await _frames(3)
	_check(not game.pick_screen.is_open(), "S leaves the stall")


func a_fall_ends_the_run() -> void:
	var e := game.expedition
	e.fingertips_used = true
	e.grip = 1
	await _enter_first_climb()
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	# Space only: no moves and no Brace, so the mountain's first hit lands.
	var frames := 0
	while not enc.is_section_over() and frames < MAX_FRAMES:
		frames += 1
		if not enc.busy:
			_press(KEY_SPACE)
		await _frames(2)
	await _back_on_map(false)
	_check(e.status == ExpeditionState.Status.LOST, "1 Grip with Fingertips spent falls")
	_check(game.map_screen.end_panel.visible, "the end panel shows after a fall")
	game.map_screen.handle_key(KEY_ENTER)
	await _frames(2)
	_check(game.expedition.status == ExpeditionState.Status.CLIMBING and game.expedition.pitch_mode, "Enter starts a new pitch run")
	_check(game.expedition.climb_deck.size() == PitchCardLibrary.starter_deck(&"").size(), "the new run starts from the starter deck")


func the_deck_and_rack_survive_a_save() -> void:
	var e := game.expedition
	e.add_climb_card(&"flash")
	e.add_gear(&"chalk_bag")
	e.add_gear(&"ice_axe")
	e.metres = 123.5
	e.pitches_topped = 3
	var data := RunSave.to_dict(e, null)
	var back: Dictionary = RunSave.from_dict(JSON.parse_string(JSON.stringify(data)), game.config)
	_check(not back.is_empty(), "the save loads")
	if back.is_empty():
		return
	var e2: ExpeditionState = back.expedition
	_check(e2.pitch_mode, "pitch mode is kept")
	_check(e2.climb_deck == e.climb_deck, "the deck is kept: %s" % [e2.climb_deck])
	_check(e2.gear == e.gear, "the rack is kept: %s" % [e2.gear])
	_check(is_equal_approx(e2.metres, 123.5) and e2.pitches_topped == 3, "metres and pitches are kept")


func a_storm_pitch_offers_gear_first() -> void:
	var node := _first_node_of(MapNode.Kind.TECHNICAL)
	if node == null:
		_check(false, "the mountain has no storm pitch")
		return
	var offer := game.pitch_gear_offer(node, 3)
	_check(offer.size() == 3, "three pieces of gear are offered, got %d" % offer.size())
	var seen := {}
	for g in offer:
		seen[g] = true
	_check(seen.size() == offer.size(), "no piece is offered twice")


func the_first_pitch_teaches_moves_brace_and_end_turn() -> void:
	game.guided_pitch = true
	var done := [false]
	game.pitch_lesson_done.connect(func() -> void: done[0] = true)
	await _enter_first_climb()
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	_check(enc.guided and enc.lesson_step == 0, "the lesson starts on step 1")
	_check(enc.runner.hand.any(func(c: PitchCard) -> bool: return c.id == &"chalk_up"), "the first hand has Chalk Up")
	var move := _hand_index(enc, func(c: PitchCard) -> bool: return c.kind == PitchCard.Kind.MOVE)
	_check(move >= 0, "the first hand has a move")
	await _play_by_key(enc, move)
	_check(enc.lesson_step == 1, "a move moves the lesson to Brace, got %d" % enc.lesson_step)
	await _play_by_key(enc, _hand_index(enc, func(c: PitchCard) -> bool: return c.id == &"chalk_up"))
	_check(enc.lesson_step == 2, "Brace moves it to End turn, got %d" % enc.lesson_step)
	_press(KEY_SPACE)
	await _wait_idle(enc)
	if enc.is_section_over():
		_check(done[0], "the lesson ends with the pitch")
		return
	_check(enc.lesson_step == 3, "End turn moves it to the last step, got %d" % enc.lesson_step)
	var any := _hand_index(enc, func(c: PitchCard) -> bool: return true)
	await _play_by_key(enc, any)
	_check(enc.lesson_step == -1 and done[0], "the next card ends the lesson")
	_check(not game.guided_pitch, "the next pitch has no lesson")


## A controller's D-pad comes in as ← →: they step through the hand and
## the reward pick, and Enter (A) plays or takes the picked one.
func arrows_pick_a_card_and_enter_plays_it() -> void:
	await _enter_first_climb()
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	await _wait_idle(enc)
	var n := enc.views.size()
	_press(KEY_RIGHT)
	await _frames(1)
	_check(enc.selected == 0, "→ picks the first card, got %d" % enc.selected)
	_press(KEY_LEFT)
	await _frames(1)
	_check(enc.selected == n - 1, "← from the first wraps to the last, got %d" % enc.selected)
	_press(KEY_LEFT)
	await _frames(1)
	_check(enc.selected == n - 2, "← steps left, got %d" % enc.selected)
	var hand_before := enc.runner.hand.size()
	var can := enc.runner.can_play(enc.selected)
	_press(KEY_ENTER)
	await _wait_idle(enc)
	if can:
		_check(enc.runner.hand.size() < hand_before or enc.is_section_over(), "Enter plays the picked card")
	_auto(enc)
	var frames := 0
	while not game.pick_screen.is_open() and frames < MAX_FRAMES:
		frames += 1
		await process_frame
		if enc.is_section_over() and not game.pick_screen.is_open():
			_press(KEY_ENTER)
	if not game.pick_screen.is_open():
		return  # the pitch was a fall
	var pk := game.pick_screen
	_press(KEY_RIGHT)
	await _frames(1)
	_check(pk.selected == 0, "→ picks the first offer, got %d" % pk.selected)
	_press(KEY_RIGHT)
	await _frames(1)
	_check(pk.selected == 1, "→ steps to the next offer, got %d" % pk.selected)
	var deck_before := game.expedition.climb_deck.duplicate()
	_press(KEY_ENTER)
	frames = 0
	while pk.is_open() and frames < 600:
		frames += 1
		await process_frame
	_check(not pk.is_open(), "Enter closes the pick")
	_check(game.expedition.climb_deck != deck_before, "Enter takes the picked offer (a new card, or a + of one you had)")


func end_turn_says_what_the_hit_will_do() -> void:
	await _enter_first_climb()
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	var dmg := int(enc.runner.intent().damage)
	var w := enc.end_turn_words()
	_check(w[0] == "HIT" and w[1].begins_with("-%d Grip" % dmg), "no Brace: HIT -%d Grip, got %s" % [dmg, w])
	enc.runner.brace = dmg
	w = enc.end_turn_words()
	_check(w[0] == "SAFE", "Brace for all of it: SAFE, got %s" % [w])
	enc.runner.brace = 0
	enc.runner.grip = 1
	enc.runner.fingertips_ready = false
	w = enc.end_turn_words()
	_check(w[0] == "YOU FALL", "1 Grip, no Fingertips: YOU FALL, got %s" % [w])
	enc.runner.fingertips_ready = true
	w = enc.end_turn_words()
	_check(w[0] == "FINGERTIPS", "1 Grip with Fingertips: FINGERTIPS, got %s" % [w])


## Route hints at Grade 0: H numbers a line on the cards; playing it by key
## climbs the metres the hint said; H again hides it.
func h_shows_a_good_line_and_it_climbs_what_it_says() -> void:
	await _enter_first_climb()
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch screen")
		return
	_check(enc.hints_allowed, "route hints are allowed at Grade 0")
	_check(not enc.hint_on(), "the hint starts hidden")
	_press(KEY_H)
	await _frames(2)
	_check(enc.hint_on(), "H shows the line")
	_check(not enc.hint_line.is_empty(), "the first hand has a line to play")
	for k in enc.hint_line.size():
		_check(enc.views[enc.hint_line[k]].hint_step == k + 1, "card %d shows step %d" % [enc.hint_line[k], k + 1])
	var want := enc._hint_metres
	var h0 := enc.runner.height
	var keys: Array[String] = []
	for j in enc.hint_line:
		keys.append(enc.runner.hand[j].key())
	for key in keys:
		var i := -1
		for j in enc.runner.hand.size():
			if enc.runner.hand[j].key() == key:
				i = j
				break
		await _play_by_key(enc, i)
	_check(absf(enc.runner.height - h0 - want) < 0.01 or enc.runner.topped, "the line climbed %.1f m as hinted, got %.1f" % [want, enc.runner.height - h0])
	_press(KEY_H)
	await _frames(2)
	_check(not enc.hint_on(), "H again hides the line")
	for v in enc.views:
		_check(v.hint_step == 0, "no card keeps a hint number once hidden")
	PitchScreen.hints_shown = false


## After a summit the game asks whether to climb above it; Enter says yes,
## the next pitch is above the summit, and a fall there ends it with the
## summit still counted.
func after_the_summit_enter_climbs_above_until_a_fall() -> void:
	var e := game.expedition
	e.status = ExpeditionState.Status.WON
	var done := [false]
	var run := func() -> void:
		await game._climb_above()
		done[0] = true
	run.call()
	await _frames(3)
	_check(game.pick_screen.is_open(), "the game asks whether to climb above the summit")
	_press(KEY_ENTER)
	await _frames(1)
	_check(game.pick_screen.is_open(), "the Enter that left the result can't answer it")
	await create_timer(0.4).timeout
	_press(KEY_ENTER)
	var frames := 0
	while (game.encounter == null or game.loading.is_busy()) and frames < 3000:
		frames += 1
		await process_frame
	var enc := game.encounter as PitchScreen
	if enc == null:
		_check(false, "no pitch above the summit")
		return
	_check(enc.header_kicker.begins_with("ABOVE THE SUMMIT"), "the pitch says it's above the summit: %s" % enc.header_kicker)
	enc.runner.grip = 1
	enc.runner.fingertips_ready = false
	enc.runner.brace = 0
	_press(KEY_SPACE)
	frames = 0
	while not done[0] and frames < 6000:
		frames += 1
		if enc.is_section_over():
			_press(KEY_ENTER)
		await process_frame
	_check(done[0], "the climb above ends after the fall")
	_check(e.above_fell and e.status == ExpeditionState.Status.WON, "a fall above the summit keeps the summit")


# ---- Helpers -------------------------------------------------------------------

func _hand_index(enc: PitchScreen, f: Callable) -> int:
	for i in enc.runner.hand.size():
		if f.call(enc.runner.hand[i]) and enc.runner.can_play(i):
			return i
	return -1


func _play_by_key(enc: PitchScreen, i: int) -> void:
	if i < 0:
		_check(false, "no card to play")
		return
	_press(KEY_1 + i)
	_press(KEY_1 + i)
	await _wait_idle(enc)


func _wait_idle(enc: PitchScreen) -> void:
	await _frames(2)
	var n := 0
	while enc.busy and n < 2000:
		n += 1
		await process_frame
	await _frames(2)


func _auto(enc: PitchScreen) -> void:
	enc.auto_play = true
	enc._bot = PitchBot.new(PitchBot.Style.SKILLED, enc.pitch.seed)
	enc._autoplay.call_deferred()


func _first_node_of(kind: MapNode.Kind) -> MapNode:
	for n in game.expedition.map.nodes:
		if n.kind == kind:
			return n
	return null


func _start_game(seed: int) -> void:
	game = load(EXPEDITION_SCENE).instantiate()
	root.add_child(game)
	await _frames(2)
	game.new_expedition(seed)
	await _frames(2)


func _stop_game() -> void:
	game.queue_free()
	await _frames(3)


func _enter_first_climb() -> void:
	for n in game.expedition.reachable():
		if n.is_climb():
			game.map_screen.select(n.id)
			game.map_screen.handle_key(KEY_ENTER)
			break
	var frames := 0
	while game.encounter == null and frames < 600:
		await process_frame
		if not game.loading.is_busy():
			frames += 1
	var t := Time.get_ticks_msec()
	while game.loading.is_busy() and Time.get_ticks_msec() - t < 15000:
		await process_frame


## Waits for the map, taking the first pick on any reward pick on the way.
func _back_on_map(take: bool) -> void:
	var frames := 0
	while frames < MAX_FRAMES:
		frames += 1
		await process_frame
		if game.pick_screen.is_open():
			_press(KEY_1 if take else KEY_S)
			await _frames(2)
			continue
		var enc := game.encounter as PitchScreen
		if enc != null and enc.is_section_over():
			_press(KEY_ENTER)
			await _frames(2)
			continue
		if game.encounter == null and game.map_screen.is_inside_tree() and (game.map_screen.accepting_input or game.map_screen.end_panel.visible) and not game.loading.is_busy():
			return
	_check(false, "stuck: did not get back to the map")


func _press(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = true
	root.push_input(ev)
	var up := ev.duplicate()
	up.pressed = false
	root.push_input(up)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append("%s: %s" % [_scenario, message])
