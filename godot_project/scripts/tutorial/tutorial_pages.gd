class_name TutorialPages
extends RefCounted
## Every word the tutorial says, in one place:
##
## - [method guide]: the How to play pages (main menu and pause menu), one
##   page per system, in the order a new player meets them.
## - [method lessons]: the guided climb's tips, grouped by the moment they
##   pop up (TutorialCoach decides when; see [constant LESSON_ORDER]).
##
## Numbers come from the expedition config and the game's own constants,
## so the text stays true when they are tuned. Text uses [b]bold[/b]
## BBCode for the words a reader scans for.

## Lessons in the order a guided run usually meets them. The coach shows a
## lesson once, the first time its moment comes.
const LESSON_ORDER: Array[StringName] = [
	&"map_first", &"climb_first", &"climbing_first", &"hazard_first", &"ledge_first",
	&"top_out", &"reward_first", &"deck_first", &"map_back", &"trader_first",
]

## The lesson whose end means the player has seen the core of the game.
const CORE_DONE_LESSON := &"map_back"

## v0.3's lessons, in the order a guided run meets them. The first pitch's
## own four-step lesson (PitchScreen.LESSON: moves, Brace, End turn,
## reading the mountain) comes between the map and the first pick; these
## fill in the rest of the run around it.
const PITCH_LESSON_ORDER: Array[StringName] = [
	&"map_first", &"pick_first", &"deck_first", &"map_back", &"pitch_second",
	&"trader_first", &"gear_first",
]

## The v0.3 pages' in-game pictures (scripts/debug/guide_picture_capture_v03.gd).
const PITCH_PICTURE_DIR := "res://assets/ui/how_to_play_v03"

## The numbered marks on each v0.3 page's picture: [mark key, label].
const PITCH_PICTURE_MARKS := {
	&"goal": [["start", "Base camp: you start here"], ["crux", "Act I's major challenge"], ["act", "The act's pitches"], ["metres", "Metres climbed this run"]],
	&"map": [["hover", "A pitch, hovered"], ["panel", "What that pitch holds"], ["reach", "Other points in reach glow"], ["legend", "The kinds of stop"]],
	&"turn": [["hand", "Your hand of five"], ["stamina", "Stamina this turn"], ["cost", "A card's Stamina cost"], ["end", "End turn (Space)"]],
	&"mountain": [["now", "The mountain's move this turn"], ["next", "Its move next turn"], ["end", "What ending now would do"]],
	&"grip": [["grip", "Grip: your life"], ["brace", "Brace: blocks the hit"], ["end", "The hit, after Brace"]],
	&"metres": [["card", "The move you picked"], ["count", "Its metres, step by step"], ["band", "The rock band Jeff is on"], ["flow", "Flow and Pace"]],
	&"cards": [["move", "A Move: climbs"], ["skill", "A Skill: does something else"], ["kind", "Kind, hold and build"]],
	&"gear": [["rack", "The gear rack, five slots"], ["first", "Fires first"], ["count", "Gear in the count"]],
	&"topout": [["head", "Topped out, and Sent it"], ["cards", "Pick one card"], ["skip", "Or skip"]],
	&"deck": [["deck", "Every card in your deck"], ["upgrades", "What upgrades would change"], ["rack", "Your gear rack"], ["close", "D or Esc closes it"]],
	&"stops": [["cards", "Prue's cards"], ["gear", "Prue's gear"], ["supplies", "Your Supplies"], ["leave", "Leave"]],
	&"above": [["kicker", "How far above the summit"], ["wall", "Each pitch harder"], ["grip", "A fall ends it"]],
	&"saving": [["resume", "Back to the climb"], ["how", "This guide"], ["quit", "Saves and goes to the menu"]],
	&"keys": [["cards", "1 to 5 pick and play"], ["end", "Space ends the turn"], ["hint", "H shows a good line"]],
}

## Every How to play page has an in-game picture: PICTURE_DIR/<page id>.webp,
## made by scripts/debug/guide_picture_capture.gd, which also writes where
## each mark sits (PICTURE_DIR/pictures.json, from the live UI).
const PICTURE_DIR := "res://assets/ui/how_to_play"

## The guided climb's tips can show a painting above their text (Forge's
## tutorial pictures, ART_PROMPTS.md): assets/ui/tutorial/grip, read_the_route
## and rope. The How to play pages keep their in-game screenshots, since
## their numbered marks point at the real screen.
const TIP_PICTURE_FOLDER := "tutorial"

## The numbered marks on each page's picture, in order: [mark key, what
## the key under the picture calls it]. The keys match the capture tool.
const PICTURE_MARKS := {
	&"goal": [["start", "Base camp: you start here"], ["crux", "Act I's major challenge"], ["act", "The act and its weather"], ["score", "Your expedition score"]],
	&"map": [["hover", "A climb, hovered"], ["panel", "What that climb holds"], ["reach", "Other points in reach glow"], ["legend", "The kinds of stop"]],
	&"climb": [["header", "The climb and its moves ahead"], ["climber", "Your climber, climbing"], ["next", "The next move"], ["speed", "Speed and skip keys"]],
	&"resources": [["grip", "Grip: your life"], ["stamina", "Stamina: pays for moves"], ["momentum", "Momentum: pays for some cards"]],
	&"score": [["popup", "A Perfect move and its points"], ["score", "Your score this climb"], ["multiplier", "Multiplier and combo"], ["target", "The points target"]],
	&"windows": [["hand", "Your hand"], ["cost", "The card's cost"], ["preview", "Exactly what it changes"], ["continue", "Climb on without a card"]],
	&"hazards": [["ahead", "The hazard, if you do nothing"], ["ward", "A card that cancels it"], ["preview", "What that card changes"], ["safer", "The safer route (S)"]],
	&"build": [["row", "Your passive row"], ["order", "The order they fire in"], ["ticker", "What each card just did"]],
	&"targets": [["target", "The target chip: met"], ["result", "The climb's result"]],
	&"rewards": [["cards", "Pick one card"], ["supplies", "Or take Supplies"], ["next", "Then Next"]],
	&"deck": [["row", "Passive row"], ["deck", "Climbing deck"], ["bench", "Bench"], ["detail", "The selected card"]],
	&"stops": [["cards", "Cards for Supplies"], ["sale", "One card on sale"], ["meal", "A hot meal"], ["supplies", "Your Supplies"]],
	&"saving": [["resume", "Back to the climb"], ["how", "This guide"], ["quit", "Saves and goes to the menu"], ["note", "When the run saves"]],
	&"keys": [["card_keys", "Q W E R T Y play cards"], ["safer_key", "S takes the safer route"], ["enter", "Enter plays or climbs on"], ["list", "What each key would do"], ["hint", "Space, F, D and Esc"]],
}


## The How to play pages for the game being played: the v0.3 turn-based
## climb (ExpeditionGame.use_pitch) or the v0.2 automatic climb. Each page:
## {id, title, lead, points: PackedStringArray}.
static func guide(config: ExpeditionConfig = null) -> Array[Dictionary]:
	return pitch_guide(config) if ExpeditionGame.use_pitch else v02_guide(config)


## The v0.2 automatic climb's pages.
static func v02_guide(config: ExpeditionConfig = null) -> Array[Dictionary]:
	var n := _numbers(config)
	var pages: Array[Dictionary] = []
	pages.append(_page(&"goal", "The goal",
		"Climb a mountain from base camp to the summit. Your climber climbs by themselves: you choose the route, build the deck, and make the calls when the climb pauses.",
		[
			"[b]Three acts:[/b] %s. Each has its own weather and ends in a major challenge." % n.acts,
			"[b]Every run is new:[/b] the mountain, its routes and its climbs are generated from a seed.",
			"[b]Win[/b] by reaching the summit. [b]Lose[/b] when Grip runs out: that's a fall, and it ends the run. The first time, Fingertips catches you with %d Grip; the second fall is the end." % ExpeditionState.FINGERTIPS_GRIP,
			"[b]Score:[/b] every climb adds to your expedition score, the run's final result.",
			"[b]Every run counts:[/b] a run's score, a fall's too, goes on Mags's chalk line, and its marks open new cards and pictures. Mags's guidebook (Progress, or the pause menu) lists small things to try.",
		]))
	pages.append(_page(&"map", "The route map",
		"Pick your way up the mountain one route point at a time. You can only move to the points that glow.",
		[
			"[b]Hover a point[/b] to see what it is. For a climb: its moves, hazards, costs, points target, and the Grip you'd end on if you played no cards.",
			"[b]Click it[/b] to select it, then click it again, press Enter or press the plaque to go. ← → cycle the points in reach.",
			"[b]Kinds of stop:[/b] Climb, Technical climb (harder, more points, and a rare card when you meet its target), Rest camp, Supply cache, Trader, Event (?), and each act's major challenge at the top.",
			"[b]The walk[/b] to any point gives back %d Stamina." % n.trail,
			"[b]Look around[/b] with the mouse wheel or ↑ ↓. Home jumps back to your climber.",
		]))
	pages.append(_page(&"climb", "The climb",
		"Each route point is a short climb of a few moves. The climber does every move by themselves, and the game shows exactly what happened.",
		[
			"[b]Moves[/b] cost Stamina and a little Grip, and give points and Momentum.",
			"[b]Resting ledges[/b] give Grip and Stamina back.",
			"[b]Hazards[/b] like loose rock or ice hit for Grip unless you prepare (see Hazards).",
			"[b]No dice:[/b] the same build and the same choices always give the same result, so every preview is exact.",
			"[b]Space[/b] changes the speed (x1, x2, x4). [b]F[/b] skips ahead to the next choice.",
		]))
	pages.append(_page(&"resources", "Grip, Stamina, Momentum",
		"Three bars at the top of the climb tell you how your climber is doing.",
		[
			"[b]Grip[/b] is your life. Moves, hazards and slips take it. At 0 you fall. Once a run, Fingertips catches you and you go on with %d Grip; the next fall ends the run. It carries from climb to climb." % ExpeditionState.FINGERTIPS_GRIP,
			"[b]Stamina[/b] pays for every move. When you're short, the missing Stamina is paid in Grip, point for point. It carries too.",
			"[b]Momentum[/b] builds with every clean move and pays for some active cards. It starts at 0 every climb.",
			"[b]Topping up:[/b] resting ledges, camps, caches, a trader's hot meal and some cards. Grip and Stamina never go over their maximum.",
		]))
	pages.append(_page(&"score", "Points and combos",
		"Every clean move scores. How much depends on your build and your multiplier.",
		[
			"[b]A clean move[/b] scores its points times your multiplier. Points pop up next to the climber.",
			"[b]Perfect:[/b] no hazard hit, Stamina at least twice the move's cost before it, and enough Grip after it. +%d points." % n.perfect,
			"[b]Combo:[/b] clean moves in a row build a chain that some cards feed on. The multiplier starts at x1.0 every climb, and cards raise it.",
			"[b]A slip[/b] (a hazard hit that doesn't kill) scores nothing and resets both the chain and the multiplier.",
			"[b]Topping out[/b] adds the climb's completion bonus, multiplier included.",
		]))
	pages.append(_page(&"windows", "Your hand",
		"The climb pauses before it starts, before each hazard, and on each resting ledge. That's when you play active cards.",
		[
			"[b]Your hand:[/b] each climb deals %d cards from your climbing deck. Each can be played once per climb." % n.hand,
			"[b]Up to %d cards per pause.[/b] Each costs Momentum or Stamina, shown top left on the card." % n.plays,
			"[b]Play a card:[/b] drag it onto the climb, or press its key (Q W E R T Y) to select it and the same key or Enter to play it.",
			"[b]Previews:[/b] hover a card to see exactly what it changes. A greyed card says why it can't be played now.",
			"[b]Raise the stakes:[/b] before the first move of a climb, press %s (RB on a controller) or the plaque to make the target a quarter higher. Meet it and you get a second reward pick; miss it and the slip is bigger." % KeyBindings.label(KEY_B),
			"[b]Drop a card:[/b] once per pause, pick a card and press %s (X on a controller) or the Drop plaque to drop it for +%d Stamina. It works on cards you can't play right now, and it's spent for the climb." % [KeyBindings.label(KEY_C), EncounterRunner.DROP_STAMINA],
			"[b]Continue:[/b] Enter with nothing selected climbs on. If that would make the next move a fall, it asks you to press again.",
		]))
	pages.append(_page(&"hazards", "Hazards",
		"Before every hazard the climb pauses, so you can get ready for it.",
		[
			"[b]An unprepared hazard always hits.[/b] Most take Grip. Draining ones take Stamina, Rattling ones half the Grip and all your Momentum, Numbing ones half the Grip and extra Grip on your next 2 moves. Any hit is a slip: no points, and your combo and multiplier reset.",
			"[b]Ward it:[/b] cards like Calculated Risk and Brace cancel the next hazard completely.",
			"[b]Or take the safer route (S):[/b] no hazard damage and your combo is kept, but half points, no Momentum, and it ends that pause.",
			"[b]What's ahead[/b] (the panel on the left) shows the next move and what happens if you play nothing.",
		]))
	pages.append(_page(&"build", "Your passive row",
		"Techniques and equipment are always on. They sit in one row at the bottom and fire left to right on every move.",
		[
			"[b]Slots:[/b] up to %d techniques, plus one item each for Hands, Feet and Pack." % n.techniques,
			"[b]Order matters:[/b] each card works on what the cards before it did. From 5 Momentum, Flow State then Dynamic Climber makes 20; the other way round makes 30.",
			"[b]Rearrange[/b] before the first move or after the climb: drag a card, or press 1-4 then ← →.",
			"[b]Numbered pop-ups[/b] by the climber show the order your cards fired in. Hover a card to see what it does.",
		]))
	pages.append(_page(&"targets", "Points targets",
		"Reaching the top passes a climb. Each climb also has a points target: the TARGET chip under your score.",
		[
			"[b]Miss the target[/b] and you still top out, but slip near the top and lose Grip: %s for a near miss, up to three times that for a big one. A major challenge costs half as much again." % n.slips,
			"[b]A slip that takes your last Grip[/b] is a fall (Fingertips catches the first one of a run).",
			"[b]Meet the target[/b] and the mountain gives %d Grip back and better rewards; beat it by a quarter for %d Grip and the best rewards." % [EncounterRunner.TARGET_MET_GRIP, EncounterRunner.TARGET_BEATEN_GRIP],
			"[b]The streak:[/b] each climb on target with no slip multiplies the next climb's starting multiplier by %s, up to %s. A slip or a miss ends it." % [UIStyle.mult_text(ExpeditionState.STREAK_FACTOR), UIStyle.mult_text(ExpeditionState.streak_multiplier_for(ExpeditionState.STREAK_CAP))],
			"[b]Targets grow[/b] act by act, so a build that doesn't grow will start to miss them.",
		]))
	pages.append(_page(&"rewards", "Rewards and Supplies",
		"After every climb you top out, you choose a reward before going back to the mountain.",
		[
			"[b]Pick 1 of %d cards[/b] or take Supplies instead, then press Next." % n.offered,
			"[b]Better rewards:[/b] missing the target gives Steady rewards, meeting it Strong, beating it by a quarter Outstanding: rarer cards and more Supplies.",
			"[b]New cards[/b] go straight into your row or climbing deck when there's room, otherwise onto the bench.",
			"[b]A card you already own[/b] can come up too. Take it and choose: [b]Merge[/b] makes your copy a stronger \"+\" version (once per card), or [b]Keep both[/b] gives you two copies.",
			"[b]Supplies[/b] are your money. Spend them at Traders.",
		]))
	pages.append(_page(&"deck", "Your deck",
		"Every card you own sits in one of three places. Change them in the deck editor.",
		[
			"[b]Passive row:[/b] up to %d techniques plus Hands, Feet and Pack. [b]Climbing deck:[/b] up to %d active cards, which deal your hand. [b]Bench:[/b] everything else you own." % [n.techniques, n.actives],
			"[b]Open it[/b] with D on the map, before the first move, after a climb, or on the reward screen.",
			"[b]Click a card[/b] (or Tab) to select it, Enter to take it in or bench it, ← → or drag to reorder. D or Esc closes it.",
			"[b]Only between climbs:[/b] your deck never changes mid-climb.",
		]))
	pages.append(_page(&"stops", "Camps, traders and events",
		"Not every stop is a climb. The others help you get ready for the next one.",
		[
			"[b]Rest camp:[/b] +%d Grip and +%d Stamina." % [n.camp_grip, n.camp_stamina],
			"[b]Supply cache:[/b] +%d Supplies, +%d Grip and +%d Stamina." % [n.cache_supplies, n.cache_grip, n.cache_stamina],
			"[b]Trader:[/b] six cards, one of them on sale, for %d, %d or %d Supplies by rarity, and a hot meal for %d (+%d Grip, +%d Stamina). Every act has at least one." % [n.price_common, n.price_uncommon, n.price_rare, n.meal, n.meal_grip, n.meal_stamina],
			"[b]Buying:[/b] click a card or press its number, then the same again (or Buy). Next leaves.",
			"[b]Event (?):[/b] a short story and two or three choices: cards, Supplies, Grip or Stamina, some of them a gamble. You can't fall at an event.",
			"[b]End of an act:[/b] top its major challenge and you make camp: +%d Grip, Stamina refilled." % n.camp_grip,
		]))
	pages.append(_page(&"saving", "Pausing and saving",
		"Take a break whenever you like.",
		[
			"[b]Esc[/b] pauses anywhere in a run: resume, settings, how to play, or quit to the menu. If something is selected, Esc clears that first.",
			"[b]Saving:[/b] the run saves itself at every stop on the map. Load save on the main menu puts you back on the map where you left. There is one save slot.",
			"[b]Quitting mid-climb[/b], at a trader or at an event keeps the save from the stop before.",
			"[b]Settings:[/b] music, sound effects, brightness, graphics, and the display: windowed, borderless or fullscreen, and the window size.",
		]))
	pages.append(_page(&"keys", "Controls",
		"Everything works with the mouse. These are the keys.",
		[
			"[b]Map:[/b] click or Enter to go · ← → points in reach · wheel or ↑ ↓ look · Home back to you · %s deck · Esc pause." % KeyBindings.label(KEY_D),
			"[b]Climb:[/b] %s or ← → cards · %s safer route · Enter play or continue · Esc clear · %s speed · %s skip · %s deck · %s minimise the side panels · %s the points target." % [" ".join(KeyBindings.CARD_KEYS.map(func(k: Key) -> String: return KeyBindings.label(k))), KeyBindings.label(KEY_S), KeyBindings.label(KEY_SPACE), KeyBindings.label(KEY_F), KeyBindings.label(KEY_D), KeyBindings.label(KEY_H), KeyBindings.label(KEY_P)],
			"[b]Passive row:[/b] drag, or 1-4 then ← →, before the first move or after the climb.",
			"[b]Rewards and traders:[/b] numbers or click to pick, the same again to take or buy · Enter or Next to leave · %s deck." % KeyBindings.label(KEY_D),
			"[b]Menus:[/b] ↑ ↓ choose · Enter select · Esc back. F11 switches fullscreen on and off, F3 shows the frame rate. Settings → Controls changes the letter keys and checks a controller.",
			"[b]Controller:[/b] D-pad or stick to move, ← → through your hand · A select or play · B back · X speed · RT skip · LT safer route · Y deck · LB RB pick a passive card · LS side panels · RS points target · Start pause.",
		]))
	return pages


## Page [param id]'s picture: {texture: Texture2D, marks: Array of
## {rect: Rect2 in fractions of the picture, label: String}}. Empty when
## the page has no picture. A mark the capture didn't place is left out.
## The v0.3 pages' pictures live in PITCH_PICTURE_DIR.
static func picture(id: StringName, pitch: bool = ExpeditionGame.use_pitch) -> Dictionary:
	var dir := PITCH_PICTURE_DIR if pitch else PICTURE_DIR
	var path := dir.path_join("%s.webp" % id)
	if not ResourceLoader.exists(path):
		return {}
	var texture: Texture2D = load(path)
	var placed: Dictionary = _placed_marks(dir).get(String(id), {}).get("marks", {})
	var marks: Array[Dictionary] = []
	for m in (PITCH_PICTURE_MARKS if pitch else PICTURE_MARKS).get(id, []):
		var r = placed.get(m[0])
		if r is Array and r.size() == 4:
			marks.append({"key": StringName(m[0]), "rect": Rect2(r[0], r[1], r[2], r[3]), "label": m[1]})
	return {"texture": texture, "marks": marks}


static var _placed: Dictionary = {}


## Where the capture tool placed each page's marks (pictures.json in
## [param dir]).
static func _placed_marks(dir: String = PICTURE_DIR) -> Dictionary:
	if not _placed.has(dir):
		_placed[dir] = {}
		var path := dir.path_join("pictures.json")
		if ResourceLoader.exists(path):
			var json: JSON = load(path)
			if json != null and json.data is Dictionary:
				_placed[dir] = json.data
	return _placed[dir]


## The guided climb's tips, by lesson, for the game being played (v0.3's
## turn-based climb or v0.2's). Each tip: {id, title, text, focus}.
## [code]focus[/code] names the part of the screen to light up (see
## TutorialCoach.focus_rect); &"" lights up nothing.
static func lessons(config: ExpeditionConfig = null) -> Dictionary:
	return pitch_lessons(config) if ExpeditionGame.use_pitch else v02_lessons(config)


## The lessons in the order the game being played meets them.
static func lesson_order() -> Array[StringName]:
	return PITCH_LESSON_ORDER if ExpeditionGame.use_pitch else LESSON_ORDER


## The v0.2 automatic climb's lessons.
static func v02_lessons(config: ExpeditionConfig = null) -> Dictionary:
	var n := _numbers(config)
	return {
		&"map_first": [
			_tip("WELCOME TO THE MOUNTAIN", "This guided climb is a real run. The game pauses for a short tip the first time you meet something new. Enter for the next tip; X turns tips off.", &"", &"read_the_route"),
			_tip("THE ROUTE MAP", "You start at base camp at the bottom. Three acts lead up to the summit. Every point on the mountain is a stop: a climb, a camp, a cache, a trader, or an act's major challenge. This key says which is which.", &"map_legend"),
			_tip("WHAT YOU CARRY", "Your Grip, Stamina, Supplies and score. Grip and Stamina carry from stop to stop, and the walk to each point gives back %d Stamina." % n.trail, &"map_top"),
			_tip("PICK A ROUTE", "Only the glowing points are in reach. Hover one to see its climb and its points target. Click it, then click it again or press Enter to start climbing.", &""),
		],
		&"climb_first": [
			_tip("THE CLIMB", "Your climber climbs this section by themselves, one move at a time. The track under the name shows the moves ahead, hazards and ledges included.", &"hud_header"),
			_tip("GRIP IS YOUR LIFE", "Moves and hazards take Grip. At 0 you fall and the run is over. It carries into the next climb, so spend it carefully.", &"hud_grip", &"grip"),
			_tip("STAMINA PAYS FOR MOVES", "Every move costs Stamina. When you run short, the rest is paid in Grip, point for point.", &"hud_stamina"),
			_tip("MOMENTUM", "Clean moves build Momentum, and some active cards spend it. It starts at 0 every climb.", &"hud_momentum"),
			_tip("YOUR GOAL", "Reach the top AND fill the tally bar under your score to the target. Meet it and the mountain gives you %d Grip back; beat it by a quarter for %d. Miss it and you slip at the top: the bigger the miss, the more Grip it costs." % [EncounterRunner.TARGET_MET_GRIP, EncounterRunner.TARGET_BEATEN_GRIP], &"hud_score"),
			_tip("THE STREAK", "Every climb you finish on target without a slip adds to your streak, and the next climb starts at a higher multiplier (x%s, then x%s...). One slip or one miss and the streak is gone." % [UIStyle.mult_text(ExpeditionState.STREAK_FACTOR), UIStyle.mult_text(ExpeditionState.STREAK_FACTOR * ExpeditionState.STREAK_FACTOR)], &"hud_score"),
			_tip("WHAT'S AHEAD", "The climb has paused for a decision. This panel shows the next move, and exactly what happens if you play nothing.", &"window_ahead"),
			_tip("YOUR HAND", "Each climb deals %d cards from your climbing deck. Drag one onto the climb to play it, or press its key (Q to Y) twice. Up to %d cards per pause. The cost is top left on each card." % [n.hand, n.plays], &"window_hand"),
			_tip("EXACT PREVIEWS", "Hover a card and this panel shows exactly what it changes. There are no dice, so what the preview shows is what happens. Press Enter or Continue to climb on.", &"window_preview"),
		],
		&"climbing_first": [
			_tip("YOUR PASSIVE ROW", "These techniques and equipment are always on. They fire left to right on every move, and the numbered pop-ups by the climber show the order. Space speeds up the climb; F skips to the next choice.", &"hud_row"),
		],
		&"hazard_first": [
			_tip("A HAZARD IS NEXT", "An unprepared hazard always hits for its Grip damage. That's a slip: no points, and your combo and multiplier reset.", &"window_ahead"),
			_tip("WARD IT OR GO AROUND", "Cards like Calculated Risk and Brace cancel the hazard completely. Or press S for the safer route: no damage and your combo is kept, but half points and no Momentum.", &"window_hand"),
		],
		&"ledge_first": [
			_tip("A RESTING LEDGE", "The climber gets Grip and Stamina back here. It's also the moment for cards like Rest Step that only work on a ledge.", &"window_hand"),
		],
		&"top_out": [
			_tip("YOU TOPPED OUT", "Your points were checked against the target. Meet it for Grip back, a longer streak and better rewards; miss it and you slipped near the top, lost Grip and your streak. Your reward comes next.", &"hud_result"),
		],
		&"reward_first": [
			_tip("PICK A REWARD", "Take 1 of %d cards, or Supplies to spend at a trader. A new card goes straight into your row or climbing deck when there's room. A card you already own can be merged into a stronger + version. Press D to look at your deck first." % n.offered, &""),
		],
		&"deck_first": [
			_tip("YOUR DECK", "Top: your passive row, up to %d techniques plus Hands, Feet and Pack. Then your climbing deck of up to %d active cards, which deals your hand. Last, the bench: everything else you own." % [n.techniques, n.actives], &""),
			_tip("CHANGING IT", "Click a card to select it, then Enter (or the button) takes it in or benches it. ← → or drag reorders. D or Esc closes. Your deck only changes between climbs.", &""),
		],
		&"map_back": [
			_tip("BACK ON THE MOUNTAIN", "Your Grip and Stamina carried over. When they're low, head for a Rest camp (+%d Grip, +%d Stamina) or a Supply cache (+%d Supplies and a smaller top-up)." % [n.camp_grip, n.camp_stamina, n.cache_supplies], &"map_top"),
			_tip("TRADERS AND CHALLENGES", "Traders sell cards and a hot meal for Supplies, and every act has one. Each act ends in a major challenge; top it and you make camp before the next act.", &"map_legend"),
			_tip("YOU'RE SET", "That's the core of the game. A tip still pops up the first time you meet something new. Esc pauses, and the run saves at every stop. The full guide is How to play, on the main menu and in the pause menu.", &"", &"rope"),
		],
		&"trader_first": [
			_tip("A TRADER", "Spend Supplies on cards or a hot meal (+%d Grip, +%d Stamina). One card is on sale. Click a card or press its number twice to buy it, then Next to leave." % [n.meal_grip, n.meal_stamina], &""),
		],
	}


## The v0.3 turn-based climb's pages, in the order a new player meets
## things. Numbers come from the rules' own constants.
static func pitch_guide(config: ExpeditionConfig = null) -> Array[Dictionary]:
	var n := _pitch_numbers(config)
	var pages: Array[Dictionary] = []
	pages.append(_page(&"goal", "The goal",
		"Climb Old Tally from base camp to the summit, one pitch at a time. On each pitch you play cards to climb, and the mountain hits back at the end of every turn.",
		[
			"[b]Three acts:[/b] %s. Each ends in a major challenge, and topping it makes camp: you get back %d%% of the Grip you're missing." % [n.acts, n.act_camp],
			"[b]Every run is new:[/b] the mountain, its routes and its pitches come from a seed.",
			"[b]Win[/b] by topping the last major challenge. [b]Lose[/b] when Grip runs out on a pitch: that's a fall. Once a run, Fingertips catches you at %d Grip and the pitch goes on; the next fall ends the run." % n.fingertips,
			"[b]Metres:[/b] every metre Jeff climbs counts, past the top of a pitch too. The run's metres are its score.",
			"[b]Every run counts:[/b] a fall's metres go on Mags's chalk line too, and her guidebook (Progress, or the pause menu) lists small things to try.",
		]))
	pages.append(_page(&"map", "The route map",
		"Pick your way up the mountain one stop at a time. You can only move to the points that glow.",
		[
			"[b]Hover a point[/b] to see what it is: a pitch's height and how hard the mountain hits there, or what a camp or cache gives you.",
			"[b]Click it[/b] to select it, then click it again or press Enter to go. ← → cycle the points in reach.",
			"[b]Kinds of stop:[/b] Climb (a pitch), Storm pitch (taller and harder, with a gear pick after it), Rest camp, Supply cache, Prue's stall, Event (?), and each act's major challenge at the top.",
			"[b]The act panel[/b] (top left) gives the act's pitch heights, the mountain's first hit and the major challenge.",
			"[b]Look around[/b] with the mouse wheel or ↑ ↓. Home jumps back to Jeff. Deck (or D) shows your cards and gear.",
			"[b]Mid-climb[/b] the Map button (or M) shows this map again, to look at only. It works at rewards, camps, Prue's stall and events too.",
		]))
	pages.append(_page(&"turn", "A turn",
		"A pitch is played in turns. Each turn you draw a hand, play what you can afford, then end the turn.",
		[
			"[b]Each turn:[/b] draw %d cards and get %d Stamina. Every card costs Stamina, shown top left on it (0 is free)." % [n.hand, n.stamina],
			"[b]Play a card:[/b] click it. Or press its number (1 to 5) to pick it, then the same number or Enter to play it; Esc puts a picked card back.",
			"[b]End turn[/b] (Space, or the button above the discard pile): the mountain makes its move, the cards left in your hand go to the discard, and a new turn starts.",
			"[b]Your deck[/b] is your draw pile. When it runs out, the discard is shuffled back in. Click either pile to see its cards, or Deck (D) for all of them.",
			"[b]Previews are exact:[/b] there are no dice once a hand is drawn. Hover a card to see what it does before you play it.",
		]))
	pages.append(_page(&"mountain", "The mountain's move",
		"The mountain shows what it will do at the end of this turn, and the turn after. Plan around it.",
		[
			"[b]Rockfall:[/b] a hit on your Grip. [b]Gust:[/b] a smaller hit, and 1 less Stamina next turn. [b]Pump:[/b] a small hit, and a Pumped card in your discard that can't be played.",
			"[b]Serac:[/b] from Act II on, a big hit (x%s). It's warned two turns ahead, so you have time to Brace." % n.serac,
			"[b]It grows:[/b] each turn the mountain hits about %d%% harder than the turn before, so a long pitch gets dangerous. Climb fast." % n.escalate,
			"[b]The End turn button[/b] says what ending now would do: green is safe, gold costs Grip, red is a fall.",
		]))
	pages.append(_page(&"grip", "Grip and Brace",
		"Grip is your life. Brace is how you keep it.",
		[
			"[b]Grip[/b] starts at %d. The mountain's hits take it, and it carries from pitch to pitch. At 0 you fall." % n.max_grip,
			"[b]Brace[/b] blocks that much of the next hit. Chalk Up and the Iron Grip cards give it. It goes at the end of the turn unless a card or gear keeps it.",
			"[b]Fingertips:[/b] the first fall of a run leaves you hanging on at %d Grip, and the pitch goes on. After that a fall ends the run." % n.fingertips,
			"[b]Getting Grip back:[/b] rest camps, supply caches, the camp above each major challenge, and some cards and events.",
		]))
	pages.append(_page(&"metres", "Metres, Flow and terrain",
		"A move climbs its metres, then everything that adds to it. The count panel shows every step before you play.",
		[
			"[b]The count:[/b] (the card's metres + Pace) x Flow x terrain, then your gear left to right, then the card's own extras.",
			"[b]Flow[/b] starts at x1 each turn and rises +%s with every move you play, so chain your moves in one turn." % UIStyle.mult_text(n.flow_step),
			"[b]Terrain:[/b] each pitch has three bands of rock (crimpy slab, jug ledges, and an overhang on the Lower Slopes or an ice corner higher up). A move whose hold matches the band Jeff is on climbs x%s." % UIStyle.mult_text(n.band_mult),
			"[b]Pace[/b] (Long Haul cards) adds metres to every move for the rest of the pitch.",
		]))
	pages.append(_page(&"cards", "Your cards",
		"Every card is one of four kinds, and most lean to one of four builds.",
		[
			"[b]Move:[/b] climbs metres. [b]Skill:[/b] does something else (Brace, draw, Stamina, Pace). [b]Power:[/b] stays on for the whole pitch. [b]Status:[/b] like Pumped, can't be played.",
			"[b]Builds:[/b] Iron Grip (Brace hard, never let go), The Hum (chain moves for Flow), Long Haul (build Pace early), On the Edge (climb harder on low Grip). The build is on the card's ribbon.",
			"[b]\"+\" cards[/b] are upgraded. Take a second copy of a card you already own and it becomes its + version.",
			"[b]Keep it lean:[/b] a small deck draws your best cards more often. Skipping a card pick is often right.",
		]))
	pages.append(_page(&"gear", "The gear rack",
		"Gear is always on. It sits in the rack and fires on every move, left to right.",
		[
			"[b]Up to %d pieces.[/b] You get to pick gear after a storm pitch or a major challenge, and Prue sells some." % n.rack,
			"[b]Order matters:[/b] gear works on the running total. An add after a multiplier is worth less, so adds go first and multipliers after. Change the order on the map: press D, click a piece (or Tab), then the arrows.",
			"[b]A full rack:[/b] taking a new piece asks which one to take off. The new piece goes in its place.",
			"[b]See it work:[/b] each piece lights up in the count panel when a move uses it.",
		]))
	pages.append(_page(&"topout", "Topping out",
		"Reach the top of the pitch and it's done. Then you pick your reward.",
		[
			"[b]Sent it:[/b] the metres a move takes you past the top still count, and earn extra Supplies.",
			"[b]After every pitch:[/b] pick 1 of 3 cards for your deck, or skip.",
			"[b]After a storm pitch or a major challenge:[/b] pick a piece of gear first, if your rack has room.",
			"[b]Supplies[/b] come with every pitch you top. Spend them at Prue's stall.",
		]))
	pages.append(_page(&"deck", "Your deck",
		"Your deck and your gear rack carry from pitch to pitch.",
		[
			"[b]The Deck button[/b] (or D) shows every card you own, on the map and in a climb. Right-click a card to read it. D or Esc closes it.",
			"[b]View upgrades[/b] (or U) shows each card as its + version, with what changes in blue. A card you've upgraded has a blue name.",
			"[b]It grows[/b] with every card you pick or buy. A second copy of a card makes it a +.",
			"[b]The starting kits[/b] each lean your first deck to a build (Choose your climb, once you've opened one).",
		]))
	pages.append(_page(&"stops", "Camps, Prue and events",
		"Not every stop is a pitch. The others get you ready for the next one.",
		[
			"[b]Rest camp:[/b] get back %d%% of your most Grip." % n.camp_heal,
			"[b]Supply cache:[/b] +%d Supplies and %d%% of your most Grip." % [n.cache_supplies, n.cache_heal],
			"[b]Prue's stall:[/b] three cards (%d, %d or %d Supplies by rarity, one of them on sale at half price) and two pieces of gear (%d, %d or %d). Pick one with its number, the same again buys it. Leave when you're done." % [n.card_prices[0], n.card_prices[1], n.card_prices[2], n.gear_prices[0], n.gear_prices[1], n.gear_prices[2]],
			"[b]Event (?):[/b] a short story and two or three choices: cards, Supplies or Grip, some of them a gamble. You can't fall at an event.",
			"[b]The camp above each major challenge[/b] gives back %d%% of the Grip you're missing before the next act." % n.act_camp,
		]))
	pages.append(_page(&"above", "Above the summit",
		"Old Tally keeps going above the summit. Your summit is already counted.",
		[
			"[b]Climb on or head down:[/b] after the summit you choose. Above it, one named pitch follows another, each about %d%% harder than the last." % n.above_dmg,
			"[b]Rewards go on:[/b] a card pick after every pitch, gear after storm and major pitches, and a camp every %d pitches." % n.above_camp,
			"[b]A fall ends it:[/b] the metres you climbed above still count, and your best is kept.",
		]))
	pages.append(_page(&"saving", "Pausing and saving",
		"Take a break whenever you like.",
		[
			"[b]Esc[/b] pauses anywhere in a run: resume, settings, how to play, or quit to the menu. If a card is picked, Esc puts it back first.",
			"[b]Saving:[/b] the run saves itself at every stop on the map, and before each pitch above the summit. Continue on the main menu puts you back where you left.",
			"[b]Quitting mid-pitch[/b], at Prue's stall or at an event keeps the save from the stop before.",
			"[b]Settings:[/b] music, sound effects, brightness, route hints, graphics and the display.",
		]))
	pages.append(_page(&"keys", "Controls",
		"Everything works with the mouse. These are the keys.",
		[
			"[b]Map:[/b] click or Enter to go · ← → points in reach · wheel or ↑ ↓ look · Home back to Jeff · D deck and gear, then U upgrades · Esc pause.",
			"[b]Pitch:[/b] 1 to 5 (or Q W E R T) pick a card, the same key or Enter plays it · Space ends the turn · Esc puts a card back · D deck and piles · M map · right-click reads a card · H shows a good line (Grade 0).",
			"[b]Picks and Prue:[/b] numbers or click to pick, the same again to take or buy · Enter takes the picked one · S or Esc skips or leaves.",
			"[b]Menus:[/b] ↑ ↓ choose · Enter select · Esc back. F11 switches fullscreen on and off. Settings → Controls changes the letter keys and checks a controller.",
			"[b]Controller:[/b] ← → pick a card · A play or take · X end turn · B back · Y deck · View the map · LS a good line · Start pause.",
		]))
	return pages


## v0.3's guided climb tips, by lesson (PITCH_LESSON_ORDER). The first
## pitch's turn lesson lives on the pitch screen (PitchScreen.LESSON).
static func pitch_lessons(config: ExpeditionConfig = null) -> Dictionary:
	var n := _pitch_numbers(config)
	return {
		&"map_first": [
			_tip("WELCOME TO OLD TALLY", "This guided climb is a real run. The game pauses for a short tip the first time you meet something new. Enter for the next tip; X turns tips off.", &"", &"read_the_route"),
			_tip("THE ROUTE MAP", "Base camp is at the bottom. Three acts lead up to the summit, and each ends in a major challenge. Every point is a stop: a pitch, a storm pitch, a camp, a cache, Prue's stall or an event. This key says which is which.", &"map_legend"),
			_tip("WHAT YOU CARRY", "Your Grip (%d to start), Supplies and the metres you've climbed. Grip carries from pitch to pitch, so a pitch that costs a lot of it costs the next one too." % n.max_grip, &"map_top"),
			_tip("PICK A PITCH", "Only the glowing points are in reach. Hover one to see its height and how hard the mountain hits. Click it, then click again or press Enter. Your first pitch teaches the turn.", &""),
		],
		&"pick_first": [
			_tip("PICK A REWARD", "Take 1 of 3 cards, or skip: a lean deck draws its best cards. A second copy of a card makes it a + card.", &"pick_cards"),
		],
		&"deck_first": [
			_tip("YOUR DECK AND RACK", "Every card you own, and your gear rack (up to %d pieces). View upgrades shows what each card would become. Click a piece of gear, then arrows, to change the order it fires in. D or Esc closes this." % n.rack, &"", &"rope"),
		],
		&"map_back": [
			_tip("BACK ON THE MOUNTAIN", "Your Grip carried over. When it's low, head for a Rest camp (%d%% of your most Grip) or a Supply cache (Supplies and %d%%)." % [n.camp_heal, n.cache_heal], &"map_top"),
			_tip("STORMS AND CHALLENGES", "Storm pitches are taller and hit harder, but give a gear pick. Each act ends in a major challenge; top it and the camp above it gives back %d%% of the Grip you're missing." % n.act_camp, &"map_legend"),
			_tip("YOU'RE SET", "That's the core of the game. Esc pauses, and the run saves at every stop. The full guide is How to play, on the main menu and in the pause menu.", &"", &"grip"),
		],
		&"pitch_second": [
			_tip("THE ROCK BANDS", "Each pitch has three bands of rock. A move whose hold matches the band Jeff is on climbs x%s. The band's name is on the wall." % UIStyle.mult_text(n.band_mult), &"pitch_wall"),
			_tip("FLOW", "Flow starts at x1 each turn and rises with every move you play, so play your moves together and your biggest move last.", &"pitch_stats"),
			_tip("THE COUNT", "Pick a move and this panel shows its metres step by step: the card, Flow, the rock band and your gear. What it shows is what you get.", &"pitch_count"),
		],
		&"trader_first": [
			_tip("PRUE'S STALL", "Spend Supplies on cards and gear. A number picks one, the same again buys it.", &"pick_cards"),
		],
		&"gear_first": [
			_tip("YOUR GEAR RACK", "Gear fires on every move, left to right, on the running total. Adds go first and multipliers after, so each multiplier counts the adds before it.", &"pitch_rack"),
		],
	}


## The numbers the v0.3 pages quote, from the rules' own constants.
static func _pitch_numbers(config: ExpeditionConfig) -> Dictionary:
	if config == null:
		config = load("res://resources/expedition/expedition_config.tres")
	var act_names: PackedStringArray = []
	for a in config.acts:
		act_names.append((a as ActDefinition).display_name)
	var cp: Dictionary = PitchCardLibrary.PRUE_PRICES
	var gp: Dictionary = PitchGear.PRUE_PRICES
	return {
		"acts": _join(act_names),
		"hand": PitchRunner.HAND_SIZE,
		"stamina": PitchRunner.STAMINA,
		"flow_step": PitchRunner.FLOW_STEP,
		"fingertips": PitchRunner.FINGERTIPS_GRIP,
		"band_mult": PitchDefinition.BAND_MULT,
		"escalate": roundi(PitchDefinition.escalate_default * 100.0),
		"serac": UIStyle.mult_text(PitchDefinition.SERAC_MULT),
		"rack": PitchGear.RACK_SIZE,
		"max_grip": ExpeditionState.PITCH_MAX_GRIP,
		"camp_heal": roundi(ExpeditionState.PITCH_CAMP_HEAL * 100.0),
		"cache_heal": roundi(ExpeditionState.PITCH_CACHE_HEAL * 100.0),
		"cache_supplies": config.supply_cache_supplies,
		"act_camp": roundi(ExpeditionState.PITCH_ACT_CAMP_SHARE * 100.0),
		"card_prices": [int(cp.common), int(cp.uncommon), int(cp.rare)],
		"gear_prices": [int(gp.common), int(gp.uncommon), int(gp.rare)],
		"above_dmg": roundi(ExpeditionState.ABOVE_DMG * 100.0),
		"above_camp": ExpeditionState.ABOVE_CAMP_EVERY,
	}


## How many tips the guided climb has in all (for the game being played).
static func tip_count(config: ExpeditionConfig = null) -> int:
	var total := 0
	var all := lessons(config)
	for id in all:
		total += (all[id] as Array).size()
	return total


static func _page(id: StringName, title: String, lead: String, points: Array) -> Dictionary:
	return {"id": id, "title": title, "lead": lead, "points": PackedStringArray(points)}


static func _tip(title: String, text: String, focus: StringName, picture: StringName = &"") -> Dictionary:
	return {"title": title, "text": text, "focus": focus, "picture": picture}


## A tip's painted picture (Forge's TUT1 to TUT3), from
## assets/ui/tutorial/<picture>.webp, or null: the tip then shows text only.
static func tip_picture(tip: Dictionary) -> Texture2D:
	var name := StringName(tip.get("picture", &""))
	if name == &"":
		return null
	return ArtSlots.texture(TIP_PICTURE_FOLDER, [name])


## The numbers the text quotes, from the config and the game's constants.
static func _numbers(config: ExpeditionConfig) -> Dictionary:
	if config == null:
		config = load("res://resources/expedition/expedition_config.tres")
	var act_names: PackedStringArray = []
	var slips: PackedStringArray = []
	for i in config.acts.size():
		var a: ActDefinition = config.acts[i]
		act_names.append(a.display_name)
		slips.append("%s %d" % ["Act " + ["I", "II", "III", "IV", "V"][mini(i, 4)], a.slip_grip])
	return {
		"acts": _join(act_names),
		"slips": _join(slips),
		"trail": config.trail_stamina,
		"camp_grip": config.rest_camp_grip,
		"camp_stamina": config.rest_camp_stamina,
		"cache_supplies": config.supply_cache_supplies,
		"cache_grip": config.supply_cache_grip,
		"cache_stamina": config.supply_cache_stamina,
		"perfect": ClimbResolver.PERFECT_BONUS_POINTS,
		"hand": PlayerDeck.HAND_SIZE,
		"plays": DecisionWindow.MAX_PLAYS,
		"techniques": PlayerDeck.MAX_TECHNIQUES,
		"actives": PlayerDeck.MAX_ACTIVES,
		"offered": RewardGenerator.CARDS_OFFERED,
		"price_common": TraderStock.CARD_PRICES[0],
		"price_uncommon": TraderStock.CARD_PRICES[1],
		"price_rare": TraderStock.CARD_PRICES[2],
		"meal": TraderStock.MEAL_PRICE,
		"meal_grip": TraderStock.MEAL_GRIP,
		"meal_stamina": TraderStock.MEAL_STAMINA,
	}


## "a, b and c".
static func _join(parts: PackedStringArray) -> String:
	if parts.size() <= 1:
		return "".join(parts)
	return ", ".join(parts.slice(0, parts.size() - 1)) + " and " + parts[parts.size() - 1]
