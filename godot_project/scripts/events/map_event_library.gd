class_name MapEventLibrary
extends RefCounted
## Every map event in the game (see "Map events" in DESIGN_DECISIONS.md).
## Each is a short story with two or three choices. Add an event here and
## the map generator starts using it; the numbers are all PROPOSAL.
##
## Outcome fields: grip, stamina, supplies, max_grip, score,
## gain_card_rarity (0 common, 1 uncommon, 2 rare), gain_card_kind,
## upgrade_card, lose_card. Text placeholders: {gain}, {upgrade},
## {upgraded}, {lose}.

const ACT_I := 0
const ACT_II := 1
const ACT_III := 2

static var _all: Array[MapEventDefinition] = []


static func all() -> Array[MapEventDefinition]:
	if _all.is_empty():
		_all = _build()
	return _all


static func get_event(id: StringName) -> MapEventDefinition:
	for e in all():
		if e.id == id:
			return e
	return null


static func for_act(act: int) -> Array[MapEventDefinition]:
	var out: Array[MapEventDefinition] = []
	for e in all():
		if e.fits_act(act):
			out.append(e)
	return out


static func _event(id: StringName, title: String, art: StringName, acts: Array[int], story: String, choices: Array[MapEventChoice]) -> MapEventDefinition:
	var e := MapEventDefinition.new()
	e.id = id
	e.title = title
	e.art = art
	e.acts = acts
	e.story = story
	e.choices = choices
	return e


static func _build() -> Array[MapEventDefinition]:
	var C := MapEventChoice
	var list: Array[MapEventDefinition] = []

	list.append(_event(&"storm", "The Storm Rolls In", &"storm", [],
		"Old Tally is in a temper. Black cloud pours over the ridge and the first hail stings your knuckles. You have minutes to decide.",
		[
			C.make("Dig in and wait it out", {"grip": 5, "stamina": -30},
				"You wedge into a crack and let it blow over, apologising to the rock. Your hands rest, but the cold gets into your bones."),
			C.gamble("Race the storm to the next ledge", 0.6,
				{"score": 400, "stamina": 10}, "You beat the storm by a rope length and top out grinning. \"Did you see that, Kevin?\"",
				{"grip": -18}, "The hail catches you on open rock. You hang on, barely, and say a word Nana wouldn't like."),
			C.make("Turn back and take the long way", {"stamina": -15},
				"A slow detour, but you stay dry. The mountain lets you have this one."),
		]))

	list.append(_event(&"stranded_climber", "A Stranded Climber", &"climber", [],
		"Dez sits on a ledge with a taped ankle and an empty pack, waving you over. Stranded again. Neither of you is surprised, and both of you are.",
		[
			C.make("Share your food (15 Supplies)", {"supplies": -15, "gain_card_rarity": 1},
				"Dez digs a spare card out of the bottom of their pack: {gain}. \"Pay it forward,\" they say.", 15),
			C.make("Help them down to their team", {"stamina": -35, "supplies": 45},
				"It's a long haul down and back up, but Dez's team pays you well in supplies."),
			C.make("Leave them your whistle and climb on", {},
				"You promise to send word to the next camp. Dez is already helping somebody else."),
		]))

	list.append(_event(&"buried_cache", "A Half-Buried Cache", &"cache", [],
		"A rusted tin pokes out of the scree, its lid stamped with a juniper sprig: one of Nana June's caches, left for whoever came next.",
		[
			C.make("Dig it out", {"stamina": -15, "supplies": 35},
				"Ten minutes of digging and the tin is yours: dry food and spare chalk, packed decades ago."),
			C.gamble("Prise open the sealed lid", 0.5,
				{"gain_card_rarity": 2}, "Inside, wrapped in oilcloth the way June wrapped everything: {gain}.",
				{"grip": -12, "supplies": 15}, "The lid snaps and slices your palm. A few supplies spill out, and a note that just says: Careful."),
			C.make("Leave it be", {},
				"You leave it for whoever comes after you. June would."),
		]))

	list.append(_event(&"fixed_rope", "An Old Fixed Rope", &"rope", [ACT_I, ACT_II],
		"Someone fixed a rope up this pitch years ago, on a brass hook stamped with a juniper sprig. Nobody had the manners to take it down. It's frayed, but it would save a lot of effort.",
		[
			C.gamble("Haul up on the rope", 0.7,
				{"stamina": 25, "score": 200}, "It holds. Nana tied a good knot. You're up in no time.",
				{"grip": -20}, "Halfway up it gives. You catch the rock with torn fingertips."),
			C.make("Clip in and climb beside it", {"stamina": -15, "score": 150},
				"Slower, but clean and safe."),
			C.make("Ignore it", {},
				"You climb your own line. June would approve, probably."),
		]))

	list.append(_event(&"mountain_hut", "A Mountain Hut", &"hut", [ACT_II, ACT_III],
		"Smoke curls from Hennie's stone hut under the cliff. He looks you up and down and puts the kettle on before you ask.",
		[
			C.make("Pay for a bed and a meal (35 Supplies)", {"supplies": -35, "grip": 25, "stamina": 45},
				"Hennie's stew and a real bed. You wake up a new climber.", 35),
			C.make("Chop wood for a meal", {"stamina": -20, "grip": 15},
				"An hour at the woodpile earns you a bowl of soup and one of Grandad Arthur's sayings."),
			C.make("Sleep in the woodshed", {"stamina": 25},
				"Cold and draughty, but out of the wind. Hennie pretends he didn't notice."),
		]))

	list.append(_event(&"abandoned_camp", "An Abandoned Camp", &"camp", [],
		"A torn tent flaps on the ledge. Whoever camped here left in a hurry and left their kit behind. Something inside rustles.",
		[
			C.make("Mend your kit with their spares", {"stamina": -20, "upgrade_card": true},
				"An afternoon of stitching and filing. {upgrade} becomes {upgraded}."),
			C.make("Take their gear", {"gain_card_rarity": 0, "gain_card_kind": MapEventOutcome.CardKind.EQUIPMENT},
				"It's worn but sound: {gain}."),
			C.gamble("Search the tent", 0.5,
				{"supplies": 40}, "Under the sleeping mat: a full food bag.",
				{"grip": -15}, "Something in the tent wasn't abandoned. Gerald the marmot bites your hand and bolts with your biscuits."),
		]))

	list.append(_event(&"practice_boulder", "A Practice Boulder", &"boulder", [ACT_I, ACT_II],
		"A boulder by the trail is covered in old chalk marks, and some of the handprints are very old: June practised here. A good place to drill a move until it's second nature.",
		[
			C.make("Drill one move until it sticks", {"stamina": -30, "upgrade_card": true},
				"After the twentieth go it feels easy. {upgrade} becomes {upgraded}."),
			C.make("Warm up on the easy side", {"grip": 8, "stamina": -15},
				"A few easy laps on June's boulder loosen your fingers."),
			C.make("Rest against it", {"stamina": 20},
				"You sit in the sun with your back against it, the way she must have."),
		]))

	list.append(_event(&"cairn", "The Old Cairn", &"cairn", [],
		"A tall cairn marks the trail. Climbers leave a stone for luck, and sometimes an offering. The mountain is watching your manners.",
		[
			C.make("Add a stone for luck", {"max_grip": 5, "grip": 5},
				"You feel steadier. Your maximum Grip goes up by 5."),
			C.make("Take the offering", {"supplies": 40, "max_grip": -5},
				"You pocket the supplies. It feels like the mountain noticed. Your maximum Grip goes down by 5."),
			C.make("Walk on", {},
				"You touch the top stone and keep going."),
		]))

	list.append(_event(&"other_expedition", "Another Expedition", &"climber", [],
		"Kasia and the Apex lot are resting on the trail in their matching jackets, a drone buzzing overhead. They're keen to trade, and slightly embarrassed about it.",
		[
			C.make("Swap a card", {"lose_card": true, "gain_card_rarity": 1},
				"You hand over {lose} and get {gain} in return. Kasia insists it's a fair swap."),
			C.make("Buy their spare chalk (25 Supplies)", {"supplies": -25, "grip": 20},
				"Fresh, sponsored chalk. Dry hands.", 25),
			C.make("Share a brew and swap route notes", {"stamina": 15, "score": 100},
				"They tell you which holds are loose up ahead, and film you drinking your tea."),
		]))

	list.append(_event(&"ice_cave", "An Ice Cave", &"cave", [ACT_II],
		"A blue cave opens in the glacier, humming faintly, just the way Nana described it at bedtime. Something glints deep inside.",
		[
			C.make("Shelter in the mouth", {"stamina": 30},
				"You brew tea in the mouth of the cave and listen to it hum."),
			C.gamble("Explore deep inside", 0.5,
				{"gain_card_rarity": 2}, "Frozen into the wall, a tin with a juniper sprig on the lid: {gain}.",
				{"grip": -15, "stamina": -10}, "The floor turns to a slide of ice and you go down it on your back, shouting."),
			C.make("Keep moving", {},
				"Caves can wait. The register can't."),
		]))

	list.append(_event(&"snow_bridge", "A Snow Bridge", &"crevasse", [ACT_II, ACT_III],
		"The trail crosses a crevasse on a bridge of old snow. The glacier lies, and this bridge looks like it's lying. Going round would take an hour.",
		[
			C.gamble("Cross quickly", 0.65,
				{"score": 300}, "Light feet. The bridge holds, this time.",
				{"grip": -20}, "A leg punches through. You claw your way out."),
			C.make("Go the long way round", {"stamina": -25},
				"An hour's slog, but solid ground the whole way."),
		]))

	list.append(_event(&"high_view", "The View from the Ridge", &"view", [ACT_III],
		"The clouds part and the whole range lies below you. Far down is a scatter of roofs: Tallyford, and somewhere in it, Nana's window. For a moment, the mountain feels kind.",
		[
			C.make("Sit a while", {"grip": 20},
				"Your hands stop shaking."),
			C.make("Sketch the route ahead", {"score": 500},
				"You spot a cleaner line to the top."),
			C.make("Push on while the light is good", {"stamina": 30},
				"You make good time in the calm. The register is waiting."),
		]))
	# ---- v0.2: five new story events (polish item 21, from the lore bible) ----
	list.append(_event(&"gerald_revenge", "Gerald's Revenge", &"camp", [ACT_I],
		"Your pack is open and your biscuits are gone. On a boulder above the trail, Gerald the marmot is eating them one at a time, looking straight at you. He has also got Kevin.",
		[
			C.make("Swap him your lunch for Kevin (10 Supplies)", {"supplies": -10, "grip": 10},
				"Gerald takes the lunch, thinks it over and drops Kevin at your feet. Kevin is dusty but fine, and your hands are dry again.", 10),
			C.gamble("Chase him up the boulder", 0.5,
				{"supplies": 30, "score": 200}, "You corner him in a crack and he drops the lot: your biscuits, Kevin and somebody else's chocolate. You have never beaten Gerald before.",
				{"grip": -15, "stamina": -10}, "He bites the same hand as last time. Kevin is last seen heading uphill, then thrown back down out of spite."),
			C.make("Let him have them", {"stamina": 10},
				"You finish your tea while he finishes your biscuits, then write it in the notebook: Gerald, one more."),
		]))

	list.append(_event(&"biscuit_runs_off", "Biscuit Runs Off", &"climber", [ACT_I, ACT_II],
		"A mule clatters past you at a trot, bell ringing and saddlebags flapping. It's Biscuit, Prue's mule. Far down the trail, Prue is running after him with a halter.",
		[
			C.make("Catch Biscuit and walk him back", {"stamina": -25, "gain_card_rarity": 1},
				"It takes a while and most of an apple. Prue says it's a mistake to give you {gain} for nothing, then gives it to you anyway."),
			C.gamble("Grab a saddlebag as he passes", 0.5,
				{"supplies": 40}, "A bag of tins comes off in your hand. \"Keep it,\" Prue shouts. \"Call it a sale!\"",
				{"grip": -15}, "Biscuit doesn't stop. You go ten metres along the trail on your stomach before you let go."),
			C.make("Point Prue the right way", {"supplies": 10},
				"Prue thanks you with a tin of beans, then charges you for the spoon."),
		]))

	list.append(_event(&"apex_drone", "The Apex Drone Crashes", &"climber", [ACT_II, ACT_III],
		"A whine, a crunch, and the Apex expedition's camera drone lands in the snow at your feet, one propeller still spinning. Up the slope, Kasia is waving both arms.",
		[
			C.make("Carry it back up to Kasia", {"stamina": -25, "gain_card_rarity": 1},
				"Kasia is so relieved she gives you {gain} from the sponsor's crate, and makes you say the sponsor's name to camera."),
			C.gamble("Fix it with tape and a bootlace", 0.6,
				{"score": 400}, "It flies! It films you all the way up the next pitch, and the Apex channel calls it the Accountant's comeback.",
				{"stamina": -20, "grip": -5}, "It flies about a metre, then into a rock. Kasia films that instead."),
			C.make("Leave it for her team", {},
				"Her team will be down for it soon. You climb on before anyone asks you to do a piece to camera."),
		]))

	list.append(_event(&"letter_in_tin", "A Letter in a Tin", &"cache", [],
		"Wedged in a crack is a small tin with a juniper sprig on the lid. There's no food inside, just an envelope addressed in careful capitals: TO JUNE, AT THE TOP. It's Grandad Arthur's handwriting. It was never delivered.",
		[
			C.make("Read it", {"grip": 15},
				"It's about the kettle, and the stew, and how proud he is of her. You read it twice, and your hands stop shaking."),
			C.make("Carry it up to the register", {"stamina": -15, "score": 300},
				"You tuck it inside your jacket, next to the watch. Nana should have this too. The mountain seems to approve."),
			C.make("Put the lid back on", {},
				"Some letters are only for the person they're addressed to. You put it back the way you found it."),
		]))

	list.append(_event(&"mags_old_route", "Mags's Old Route", &"rope", [ACT_I, ACT_II],
		"Rusty old bolts lead off the trail up a line nobody uses any more, each one with a small chalk M beside it. It's Mags's old route, from before she and the mountain agreed to see other people. Her chalk notes are still on the rock.",
		[
			C.gamble("Follow her line", 0.65,
				{"score": 350, "stamina": 15}, "Her notes are rude and completely right. You top out ahead of time.",
				{"grip": -18}, "One bolt has a note beside it that just says NOT THIS ONE. You read it a moment too late."),
			C.make("Copy her notes into your notebook", {"stamina": -20, "upgrade_card": true},
				"An hour of squinting at old chalk. {upgrade} becomes {upgraded}."),
			C.make("Stick to the trail", {},
				"You'll ask her about it over tea. She won't tell you."),
		]))
	return list
