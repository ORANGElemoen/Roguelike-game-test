extends SceneTree
## Flow tests: play the real game scenes headless with key presses, the way
## a person would, and check the screens hand over to each other properly
## (map → climb → reward → map, the deck editor, the end of an expedition).
##
##   godot --headless --script res://tests/run_flow_tests.gd
##
## Exit code 0 = all passed. Slower than tests/run_tests.gd (whole scenes,
## animations sped up), so it is a separate runner.

const EXPEDITION_SCENE := "res://scenes/main/expedition.tscn"
## Frames before a scenario counts as stuck.
const MAX_FRAMES := 20000

var game: ExpeditionGame
var failures: PackedStringArray = []
var _scenario: String = ""
var _total := 0


func _initialize() -> void:
	# These suites cover the v0.2 climb screen, kept behind this switch until
	# their scenarios are ported to the v0.3 pitch (tests/run_pitch_flow_tests.gd).
	ExpeditionGame.use_pitch = false
	_run.call_deferred()


func _run() -> void:
	for name in [
		"enter_and_d_wait_for_the_end_of_the_last_move",
		"keys_play_a_whole_expedition",
		"a_fall_ends_the_run_and_enter_starts_a_new_one",
		"n_needs_a_second_press_mid_expedition",
		"deck_editor_opens_and_closes_on_map_and_reward",
		"reachable_points_are_never_hidden_under_panels",
		"section_complete_opens_rewards_and_next_returns_to_map",
		"a_fall_has_a_next_button_to_the_end_screen",
		"the_first_fall_hangs_on_by_the_fingertips",
		"trader_sells_and_next_returns_to_map",
		"lighten_your_pack_by_key_at_the_trader",
		"sharpen_a_card_by_key_at_the_trader",
		"the_act_panel_names_the_major_challenge",
		"an_event_offers_choices_and_next_returns_to_map",
		"continuing_into_a_fall_asks_for_a_second_press",
		"the_last_moves_words_fade_when_a_pause_opens",
		"speed_carries_over_and_f_skips_to_the_next_choice",
		"enter_on_the_map_with_nothing_picked_picks_a_point",
		"a_duplicate_reward_asks_merge_or_keep_both",
		"a_duplicate_at_the_trader_can_merge",
		"every_act_gets_its_effects_and_graphics_rebuilds_them",
		"every_climb_hangs_high_on_the_mountain",
		"every_prop_stands_on_the_ground",
	]:
		_total += 1
		_scenario = name
		var before := failures.size()
		await _start_game(7)
		await call(name)
		await _stop_game()
		if failures.size() == before:
			print("  PASS  flow::%s" % name)
	for f in failures:
		printerr("  FAIL  flow::%s" % f)
	var failed := 0
	var seen := {}
	for f in failures:
		seen[f.get_slice(":", 0)] = true
	failed = seen.size()
	print("\n%d flow tests, %d failed" % [_total, failed])
	quit(1 if failed > 0 else 0)


# ---- Scenarios ---------------------------------------------------------------------

## The simulation finishes a section the moment its last move starts. Enter,
## D and reordering must still wait until that move and the finish have
## played, or the climb skips its own ending.
func enter_and_d_wait_for_the_end_of_the_last_move() -> void:
	await _enter_first_climb()
	var enc = game.encounter
	_check(enc != null, "the climb opened")
	if enc == null:
		return
	enc.presenter.playback_speed = 4.0
	var tried := false
	var frames := 0
	while game.encounter != null and frames < MAX_FRAMES:
		await process_frame
		frames += 1
		if enc.hud.window_open():
			enc.handle_key(KEY_ENTER)
			continue
		if not tried and enc.runner.is_finished() and not enc.is_section_over():
			tried = true
			enc.handle_key(KEY_D)
			_check(not enc._editor.is_open(), "D during the last move should not open the deck")
			if enc._editor.is_open():
				enc._editor.close()
			enc.handle_key(KEY_1)
			_check(enc._selected_card == -1, "the build stays locked during the last move")
			enc.handle_key(KEY_ENTER)
			_check(not enc._left, "Enter during the last move should not leave the climb")
		if enc.is_section_over():
			_check(enc.hud.result_panel.visible, "the result shows when the section is over")
			enc.handle_key(KEY_ENTER)
			break
	_check(tried, "saw the last move playing")
	await _frames(2)
	_check(game.reward_screen.is_open() or game.expedition.status != ExpeditionState.Status.CLIMBING, "Enter after the ending moves on")


## Map, windows, rewards and the end, all by keyboard.
func keys_play_a_whole_expedition() -> void:
	var guard := 0
	while game.expedition.status == ExpeditionState.Status.CLIMBING and guard < 60:
		guard += 1
		var climbed := game.expedition.visited.size()
		game.map_screen.handle_key(KEY_RIGHT)
		_check(game.map_screen._selected >= 0, "← → select a route point")
		game.map_screen.handle_key(KEY_ENTER)
		await _play_until_back_on_map(true)
		if failures.size() > 0 and failures[failures.size() - 1].begins_with(_scenario):
			return
		# Fingertips on a major challenge puts the climber back below it.
		_check(game.expedition.visited.size() == climbed + 1 or game.expedition.fingertips_just_now, "one route point per Enter")
	_check(game.expedition.status != ExpeditionState.Status.CLIMBING, "the expedition ended (summit or fall)")
	_check(game.map_screen.end_panel.visible, "the end panel shows")
	_check(game.map_screen.is_inside_tree(), "the map is back")


## A fall shows the end panel; Enter starts a new mountain with the starter deck.
func a_fall_ends_the_run_and_enter_starts_a_new_one() -> void:
	game.expedition.fingertips_used = true  # Fingertips spent: this fall ends it
	game.expedition.grip = 1
	game.expedition.stamina = 1
	var pool := CardPool.load_all()
	game.expedition.deck.add_card(pool.get_card(&"dyno"))
	var old_seed := game.expedition.seed
	await _enter_first_climb()
	await _play_until_back_on_map(false)
	_check(game.expedition.status == ExpeditionState.Status.LOST, "1 Grip should fall")
	_check(game.map_screen.end_panel.visible, "the end panel shows after a fall")
	_check(not game.reward_screen.is_open(), "no reward after a fall")
	game.map_screen.handle_key(KEY_ENTER)
	await _frames(2)
	_check(game.expedition.status == ExpeditionState.Status.CLIMBING, "Enter starts a new expedition")
	_check(game.expedition.seed != old_seed or game.expedition.current_id == -1, "a new mountain")
	_check(not game.expedition.deck.owns(pool.get_card(&"dyno")), "the new expedition starts from the starter deck")
	_check(not game.map_screen.end_panel.visible, "the end panel hides")


## One N press mid-expedition only warns; a second one starts again.
func n_needs_a_second_press_mid_expedition() -> void:
	# Before the first move one press is enough.
	var first_map := game.expedition
	game.map_screen.handle_key(KEY_N)
	await _frames(1)
	_check(game.expedition != first_map, "N at base camp starts a new mountain at once")
	await _enter_first_climb()
	await _play_until_back_on_map(true)
	if game.expedition.status != ExpeditionState.Status.CLIMBING:
		return
	var e := game.expedition
	game.map_screen.handle_key(KEY_N)
	await _frames(1)
	_check(game.expedition == e, "one N mid-expedition keeps the run")
	game.map_screen.handle_key(KEY_N)
	await _frames(1)
	_check(game.expedition != e, "a second N starts a new one")


## D on the map and on the reward screen opens the deck; D closes it and
## the screen underneath takes keys again.
func deck_editor_opens_and_closes_on_map_and_reward() -> void:
	game.map_screen.handle_key(KEY_D)
	_check(game.deck_editor.is_open(), "D on the map opens the deck")
	_check(not game.map_screen.accepting_input, "the map ignores keys under the deck")
	game.deck_editor.close()
	_check(game.map_screen.accepting_input, "the map takes keys again")
	await _enter_first_climb()
	var enc = game.encounter
	enc.presenter.playback_speed = 20.0
	var frames := 0
	while frames < MAX_FRAMES and not game.reward_screen.is_open() and game.encounter != null:
		await process_frame
		frames += 1
		if enc.hud.window_open():
			_play_safe(enc)
		elif enc.is_section_over():
			enc.handle_key(KEY_ENTER)
	if not game.reward_screen.is_open():
		return  # fell on this mountain: nothing more to check here
	_press(KEY_D)
	_check(game.deck_editor.is_open(), "D on the reward screen opens the deck")
	_press(KEY_D)
	_check(not game.deck_editor.is_open(), "D closes it")
	_check(game.reward_screen.is_open(), "the reward screen is still waiting")
	_press(KEY_1)
	_press(KEY_ENTER)
	await _frames(1)
	if game.reward_screen.choice_open():
		_press(KEY_1)  # a card you already have: merge
	await _frames(3)
	_check(not game.reward_screen.is_open(), "1 then Enter takes the reward")
	await _until(func() -> bool: return game.map_screen.is_inside_tree() and game.map_screen.accepting_input, 600)
	_check(game.map_screen.is_inside_tree() and game.map_screen.accepting_input, "back on the map, taking keys")


## A reward card you already have opens the merge-or-keep-both choice. Esc
## goes back to the rewards; 1 merges it into the "+" card in its place.
func a_duplicate_reward_asks_merge_or_keep_both() -> void:
	await _enter_first_climb()
	var enc = game.encounter
	if enc == null:
		_check(false, "the climb opened")
		return
	enc.presenter.playback_speed = 20.0
	await _until(func() -> bool:
		if game.encounter != null and enc.hud.window_open():
			_play_safe(enc)
		return game.reward_screen.is_open() or game.encounter == null, MAX_FRAMES)
	var rs := game.reward_screen
	_check(rs.is_open(), "the rewards opened")
	if not rs.is_open():
		return
	var deck := game.expedition.deck
	var tech := deck.build[0]
	var offer := RewardOffer.new()
	offer.cards = [tech, rs.offer.cards[1], rs.offer.cards[2]]
	offer.supplies = 20
	rs.show_offer(offer)
	await _frames(2)
	_check(rs._notes[0].text.contains("merge into %s+" % tech.display_name), "the note says it can merge: %s" % rs._notes[0].text)
	_press(KEY_1)
	_press(KEY_1)
	await _frames(1)
	_check(rs.choice_open(), "taking a card you have asks: merge or keep both")
	_press(KEY_ESCAPE)
	await _frames(1)
	_check(not rs.choice_open() and rs.is_open(), "Esc goes back to the rewards")
	_press(KEY_ENTER)
	await _frames(1)
	_check(rs.choice_open(), "Enter asks again")
	_press(KEY_1)
	await _until(func() -> bool: return not rs.is_open(), 300)
	_check(deck.build[0].is_plus and deck.build[0].display_name == tech.display_name + "+", "merged into the + card in the same place")
	_check(not deck.owns(tech), "the original merged away")


## Buying a card you already have at a trader: 2 keeps both, and the next
## one can merge.
func a_duplicate_at_the_trader_can_merge() -> void:
	var e := game.expedition
	var trader: MapNode = null
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.SHOP and n.act == 0:
			trader = n
			break
	if trader == null:
		_check(false, "this mountain has a trader")
		return
	e.current_id = trader.prev[0]
	e.deck.add_supplies(500)
	game.map_screen.refresh(false)
	game.map_screen.select(trader.id)
	game.map_screen.handle_key(KEY_ENTER)
	await _until(func() -> bool: return game.trader_screen.is_open(), 300)
	var ts := game.trader_screen
	var stock: TraderStock = ts.stock
	var owned_card := e.deck.actives[0]
	stock.cards[0] = owned_card
	stock.cards[1] = owned_card
	ts._build()
	await _frames(1)
	_press(KEY_1)
	_press(KEY_1)
	await _frames(1)
	_check(ts.choice_open(), "buying a card you have asks: merge or keep both")
	_press(KEY_2)
	await _frames(1)
	_check(stock.sold[0] and e.deck.family_of(owned_card).size() == 2, "2 keeps both")
	_press(KEY_2)
	_press(KEY_2)
	await _frames(1)
	_check(ts.choice_open(), "the next copy asks again")
	_press(KEY_1)
	await _frames(1)
	var plus := e.deck.family_of(owned_card).filter(func(c: CardDefinition) -> bool: return c.is_plus)
	_check(stock.sold[1] and plus.size() == 1 and e.deck.family_of(owned_card).size() == 2, "1 merges one of them into the + card")


## From every route point on several mountains, the points in reach must be
## on screen and not under a panel, so the mouse can reach them; and the
## mouse over a panel never picks a point hidden underneath it.
func reachable_points_are_never_hidden_under_panels() -> void:
	if DisplayServer.get_name() == "headless":
		print("  SKIP  flow::reachable_points_are_never_hidden_under_panels (needs a window: run under xvfb-run with --resolution)")
		return
	var ms := game.map_screen
	var size := ms._root.size
	var hidden := 0
	var checked := 0
	var examples: PackedStringArray = []
	for seed in [1, 2, 3, 7, 11, 19]:
		game.new_expedition(seed)
		await _frames(1)
		var e := game.expedition
		for n in [null] + e.map.nodes:
			e.current_id = -1 if n == null else n.id
			ms.refresh(false)
			ms.view.focus_on_current(false)
			await _frames(1)
			for r in e.reachable():
				var p := ms.view.screen_pos(r.id)
				checked += 1
				var on_screen := Rect2(Vector2.ZERO, size).grow(-8).has_point(p)
				if not on_screen or ms.markers.is_blocked(p):
					hidden += 1
					if examples.size() < 60:
						examples.append("s%d from %s to %d(r%d a%d) %s" % [seed, "base" if n == null else str(n.id), r.id, r.row, r.act, str(p.round())])
	_check(checked > 100, "checked enough points (%d)" % checked)
	_check(hidden == 0, "%d of %d points in reach are off screen or under a panel: %s" % [hidden, checked, ", ".join(examples)])
	var panel := ms.node_panel.get_global_rect()
	_check(ms.markers.pick(panel.get_center()) == -2, "the mouse over the route panel picks no point")


## Orange's playtest (21 Dec): after a section the rewards must pop up by
## themselves, and a Next button (mouse or Enter) must take you back to the
## map. No key is pressed after the climb here until the reward is open.
func section_complete_opens_rewards_and_next_returns_to_map() -> void:
	await _enter_first_climb()
	var enc = game.encounter
	_check(enc != null, "the climb opened")
	if enc == null:
		return
	enc.presenter.playback_speed = 20.0
	var frames := 0
	var saw_target := false
	while frames < MAX_FRAMES and not game.reward_screen.is_open() and game.encounter != null:
		await process_frame
		frames += 1
		saw_target = saw_target or enc.hud.top.target > 0
		if enc.hud.window_open():
			_play_safe(enc)
	_check(saw_target, "the climb shows the section's points target")
	_check(game.expedition.status == ExpeditionState.Status.CLIMBING, "the first climb on this mountain is completed from full Grip")
	_check(game.reward_screen.is_open(), "the rewards opened by themselves after the section")
	var res: EncounterResult = game.reward_screen._result
	_check(res != null and res.target_points > 0, "the reward knows the section's target")
	# Next with nothing picked keeps the screen and asks for a pick.
	game.reward_screen._confirm.pressed.emit()
	await _frames(2)
	_check(game.reward_screen.is_open(), "Next with nothing picked waits for a pick")
	game.reward_screen._click(0)
	var card: CardDefinition = game.reward_screen.offer.cards[0]
	game.reward_screen._confirm.pressed.emit()
	await _frames(1)
	if game.reward_screen.choice_open():
		_press(KEY_2)  # a card you already have: keep both
	await _until(func() -> bool: return game.map_screen.is_inside_tree() and game.map_screen.accepting_input, 600)
	_check(not game.reward_screen.is_open(), "Next took the reward")
	_check(game.expedition.deck.owns(card), "the picked card joined the deck")
	_check(game.map_screen.is_inside_tree() and game.map_screen.accepting_input, "Next went back to the map, ready for the next climb")


## A fall shows the result with a plaque that goes on to the end screen.
func a_fall_has_a_next_button_to_the_end_screen() -> void:
	game.expedition.fingertips_used = true  # Fingertips spent: this fall ends it
	game.expedition.grip = 1
	game.expedition.stamina = 1
	await _enter_first_climb()
	var enc = game.encounter
	if enc == null:
		_check(false, "the climb opened")
		return
	enc.presenter.playback_speed = 20.0
	var frames := 0
	while frames < MAX_FRAMES and not enc.is_section_over():
		await process_frame
		frames += 1
		if enc.hud.window_open():
			enc.handle_key(KEY_ENTER)
	_check(enc.hud.next_button.visible, "the result panel has a Next plaque")
	enc.hud.next_button.pressed.emit()
	await _until(func() -> bool: return game.map_screen.is_inside_tree(), 600)
	_check(game.map_screen.end_panel.visible, "the plaque leads to the end screen")


## Stage 4: the first fall of a run hangs on. The result plaque says HANG
## ON, and the run goes on from the map with Fingertips' Grip.
func the_first_fall_hangs_on_by_the_fingertips() -> void:
	game.expedition.grip = 1
	game.expedition.stamina = 1
	await _enter_first_climb()
	var enc = game.encounter
	if enc == null:
		_check(false, "the climb opened")
		return
	enc.presenter.playback_speed = 20.0
	var frames := 0
	while frames < MAX_FRAMES and not enc.is_section_over():
		await process_frame
		frames += 1
		if enc.hud.window_open():
			enc.handle_key(KEY_ENTER)
	_check(not enc.runner.result.completed, "1 Grip falls")
	_check("HANG ON" in str(enc.hud.next_button.get("text")), "the plaque says HANG ON")
	enc.hud.next_button.pressed.emit()
	await _until(func() -> bool: return game.map_screen.is_inside_tree(), 600)
	_check(game.expedition.status == ExpeditionState.Status.CLIMBING, "the run goes on")
	_check(game.expedition.grip == ExpeditionState.FINGERTIPS_GRIP, "with Fingertips' Grip")
	_check(not game.map_screen.end_panel.visible, "no end screen")
	_check(not game.reward_screen.is_open(), "no reward for the fall")


## A trader on the map: buy a card with Supplies, then Next goes back.
func trader_sells_and_next_returns_to_map() -> void:
	var e := game.expedition
	var trader: MapNode = null
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.SHOP and not n.prev.is_empty():
			trader = n
			break
	_check(trader != null, "this mountain has a trader")
	if trader == null:
		return
	e.current_id = trader.prev[0]
	e.deck.add_supplies(300)
	game.map_screen.refresh(false)
	game.map_screen.select(trader.id)
	game.map_screen.handle_key(KEY_ENTER)
	await _until(func() -> bool: return game.trader_screen.is_open(), 300)
	_check(game.trader_screen.is_open(), "the trader's stall opens")
	_check(not game.map_screen.accepting_input, "the map waits under the stall")
	var stock: TraderStock = game.trader_screen.stock
	_press(KEY_1)
	_press(KEY_1)
	await _frames(1)
	if game.trader_screen.choice_open():
		_press(KEY_2)  # a card you already have: keep both
		await _frames(1)
	_check(stock.sold[0], "1 twice buys the first card")
	_check(e.deck.owns(stock.cards[0]), "the bought card is in the deck")
	_check(e.deck.supplies == 300 - stock.price_at(0), "the price was paid")
	_check(stock.cards.size() == 6, "six cards on the stall")
	_press(KEY_ENTER)
	await _until(func() -> bool: return game.map_screen.accepting_input, 300)
	_check(not game.trader_screen.is_open(), "Enter (Next) leaves the stall")
	_check(game.map_screen.accepting_input, "back on the map")
	_check(e.current_id == trader.id, "the climber is at the trader")


## Lighten your pack by key: R opens the picker over the stall (the stall's
## own key hint hides so the two hints don't print over each other), → and
## Enter remove a card, Esc in the picker goes back without pausing.
## Regression (24 Dec 2026 playtest): the stall's hint showed through under
## the picker's hint.
func lighten_your_pack_by_key_at_the_trader() -> void:
	var e := game.expedition
	var trader: MapNode = null
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.SHOP and not n.prev.is_empty():
			trader = n
			break
	if trader == null:
		_check(false, "this mountain has a trader")
		return
	e.current_id = trader.prev[0]
	e.deck.add_supplies(300)
	game.map_screen.refresh(false)
	game.map_screen.select(trader.id)
	game.map_screen.handle_key(KEY_ENTER)
	await _until(func() -> bool: return game.trader_screen.is_open(), 300)
	var ts := game.trader_screen
	_press(KEY_R)
	await _frames(2)
	_check(ts.pack_open(), "R opens Lighten your pack")
	_check(not ts._hint.visible, "the stall's key hint hides under the picker")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not ts.pack_open(), "Esc closes the picker")
	_check(ts.is_open(), "and stays at the stall")
	_check(ts._hint.visible, "the stall's hint is back")
	_check(e.deck.supplies == 300, "backing out costs nothing")
	_press(KEY_R)
	await _frames(2)
	var first: CardDefinition = PackPicker.cards_of(e.deck)[0]
	_press(KEY_RIGHT)
	await _frames(1)
	_press(KEY_ENTER)
	await _frames(2)
	_check(not ts.pack_open(), "Enter removes the focused card and closes the picker")
	_check(not e.deck.owns(first), "the card is gone: %s" % first.display_name)
	_check(e.deck.supplies == 300 - 50, "Prue's price was paid: %d" % e.deck.supplies)
	_check(ts._hint.visible, "the stall's hint is back after removing")
	_press(KEY_ENTER)
	await _until(func() -> bool: return game.map_screen.accepting_input, 300)
	_check(not ts.is_open(), "Enter (Next) leaves the stall")


## Sharpen a card by key: S opens the picker in sharpen mode, a "+" card
## can't be taken, → and Enter sharpen the first plain card for 60
## Supplies, and a second S at the same stall is refused.
func sharpen_a_card_by_key_at_the_trader() -> void:
	var e := game.expedition
	var trader: MapNode = null
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.SHOP and not n.prev.is_empty():
			trader = n
			break
	if trader == null:
		_check(false, "this mountain has a trader")
		return
	e.current_id = trader.prev[0]
	e.deck.add_supplies(300)
	game.map_screen.refresh(false)
	game.map_screen.select(trader.id)
	game.map_screen.handle_key(KEY_ENTER)
	await _until(func() -> bool: return game.trader_screen.is_open(), 300)
	var ts := game.trader_screen
	_check(ts._hint.text.contains("sharpen a card"), "the stall's hint names sharpening: %s" % ts._hint.text)
	_press(KEY_S)
	await _frames(2)
	_check(ts.pack_open(), "S opens Sharpen a card")
	_check(ts.pack_picker().mode == PackPicker.Mode.SHARPEN, "in sharpen mode")
	_press(KEY_ESCAPE)
	await _frames(2)
	_check(not ts.pack_open() and ts.is_open(), "Esc goes back to the stall")
	_check(e.deck.supplies == 300, "backing out costs nothing")
	var first: CardDefinition = PackPicker.cards_of(e.deck)[0]
	var up := CardUpgrades.upgraded(first)
	_press(KEY_S)
	await _frames(2)
	_press(KEY_RIGHT)
	await _frames(1)
	_press(KEY_ENTER)
	await _frames(2)
	_check(not ts.pack_open(), "Enter sharpens the focused card and closes the picker")
	_check(e.deck.owns(up) and not e.deck.owns(first), "%s became %s" % [first.display_name, up.display_name])
	_check(e.deck.supplies == 300 - TraderStock.SHARPEN_PRICE, "Prue's price was paid: %d" % e.deck.supplies)
	_press(KEY_S)
	await _frames(2)
	_check(not ts.pack_open(), "one sharpening a visit")
	_check(ts._status.text == "Prue sharpens one card a visit.", "and the stall says why: %s" % ts._status.text)
	_press(KEY_ENTER)
	await _until(func() -> bool: return game.map_screen.accepting_input, 300)
	_check(not ts.is_open(), "Enter (Next) leaves the stall")


## The map's act panel names the act's major challenge and its rules from
## the act's first stop.
func the_act_panel_names_the_major_challenge() -> void:
	var act := game.expedition.map.act(game.expedition.current_act())
	var text := ""
	for r in game.map_screen.weather_panel.rows:
		text += "%s %s | " % [r[1], r[2]]
	_check(text.contains(act.crux_name.to_upper()), "the act panel names %s: %s" % [act.crux_name, text])
	for rule in act.crux_rules:
		_check(text.contains(rule.display_name), "and its rule %s" % rule.display_name)


## Regression (24 Dec 2026 playtest): the last move's floating words
## ("PERFECT +113") stayed up over the pause's banner. When a decision
## window opens after a move, every word already up fades out.
func the_last_moves_words_fade_when_a_pause_opens() -> void:
	await _enter_first_climb()
	var enc = game.encounter
	if enc == null:
		_check(false, "the climb opened")
		return
	enc.presenter.playback_speed = 4.0
	var saw_words := false
	for i in 6:
		# Continue past each pause until one opens after a move.
		await _until(func() -> bool: return enc.hud.window_open() or enc.is_section_over(), 3000)
		if not enc.hud.window_open():
			break
		if enc.runner.has_started_climbing():
			for c in enc.hud.feedback.get_children():
				if c is Label and not c.is_queued_for_deletion():
					saw_words = true
					_check(c.has_meta(&"fading"), "\"%s\" fades as the pause opens" % c.text)
			break
		enc.handle_key(KEY_ENTER)
		enc.handle_key(KEY_ENTER)
		await _frames(2)
	_check(saw_words, "a pause opened while the last move's words were up")


## A map event: the screen opens, 1 picks and 1 again takes the choice,
## Esc clears a pick, Enter (Next) goes back to the map.
func an_event_offers_choices_and_next_returns_to_map() -> void:
	var e := game.expedition
	var ev_node: MapNode = null
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.EVENT and not n.prev.is_empty():
			ev_node = n
			break
	_check(ev_node != null, "this mountain has an event")
	if ev_node == null:
		return
	e.current_id = ev_node.prev[0]
	e.deck.add_supplies(100)
	game.map_screen.refresh(false)
	game.map_screen.select(ev_node.id)
	_check(game.map_screen.go_button.text == "GO AND SEE", "the map's plaque says Go and see")
	game.map_screen.handle_key(KEY_ENTER)
	await _until(func() -> bool: return game.event_screen.is_open(), 300)
	var es := game.event_screen
	_check(es.is_open(), "the event screen opens")
	_check(not game.map_screen.accepting_input, "the map waits under the event")
	_check(es.visit.event != null and es.visit.event.id == ev_node.event_id, "it shows the point's event")
	_press(KEY_1)
	await _frames(1)
	_check(es.selected_index() == 0, "1 picks the first choice")
	_press(KEY_ESCAPE)
	await _frames(1)
	_check(es.selected_index() == -1, "Esc clears the pick")
	_press(KEY_ENTER)
	await _frames(1)
	_check(es.is_open() and not es.is_done(), "Enter with nothing picked does nothing")
	var grip := e.grip
	var stamina := e.stamina
	var supplies := e.deck.supplies
	_press(KEY_1)
	_press(KEY_1)
	await _frames(1)
	_check(es.is_done(), "1 twice takes the first choice")
	_check(es.visit.chosen == 0, "the first choice was taken")
	var changed := e.grip != grip or e.stamina != stamina or e.deck.supplies != supplies or e.score > 0 or not es.visit.changes.is_empty()
	_check(changed, "the choice did something")
	_press(KEY_2)
	await _frames(1)
	_check(es.visit.chosen == 0, "no second choice after the first")
	# The feel pass (27 Dec 2026): the picked row stays a beat, then the
	# result shows with one line per change and Next.
	_check(es._rows[0].visible, "the taken choice stays on screen a beat")
	await _until(func() -> bool: return not es._rows[0].visible, 120)
	_check(not es._rows[0].visible and es._result.visible, "then the result replaces the choices")
	_check(es._lines.size() == maxi(es.visit.changes.size(), 1), "one line per change (%d lines, %d changes)" % [es._lines.size(), es.visit.changes.size()])
	_check(es._next.visible, "Next shows with the result")
	_press(KEY_ENTER)
	await _until(func() -> bool: return game.map_screen.accepting_input, 300)
	_check(not es.is_open(), "Enter (Next) leaves the event")
	_check(es.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the closing event lets clicks through to the map")
	_check(e.current_id == ev_node.id, "the climber is at the event")
	_check(e.events_seen == 1, "the event is counted")


## Quality of life: Continue when it falls on the very next move (and a
## card or the safer route wouldn't) needs a second press.
func continuing_into_a_fall_asks_for_a_second_press() -> void:
	await _enter_first_climb()
	var enc = game.encounter
	if enc == null:
		_check(false, "the climb opened")
		return
	enc.presenter.playback_speed = 20.0
	var frames := 0
	while frames < MAX_FRAMES and game.encounter != null:
		await process_frame
		frames += 1
		if enc.hud.window_open():
			if enc.runner.window != null and enc.runner.window.kind == DecisionWindow.Kind.HAZARD:
				break
			enc.handle_key(KEY_ENTER)
	_check(enc.hud.window_open(), "reached a hazard window")
	if not enc.hud.window_open():
		return
	# Find a Grip where only the hazard would make the next move a fall.
	var found := false
	for g in range(1, 60):
		enc.runner.state.grip = g
		enc.hud.refresh_window()
		if enc.hud.decision.continue_falls():
			found = true
			break
	_check(found, "some Grip makes continuing a fall that a choice avoids")
	if not found:
		return
	var at: int = enc.runner.next_beat_index
	enc.handle_key(KEY_ENTER)
	await _frames(2)
	_check(enc.hud.window_open() and enc.runner.next_beat_index == at, "the first Enter only warns")
	enc.handle_key(KEY_ENTER)
	await _frames(2)
	_check(not enc.hud.window_open() or enc.runner.next_beat_index > at, "the second Enter continues")


## Quality of life: Space's speed carries to the next section; F plays fast
## until the next choice, then the chosen speed is back.
func speed_carries_over_and_f_skips_to_the_next_choice() -> void:
	var climbing := load("res://scripts/presentation/climbing_encounter.gd")
	climbing.remembered_speed_index = 0
	await _enter_first_climb()
	var enc = game.encounter
	if enc == null:
		_check(false, "the climb opened")
		return
	enc.handle_key(KEY_SPACE)
	_check(is_equal_approx(enc.presenter.playback_speed, 2.0), "Space sets x2")
	enc.handle_key(KEY_ENTER)  # leave the first window
	await _frames(2)
	enc.handle_key(KEY_F)
	_check(is_equal_approx(enc.presenter.playback_speed, enc.SKIP_SPEED), "F plays fast")
	var frames := 0
	while frames < MAX_FRAMES and not enc.hud.window_open() and not enc.is_section_over():
		await process_frame
		frames += 1
	_check(is_equal_approx(enc.presenter.playback_speed, 2.0), "back to x2 at the next choice")
	# A new climb starts at the remembered speed.
	var again = load(enc.scene_file_path).instantiate()
	again.route = enc.route
	again.expedition_mode = true
	again.auto_play = false
	root.add_child(again)
	await _frames(2)
	_check(is_equal_approx(again.presenter.playback_speed, 2.0), "the next section keeps x2")
	again.queue_free()
	climbing.remembered_speed_index = 0


## Quality of life: Enter on the map with nothing picked picks a point in
## reach (a second Enter goes).
func enter_on_the_map_with_nothing_picked_picks_a_point() -> void:
	game.map_screen.select(-2)
	game.map_screen.handle_key(KEY_ENTER)
	_check(game.expedition.can_enter(game.map_screen._selected), "Enter picked a point in reach")
	_check(game.encounter == null and game.expedition.current_id == -1, "and didn't go yet")


# ---- Helpers ---------------------------------------------------------------------------

## Effects pass: each act's climb gets carved rock, weather and lights, and
## changing the Graphics setting mid-climb rebuilds the weather at once.
func every_act_gets_its_effects_and_graphics_rebuilds_them() -> void:
	var keep_path := GameSettings.path
	GameSettings.path = "user://test_flow_effects_settings.cfg"
	GameSettings.set_graphics(GraphicsQuality.Level.HIGH)
	for act in 3:
		var node: MapNode = null
		for n in game.expedition.map.nodes:
			if n.act == act and n.kind == MapNode.Kind.CLIMB and not n.is_set_piece and n.route != null:
				node = n
				break
		_check(node != null, "act %d has a generated climb" % (act + 1))
		if node == null:
			continue
		var enc: Node = load("res://scenes/climbing/climbing_encounter.tscn").instantiate()
		enc.route = node.route
		enc.deck = game.expedition.deck
		enc.expedition_mode = true
		enc.standalone_rewards = false
		enc.start_state = game.expedition.make_run_state()
		enc.act = game.config.acts[act]
		root.add_child(enc)
		await _frames(3)
		var rig: EffectsRig = enc.get_node_or_null("Effects")
		_check(rig != null, "act %d: the Effects node is there" % (act + 1))
		if rig == null:
			enc.queue_free()
			await _frames(2)
			continue
		var rock := 0
		for m in rig.surface_materials:
			if m.shader == SurfaceFX.ROCK_SHADER:
				rock += 1
		_check(rock >= 2, "act %d: rock and cover use the carved rock shader" % (act + 1))
		_check(rig.lantern_lights.size() >= 1, "act %d: at least the foot-of-route lantern" % (act + 1))
		_check(rig.headlamp != null, "act %d: the climber's headlamp is lit" % (act + 1))
		var cam: Node = enc.get_node("Camera")
		var snowy: bool = game.config.acts[act].snowfall > 0.0
		_check((cam.get_node_or_null("Snowfall") != null) == snowy, "act %d: snow only on the snowy acts" % (act + 1))
		_check(cam.get_node_or_null("WindStreaks") != null, "act %d: wind streaks are ready" % (act + 1))
		var env: Environment = enc.get_node("WorldEnvironment").environment
		_check(env.ssao_enabled and env.volumetric_fog_enabled, "act %d: High has SSAO and volumetric haze" % (act + 1))
		rig.gust()
		await _frames(2)
		_check(rig.gusting() and rig.streaks.emitting, "act %d: a gust sends streaks" % (act + 1))
		if snowy:
			var before: int = (cam.get_node("Snowfall") as GPUParticles3D).amount
			GameSettings.set_graphics(GraphicsQuality.Level.LOW)
			await _frames(2)
			var flakes: GPUParticles3D = cam.get_node_or_null("Snowfall")
			_check(flakes != null and flakes.amount < before, "Low graphics: fewer snowflakes, rebuilt live")
			env = enc.get_node("WorldEnvironment").environment
			_check(not env.ssao_enabled and not env.volumetric_fog_enabled, "Low graphics: no SSAO or volumetric haze")
			GameSettings.set_graphics(GraphicsQuality.Level.HIGH)
			await _frames(2)
		enc.queue_free()
		await _frames(3)
	GameSettings.reset_to_defaults()
	GameSettings.path = keep_path


## Mountain scale pass (22 Dec 2026): no climb stands on flat ground. The
## face carries on far below the start ledge into the haze, the clouds lie
## well below, the foot lantern and camp stand on the start ledge, nothing
## scattered floats over the drop, and the camera looks down the face.
func every_climb_hangs_high_on_the_mountain() -> void:
	# Acts I to III, the Broken Ridge, then the summit (the last major challenge).
	for act in 5:
		var enc: Node = load("res://scenes/climbing/climbing_encounter.tscn").instantiate()
		var label: String = ["act 1", "act 2", "act 3", "Broken Ridge", "summit"][act]
		if act != 3:
			var node: MapNode = null
			if act == 4:
				node = game.expedition.map.summit()
			else:
				for n in game.expedition.map.nodes:
					if n.act == act and n.kind == MapNode.Kind.CLIMB and not n.is_set_piece and n.route != null:
						node = n
						break
			enc.route = node.route
			enc.deck = game.expedition.deck
			enc.expedition_mode = true
			enc.standalone_rewards = false
			enc.start_state = game.expedition.make_run_state()
			enc.act = game.config.acts[node.act]
			enc.summit_climb = act == 4
		root.add_child(enc)
		await _frames(3)
		var backdrop: Node3D = enc.get_node_or_null("Terrain/Scenery/MountainBackdrop")
		_check(backdrop != null, "%s: the mountain backdrop is built" % label)
		if backdrop == null:
			enc.queue_free()
			await _frames(2)
			continue
		var start: Vector3 = (enc.get_node("ClimbPath") as Path3D).curve.get_point_position(0)
		var cloud: Node3D = backdrop.get_node("CloudSea0")
		_check(cloud.global_position.y < start.y - 40.0, "%s: the clouds lie far below the start" % label)
		var lowest := INF
		for c in backdrop.get_children():
			var n3 := c as Node3D
			if n3 and n3.scene_file_path.contains("cliff_face"):
				lowest = minf(lowest, n3.global_position.y)
		_check(lowest < start.y - 25.0, "%s: the face carries on far below the climb (lowest tile %.1f)" % [label, lowest])
		var flat: Node3D = enc.get_node_or_null("Terrain/Ground")
		_check(flat == null or not flat.visible, "%s: no flat ground" % label)
		var faces: PackedVector3Array = backdrop.get_meta(&"standing_faces")
		var rig: EffectsRig = enc.get_node("Effects")
		var foot: OmniLight3D = rig.lantern_lights[rig.lantern_lights.size() - 1]
		_check(absf(foot.global_position.y - start.y) < 0.8, "%s: the foot lantern stands on the start ledge" % label)
		var camp: Node3D = enc.get_node_or_null("Terrain/BaseCamp")
		if camp:
			for piece in camp.get_children():
				var p: Vector3 = (piece as Node3D).global_position
				_check(SceneryStage.on_ground(faces, p.x, p.z), "%s: camp piece %s is on the ledge" % [label, piece.name])
		var floating := 0
		for c in enc.get_node("Terrain/Scenery").get_children():
			var n3 := c as Node3D
			if n3 == null or n3.scene_file_path == "":
				continue
			var f := n3.scene_file_path
			if not (f.contains("pine") or f.contains("shrub") or f.contains("broadleaf") or f.contains("boulder") or f.contains("ice_shard")):
				continue
			var p := n3.global_position
			# The crest pines stand on the wall's top edge, not the shoulder.
			if absf(p.z) < 0.6 and absf(p.y - SceneryStage._crest_y(enc)) < 0.5:
				continue
			if not SceneryStage.on_ground(faces, p.x, p.z):
				floating += 1
		_check(floating == 0, "%s: nothing scattered floats over the drop (%d did)" % [label, floating])
		var cam: Camera3D = enc.get_node("Camera")
		var climber: Node3D = enc.get_node("ClimbPath/ClimberFollow")
		_check(cam.global_position.y > climber.global_position.y + 2.0, "%s: the camera looks down the face" % label)
		enc.queue_free()
		await _frames(3)


## Grounded props pass (22 Dec 2026): in a climb in each act and the
## Broken Ridge, every standing prop (tent, camp gear, lanterns, trees,
## shrubs, rocks, ferns) rests on the surface under it, with its footprint
## on the ground; the climber starts standing on the ledge; the tent stands
## in front of the wall. On the map, the base camp tent, the climber and
## the flags stand on the plain or on rock.
func every_prop_stands_on_the_ground() -> void:
	# Acts I to III, the Broken Ridge, then the summit (the last major challenge).
	for act in 5:
		var enc: Node = load("res://scenes/climbing/climbing_encounter.tscn").instantiate()
		var label: String = ["act 1", "act 2", "act 3", "Broken Ridge", "summit"][act]
		if act != 3:
			var node: MapNode = null
			if act == 4:
				node = game.expedition.map.summit()
			else:
				for n in game.expedition.map.nodes:
					if n.act == act and n.kind == MapNode.Kind.CLIMB and not n.is_set_piece and n.route != null:
						node = n
						break
			enc.route = node.route
			enc.deck = game.expedition.deck
			enc.expedition_mode = true
			enc.standalone_rewards = false
			enc.start_state = game.expedition.make_run_state()
			enc.act = game.config.acts[node.act]
			enc.summit_climb = act == 4
		root.add_child(enc)
		await _frames(3)
		var terrain: Node3D = enc.get_node("Terrain")
		var probe := Grounding.probe_for(terrain, true)
		var rows := Grounding.report(terrain, probe)
		_check(rows.size() > 20, "%s: the standing props are marked (%d)" % [label, rows.size()])
		for r in rows:
			var gap: float = r["gap"]
			_check(not is_nan(gap), "%s: %s is over the drop" % [label, r["name"]])
			if is_nan(gap):
				continue
			_check(gap <= Grounding.FLOAT_TOLERANCE, "%s: %s floats %.2f m above the ground" % [label, r["name"], gap])
			_check(gap >= -0.35, "%s: %s is sunk %.2f m into the ground" % [label, r["name"], -gap])
			_check(r["overhang"] <= 0.12, "%s: %s hangs %d%% off its ledge" % [label, r["name"], int(r["overhang"] * 100.0)])
		var start: Vector3 = (enc.get_node("ClimbPath") as Path3D).curve.get_point_position(0)
		var under := probe.height_at(start.x, start.z, start.y + 0.5)
		_check(not is_nan(under) and absf(under - start.y) < 0.15, "%s: the climber starts standing on the ledge (ground %.2f)" % [label, under])
		var tent: Node3D = null
		for c in terrain.get_node("BaseCamp").get_children():
			if (c as Node).scene_file_path.contains("camp_tent"):
				tent = c
		_check(tent != null, "%s: the base camp has its tent" % label)
		if tent:
			var box := GroundProbe.world_aabb(tent)
			var wall := Grounding.wall_front(terrain, box.position.x, box.end.x, box.position.y + 0.1, box.end.y)
			_check(box.position.z > wall, "%s: the tent stands in front of the wall (back %.2f, wall %.2f)" % [label, box.position.z, wall])
		_check_lore_props(enc, terrain, rows, label, act == 4, act == 2, act == 0 or act == 3)
		enc.queue_free()
		await _frames(3)
	# The route map: base camp, then a climb point in each later act.
	var view: MountainView = game.map_screen.view
	for act in 3:
		if act > 0:
			var e := game.expedition
			e.current_id = e.map.crux_ids[act - 1]
			if not e.visited.has(e.current_id):
				e.visited.append(e.current_id)
			game.map_screen.refresh(false)
			await _frames(2)
		var probe := GroundProbe.from_nodes([view], Grounding.marked_props(view))
		var rows := Grounding.report(view, probe)
		_check(rows.size() >= 2 + act, "map act %d: tent, climber and flags are marked (%d)" % [act + 1, rows.size()])
		for r in rows:
			var gap: float = r["gap"]
			_check(not is_nan(gap) and absf(gap) <= Grounding.FLOAT_TOLERANCE,
					"map act %d: %s stands on the ground (gap %s)" % [act + 1, r["name"], str(gap)])
		if act == 0:
			# The Sent-Down Inn at base camp, clear of the climber and the badge.
			var inn := view.inn()
			_check(inn != null and inn.scene_file_path.contains("sent_down_inn"), "map: the Sent-Down Inn stands at base camp")
			if inn:
				var ib := GroundProbe.world_aabb(inn)
				var cb := GroundProbe.world_aabb(view._climber)
				_check(not _flat_overlap(ib, cb), "map: the climber at base camp is clear of the inn")
				var rect := Rect2()
				for k in 8:
					var sp := view.camera.unproject_position(ib.get_endpoint(k))
					rect = Rect2(sp, Vector2.ZERO) if k == 0 else rect.expand(sp)
				_check(not rect.has_point(view.screen_pos(-1)), "map: the inn doesn't hide the base camp badge")


## Lore props (Blender model plan): the summit register at the top of the
## final climb, the Apex tents above the other Act III climbs. They stand
## on the ground (checked with every marked prop) and clip nothing.
func _check_lore_props(enc: Node, terrain: Node3D, rows: Array[Dictionary], label: String, summit: bool, apex: bool,
		gerald: bool) -> void:
	var path := (enc.get_node("ClimbPath") as Path3D).curve
	var top := path.get_point_position(path.point_count - 1)
	var start := path.get_point_position(0)
	var lore: Array[Node3D] = []
	for r in rows:
		var n: Node3D = r["node"]
		if n.name == "SummitRegister" or n.name == "Gerald" or String(n.name).begins_with("ApexTent"):
			lore.append(n)
	var geralds := lore.filter(func(n: Node3D) -> bool: return n.name == "Gerald")
	_check(geralds.size() == (1 if gerald else 0), "%s: Gerald by the base camp tent only in Act I (%d)" % [label, geralds.size()])
	var registers := lore.filter(func(n: Node3D) -> bool: return n.name == "SummitRegister")
	var tents := lore.filter(func(n: Node3D) -> bool: return String(n.name).begins_with("ApexTent"))
	if summit:
		_check(registers.size() == 1, "%s: the summit register stands at the top" % label)
		_check(tents.is_empty(), "%s: no Apex tents on the summit" % label)
	else:
		_check(registers.is_empty(), "%s: no summit register below the summit" % label)
	if apex:
		_check(tents.size() >= 2, "%s: the Apex camp has its tents (%d)" % [label, tents.size()])
	elif not summit:
		_check(tents.is_empty(), "%s: Apex tents only in Act III" % label)
	for n in lore:
		var box := GroundProbe.world_aabb(n)
		var spot := start if n.name == "Gerald" else top
		var room := Vector2(n.global_position.x - spot.x, n.global_position.z - spot.z).length()
		var need: float = 0.85 if n.name == "SummitRegister" or n.name == "Gerald" else 3.0
		_check(room >= need, "%s: %s leaves Jeff room (%.2f m)" % [label, n.name, room])
		for r in rows:
			var other: Node3D = r["node"]
			if other == n:
				continue
			_check(not GroundProbe.world_aabb(other).intersects(box), "%s: %s clips %s" % [label, n.name, r["name"]])
		# Nothing else in the set (cornices, rocks, the wall) pokes into it.
		var stack: Array[Node] = [terrain.get_node("Scenery")]
		while not stack.is_empty():
			var c: Node = stack.pop_back()
			if c == n:
				continue
			stack.append_array(c.get_children())
			if c is Node3D and (c as Node3D).scene_file_path.contains("crest_cornice"):
				var cb := GroundProbe.world_aabb(c)
				_check(not cb.intersects(box), "%s: %s clips a cornice" % [label, n.name])
				if n.name == "SummitRegister":
					# The game's camera at the top sees the register, not a wall of snow.
					var eye := top + (enc.camera as FollowCamera).offset
					_check(cb.intersects_segment(eye, box.get_center()) == null, "%s: a cornice hides the register from the camera" % label)


static func _flat_overlap(a: AABB, b: AABB) -> bool:
	return a.position.x < b.end.x and b.position.x < a.end.x and a.position.z < b.end.z and b.position.z < a.end.z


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
		# Frames spent behind the loading screen don't count.
		if not game.loading.is_busy():
			frames += 1
	var t := Time.get_ticks_msec()
	while game.loading.is_busy() and Time.get_ticks_msec() - t < 15000:
		await process_frame


## Plays the current route point (climb, camp or cache) through to the map:
## safe choices in windows, Enter after the section, the first card (or
## Supplies) on the reward screen.
func _play_until_back_on_map(take_reward: bool) -> void:
	var frames := 0
	while frames < MAX_FRAMES:
		await process_frame
		frames += 1
		if game.event_screen.is_open():
			_answer_event()
			continue
		if game.encounter == null and not game.reward_screen.is_open():
			if game.map_screen.is_inside_tree() and game.map_screen.accepting_input:
				return
			continue
		if game.reward_screen.is_open():
			if take_reward:
				_press(KEY_1)
				_press(KEY_ENTER)
			continue
		var enc = game.encounter
		if enc == null:
			continue
		enc.presenter.playback_speed = 20.0
		if enc.hud.window_open():
			_play_safe(enc)
		elif enc.is_section_over():
			enc.handle_key(KEY_ENTER)
	_check(false, "stuck: did not get back to the map")


## At a map event: the first choice that can be taken, by its number key
## twice, then Enter (Next).
func _answer_event() -> void:
	var es := game.event_screen
	if es.is_done():
		_press(KEY_ENTER)
		return
	for i in es.visit.choice_count():
		if es.visit.why_not(i, game.expedition) == "":
			_press(KEY_1 + i)
			_press(KEY_1 + i)
			return


## Q (Calculated Risk) at a hazard when it can be played, else S; then Enter.
func _play_safe(enc) -> void:
	var runner: EncounterRunner = enc.runner
	if runner.window.kind == DecisionWindow.Kind.HAZARD and not runner.window.acted:
		var ward: CardDefinition = null
		for c in runner.active_cards:
			if c.id == &"calculated_risk":
				ward = c
		if ward != null and runner.why_not_playable(ward) == "":
			enc.handle_key(KEY_Q)
			enc.handle_key(KEY_Q)
		elif runner.safer_route_blocked():
			# A major challenge with no way round: climb on into the hazard.
			enc.handle_key(KEY_ENTER)
			enc.handle_key(KEY_ENTER)
		else:
			enc.handle_key(KEY_S)
			enc.handle_key(KEY_S)
		return  # the play animates; the window then takes Enter
	enc.handle_key(KEY_ENTER)


## Sends a key through the viewport, like a real key press.
func _press(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = true
	root.push_input(ev)
	var up := ev.duplicate()
	up.pressed = false
	root.push_input(up)


func _until(cond: Callable, max_frames: int) -> void:
	var n := 0
	while not cond.call() and n < max_frames:
		await process_frame
		n += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append("%s: %s" % [_scenario, message])
