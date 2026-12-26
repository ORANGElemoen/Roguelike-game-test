class_name LoreText
extends RefCounted
## The game's story in words (see documentation/LORE.md): Jeff Morrow climbs
## Old Tally, a mountain that keeps score, to bring back his Nana June's
## memories, one summit register page per grade.
##
## Every line of lore that a screen shows lives here, so the story reads the
## same everywhere and can be edited in one place. Presentation only: the
## simulation never reads any of it.

## The game's name (Orange's pick, 22 Dec 2026), and as the menu shows it.
const TITLE := "Summit Tally"
const GAME_TITLE := "SUMMIT TALLY"

## Over the title on the main menu.
const TAGLINE := "A MOUNTAIN THAT KEEPS SCORE"

## Main menu subtitle for Progress.
const PROGRESS_SUBTITLE := "The tally board and June's pages"

## The trader's screen.
const TRADER_TITLE := "PRUE AND BISCUIT"
const TRADER_GREETING := "Prue: \"Money's no use on a ledge, but a tin of beans is.\""
## What Prue says at her stall (polish item 7, 23 Dec 2026), by moment. Each
## line's voice file is voice/prue/prue_<moment>_<nn> (VOICE_SCRIPT.md).
## The sale is always "a mistake", and she always makes it anyway.
const PRUE_LINES := {
	&"greet": [
		"Money's no use on a ledge, but a tin of beans is.",
		"June's boy! Grandson? Grandson. My mum sold her first crampons. Have a look.",
		"Biscuit carried all this up from the inn. Make it worth his while.",
		"Everything's priced fair. Except the sale. The sale's a mistake.",
		"You look like a man who's lost a glove. I've no gloves. I've got cards.",
		"Mind Biscuit's feet and he'll mind yours.",
	],
	&"sale": [
		"That price is a mistake. Don't tell Biscuit.",
		"Half that and I'll regret it all the way down.",
		"Take it before I come to my senses.",
	],
	&"buy": [
		"Good choice. June would have haggled, mind.",
		"Pleasure. Biscuit says thank you. He doesn't, but he would.",
		"Sold. Keep it dry.",
		"That'll see you up the next pitch.",
	],
	&"meal": [
		"Stew's hot, spoon's clean. Mostly.",
		"Eat it all. The mountain won't wait, but it'll pause for stew.",
	],
	&"sharpen": [
		"There. Filed it the way my mum filed June's crampons.",
		"Sharper than it was. Don't cut yourself, I don't do plasters.",
	],
	&"broke": [
		"Bit short there, love. Come back with more tins.",
		"Not enough Supplies. I'm a trader, not a charity. Mostly.",
		"Biscuit says no credit, and I never argue with a mule.",
	],
	&"leave": [
		"Mind how you go. And mind the snow bridges.",
		"Biscuit will miss you. He won't show it.",
		"Same time next mountain.",
	],
}
const MEAL_TITLE := "PRUE'S STEW"

## End screen titles.
const SUMMIT_TITLE := "SUMMIT REACHED"
const FALL_TITLE := "SENT DOWN"

## Why the run ended, in ExpeditionState.end_reason.
const SUMMIT_REASON := "You reached the top of Old Tally and signed the summit register."
const FALL_REASON := "Sent down from %s. %s"

## What Mags says when Jeff wakes on the inn's doorstep, by the act he
## fell in (index 0 to 2). One is picked by the run's seed.
const MAGS_FALL_LINES := [
	[
		"Mags: \"Morning. Everyone's first time on the Buttress goes like that. Tea's on.\"",
		"Mags: \"Loose rock? Have an answer for it before it gets there, love.\"",
		"Mags: \"Don't name anything up there. You'll get attached.\"",
	],
	[
		"Mags: \"Seracs?\" Jeff: \"Seracs.\" Mags pours the tea.",
		"Mags: \"Answer the Icefall as it comes, calmly. Arthur's words, not mine.\"",
		"Mags: \"The glacier lies. Always has. Drink your tea.\"",
	],
	[
		"Mags: \"So close you could see the register. Get some sleep.\"",
		"Mags: \"The ridge throws everyone off once. June too, if you can believe it.\"",
		"Mags: \"Thin air does that. You'll get there.\"",
	],
]

## On the end screen after a summit.
const SUMMIT_LINE := "Jeff: \"Hello, Nana.\""

## The toast at a supply cache: many are June's old tins.
const CACHE_NAME := "One of June's juniper tins"

## The toast when a new mountain starts.
const NEW_MOUNTAIN := "Old Tally moved in the night (seed %d). Choose your first route."

## One line for each act, shown when you make camp and look up at the next one.
const ACT_INTROS := [
	"The Lower Slopes: warm sandstone and pines, the part that pretends to be friendly.",
	"The Glacier: blue, white and very loud. The snow bridges lie.",
	"Summit Ridge: thin as a bread knife. The register is at the top.",
]

## The year June wrote each grade's page in the register (grade 0 to 8).
const PAGE_YEARS := [1966, 1968, 1971, 1974, 1977, 1984, 1987, 1989, 1990]

## Who gave each starting kit, under its description.
const KIT_ORIGINS := {
	&"starter": "Nana June's watch, and the pack Mags shoved at you on your first morning.",
	&"alpinist": "Dez's old light-and-fast rack, left for you after the Buttress.",
	&"traders_purse": "Prue put you on her loyalty scheme: less kit, more credit.",
	&"big_wall": "A heavy, safe rack from Kasia and the Apex lot, once they stopped laughing at your boots.",
}

## Who hands over each milestone's reward, added to its unlock message.
const MILESTONE_GIFTS := {
	&"clear_act_1": "Dez left you their old rack.",
	&"finish_3_runs": "Mags took a rope down from the inn's beams: \"You'll want this more than I do.\"",
	&"visit_5_traders": "Prue has put you on her loyalty scheme.",
	&"upgrade_a_card": "You found it written in the margin of the register's inside cover.",
	&"clear_act_2": "Hennie gave you a pair of Grandad Arthur's crampons. He never used them.",
	&"climb_25_sections": "Kasia and the Apex lot have stopped laughing at your boots.",
	&"score_goal": "The mountain left it on the tally board, in its own chalk.",
	&"summit": "It's how June climbed in 1966.",
	&"summit_grade_3": "June remembers enough to teach it again.",
}

## A line of story on cards that have one, shown in the card's tooltip.
## Keyed by the card's id; "+" versions and copies share their card's line.
const CARD_FLAVOUR := {
	&"summiteers_watch": "Nana's. Cracked glass. Still ticking.",
	&"calculated_risk": "\"Look up first. Have a plan before it gets there.\" June, to Jeff, aged nine.",
	&"chalk_up": "Kevin the chalk bag, doing his one job.",
	&"dynamic_climber": "The hum, part one: stop thinking.",
	&"flow_state": "The hum, part two: \"The mountain likes a climber who hums.\"",
	&"climbing_rhythm": "Like carrying a full cup of tea up the stairs without looking at it.",
	&"steady_breathing": "Hennie breathes like this when he chops wood. He never seems tired.",
	&"second_wind": "\"A slip's not a fall. A slip is just yours.\" June, 1977.",
	&"nerves_of_steel": "By Grade 8 Jeff is the same man. He's just stopped looking down.",
	&"hazard_reader": "The mountain asks a question. Answer it.",
	&"precision_footwork": "His foot found the edge without him looking.",
	&"quick_thinking": "Gerald is faster. Gerald is always faster.",
	&"bold_line": "Climb your own line. June would approve, probably.",
	&"unstoppable_pace": "How June climbed in 1966.",
	&"crux_master": "June remembers enough to teach it again.",
	&"emergency_supplies": "A dented tin with a juniper sprig on the lid.",
	&"adrenaline_rush": "\"No, no, I meant to do that.\"",
	&"last_push": "The mountain watches the last moves more closely than anything else.",
	&"chalk_pause": "\"Just going to sit here and be a person for a minute.\"",
	&"deep_breath": "Thin air or not, breathe.",
	&"rest_step": "One step, one breath. The pace Hennie walks to the woodpile.",
	&"brace": "Answer it as it comes, calmly. Grandad Arthur's advice.",
	&"bolt_anchor": "Somebody fixed this here years ago. Somebody with manners.",
	&"dyno": "Like riding a bicycle downhill with no hands.",
	&"read_the_rock": "The rock always tells you what's coming. Usually just in time.",
	&"warm_up": "A few laps on June's practice boulder.",
	&"big_reach": "Margaret the ice axe would like it noted that she helped.",
	&"crimp_focus": "Written in the margin of the register's inside cover.",
	&"all_in": "Left on the tally board, in the mountain's own chalk.",
	&"approach_shoes": "The walk always feels shorter when somebody's waiting at home.",
	&"chalk_bag": "Kevin's bigger cousin.",
	&"guide_rope": "From the beams of the Sent-Down Inn. \"You'll want this more than I do.\"",
	&"precision_crampons": "Grandad Arthur's. Never used.",
	&"sticky_gloves": "Not Arthur's. Arthur's were worse.",
	&"trail_rations": "Prue's. She charges for them even when she says they're free.",
	&"dig_deep": "Nine times up the hardest mountain in the world. Some days it's all nerve.",
	&"pace_yourself": "Hennie's pace: slow to the woodpile, never tired at the top.",
	&"send_it": "The Apex lot say it before every move. Jeff says it once, quietly.",
	&"warm_hands": "Breathe into your fists. June's trick for cold mornings.",
	&"climbing_helmet": "A strip of tape inside it says: A slip's not a fall.",
	&"down_mittens": "Better than Arthur's gloves. Most things are.",
	&"insulated_boots": "No longer new. Jeff misses the price tag, a bit.",
	&"locking_carabiner": "Click, twist, click. Margaret the ice axe approves.",
	&"grit": "\"No, no, I meant to do that.\"",
	&"ice_in_the_veins": "The fewer fingers you can feel, the better you climb. Don't ask Jeff how.",
	&"mirror_move": "Watch June's old chalk marks. Do what she did.",
	&"patient_line": "\"The mountain lets you have this one.\"",
	&"pitch_by_pitch": "Keep your own tally. It never matches the mountain's.",
}

## What Mags says after a fall in act [param act] (0 to 2), picked by [param seed].
static func mags_fall_line(act: int, seed: int) -> String:
	var lines: Array = MAGS_FALL_LINES[clampi(act, 0, MAGS_FALL_LINES.size() - 1)]
	return lines[posmod(seed, lines.size())]


## The line under the end screen's reason.
static func end_line(won: bool, act: int, seed: int) -> String:
	return SUMMIT_LINE if won else mags_fall_line(act, seed)


## "June's page, 1968" for [param grade].
static func page_label(grade: int) -> String:
	return "June's page, %d" % PAGE_YEARS[clampi(grade, 0, PAGE_YEARS.size() - 1)]


## The act intro for act [param act], or "" past the last act.
static func act_intro(act: int) -> String:
	return ACT_INTROS[act] if act >= 0 and act < ACT_INTROS.size() else ""


## Where a starting kit came from, or "".
static func kit_origin(kit_id: StringName) -> String:
	return KIT_ORIGINS.get(kit_id, "")


## v0.3: who hands over the gear a card milestone opens (Unlocks.PITCH_GEAR).
const PITCH_MILESTONE_GIFTS := {
	&"finish_3_runs": "Mags took a headlamp down from the inn's hooks: \"You'll want this more than I do.\"",
	&"upgrade_a_card": "You found the knot drawn in the margin of the register's inside cover.",
	&"clear_act_2": "Hennie gave you Grandad Arthur's old watch. It still ticks louder when the weather turns.",
	&"score_goal": "The mountain left a flag on the tally board, beside your name.",
	&"summit": "It was tucked in the summit register's tin. June's notches are on it.",
	&"summit_grade_3": "June remembers enough to show you how to rig it.",
}


## Who hands over a milestone's reward, or "".
static func milestone_gift(milestone_id: StringName) -> String:
	if ExpeditionGame.use_pitch and PITCH_MILESTONE_GIFTS.has(milestone_id):
		return PITCH_MILESTONE_GIFTS[milestone_id]
	return MILESTONE_GIFTS.get(milestone_id, "")


## The card's own id without the "+" or copy suffix ("brace_plus@2" -> brace).
static func base_card_id(id: StringName) -> StringName:
	var s := String(id)
	var at := s.find("@")
	if at >= 0:
		s = s.substr(0, at)
	if s.ends_with("_plus"):
		s = s.substr(0, s.length() - 5)
	return StringName(s)


## The story line on [param card], or "".
static func card_flavour(card: CardDefinition) -> String:
	if card == null:
		return ""
	return CARD_FLAVOUR.get(base_card_id(card.id), "")


# ---- Story scenes (phase 2) -----------------------------------------------------------
## A panel is {"art": picture name in assets/ui/story, "text": caption,
## "kind": "panel" or "page", "heading": optional line above a page}.

## Before the first run: June's shoebox, then the Sent-Down Inn.
const OPENING := [
	{"art": &"opening_1_shoebox", "text": "Nana June raised Jeff in the cottage on Juniper Lane, with Old Tally filling the kitchen window. Sixty years ago she was the first person to climb it. This winter, at ninety-two, she looked out of her window and asked what the mountain was called."},
	{"art": &"opening_2_note", "text": "A week later a shoebox arrived from her solicitor. Inside was a note in her old handwriting: \"Jeffrey. The register's at the top. It's got me in it. Go and fetch me, would you? Mind the marmots. Love, Nana.\""},
	{"art": &"opening_3_watch", "text": "Under the note was her Summiteer's Watch: brass, cracked glass, sixty years of weather. When Jeff wound it, it began to tick, and out of the window the mountain seemed to turn, very slightly, towards the sound."},
	{"art": &"opening_4_inn_door", "text": "Jeff is thirty-six, works in the rates office and has never climbed anything. At the Sent-Down Inn, Mags looks at his new boots and the price tag on his jacket. \"That's June Morrow's watch,\" she says. \"Don't name anything up there. You'll get attached.\""},
]

## After a fall, before the end screen.
const SENT_DOWN := {"art": &"sent_down_doorstep", "text": "Old Tally doesn't kill anyone. It sends them down. Jeff wakes on the doorstep of the Sent-Down Inn with an empty pack and a bruise the shape of a handhold. The mountain has moved in the night. Jeff: \"Morning, Mags.\""}

## At the summit, the first time the register is opened, and every time after.
const REGISTER_FIRST := "At the top, a tin box painted red once is chained to an iron stake. Inside is a fat old notebook in plastic. The first page says, in a hand Jeff knows better than his own: \"Old Tally. Summit register. Sign in, mind your manners, and put the lid back on.\""
const REGISTER_AGAIN := "The red tin box, the iron stake, the old notebook. Jeff turns to the next blank page and waits. Slowly, a line of faded ink comes up through the paper."
## At the summit when this grade's page has already been read.
const REGISTER_NO_PAGE := "Jeff signs the register under Nana's name. No new page comes up today. The next one is a grade harder, the way she climbed it."
## Then, at Juniper House.
## After the last page (Grade 8): chapter 12's ending, on Jeff's end page
## painting (assets/ui/story/ending_jeff_page).
const ENDING := "The next morning, Jeff walks into the Sent-Down Inn in boots that are no longer new and asks Mags whether the mountain moved in the night. \"It always moves,\" says Mags. On the tally board, beside his name, in the mountain's own chalk, there is a new mark: a little sprig of juniper. Jeff winds the watch, shoulders his pack and goes to write his own page.\n\nThe end of the beginning."
const READING := "The next afternoon, at Juniper House, Jeff reads the page to Nana June with the window open and the mountain filling it."

## June's register pages, by grade (0 to 8), in her words.
const PAGES := [
	"1966. J. Morrow. Not bad. Next time, harder.\n\nI've been sat up here an hour and I don't want to go down. Arty will say I'm showing off. I say I'm just getting started. A raven came and sat on the box while I ate my sandwich, cheese and pickle, and we shared it, and he didn't say thank you. The sun's coming up over the whole range. Arty's at the bottom with the kettle on. Here's what the summit looks like at sunrise, in case whoever reads this ever wondered.",
	"1968. The mountain expects more of me now. Every pitch wants a bigger tally. I've learned to keep the hum going from one move to the next, like carrying a full cup of tea up the stairs without looking at it. Don't think. Hum.",
	"1971. Started in the cold with my hands half shut. Arty knitted me gloves so bad they stick to everything. I wore them to the top. We're getting married in the spring, at the hut under the Icefall. He's doing the stew. God help us all.",
	"1974. Lily's a year old. Short walks between the pitches this time, hardly a rest, because the walk always feels shorter when somebody's waiting at home. I climbed this one for her, though she won't know it for years.",
	"1977. Missed what the mountain wanted on the top pitch and slid twenty metres. Stopped on a ledge with my fingers raw. Climbed back up and finished it. A slip's not a fall. A fall is the mountain's opinion. A slip is just yours, and you can change your mind.",
	"1984. Arty died this winter. The camps were cold, and there was nobody at the bottom keeping the kettle on. I climbed anyway, because it was the only thing that felt like him.",
	"1987. The mountain's giving me less now: thin caches, empty tins in the scree. So I've started leaving my own, with a sprig of juniper on the lid, and fixing ropes on the worst pitches. The mountain gives you less, so give more.",
	"1989. Lily's expecting. I've climbed through every storm the old thing could throw at me this year, hail like gravel and wind like a slammed door. I'd like to finish this before the baby's big enough to ask me to take him up.",
	"1990. Jeffrey.\n\nYou're reading this, so I've forgotten. My mum forgot everything in the end, and I always knew I would too. So I made a deal with the old thing. It keeps everything that's ever been climbed on it: that's what the tally is. I asked it to keep mine, and when they started to go, to bring them up here and hold them till you came to fetch them. It agreed, on its usual terms. Harder every time. It's a fair old mountain. It isn't kind.\n\nI didn't climb for the summit, love. I climbed because every time I came down, somebody was waiting with the kettle on. First Arty. Then your mum. Now you. You're four days old with a face like a cross potato, and you're the reason I don't need to come up here any more.\n\nSo take me down. Put the kettle on. And then, if you want, come back up and write your own.\n\nNot bad, Jeffrey. Not bad at all.",
]

## What Nana June says when Jeff reads her each page (grade 0 to 8).
const JUNE_REPLIES := [
	"She smiles at the raven, and says \"Cheese and pickle\" before he reads it. Then she looks out of the window for a long time. \"That's Old Tally, isn't it. I climbed that.\" She taps the cracked glass on his watch. \"Not bad. Next time, harder.\"",
	"She laughs out loud. \"Don't think, Jeffrey. Hum.\" It's the first time she's said his name like that in months.",
	"She tells him about the stew for twenty minutes without stopping. The nurses come in to see what the laughing is.",
	"That night Jeff phones his mum in Perth and reads her the page. Lily is quiet for a long time. \"She never told me she climbed it with me in mind.\"",
	"\"A slip's not a fall,\" Nana says, before he gets there. Jeff writes it on a strip of tape and sticks it inside his helmet.",
	"She doesn't cry. She holds his hand. \"I didn't want that one back.\" And then, after a while: \"I'm glad it's back.\"",
	"\"Have you been leaving them?\" she asks. \"The tins.\" Jeff says he has. She nods, very satisfied, and goes back to her crossword.",
	"\"The baby was you,\" she says. \"Did you work that out?\" Jeff had, on the summit, in a hailstorm, with the register under his jacket.",
	"She tells him all of it, from the start: the raven, the gloves, Grandad Arthur, the slip, the caches, the storms. She talks until the light goes orange on the lower slopes. \"Did you sign it?\" she asks. \"What did you write?\" \"Mostly 'here to fetch her'.\" She sighs. \"Go back and write a proper page.\"",
]


## The panels before the first run.
static func opening_panels() -> Array:
	return OPENING.duplicate(true)


## The panels at the summit for a run at [param grade]: the register, then
## June's page and Juniper House when the page is [param new_page]; a short
## note otherwise. [param first] is the first summit ever.
static func summit_panels(grade: int, new_page: bool, first: bool) -> Array:
	var g := clampi(grade, 0, PAGES.size() - 1)
	if not new_page:
		return [{"art": &"summit_register_reading", "text": REGISTER_NO_PAGE}]
	var panels := [
		{"art": &"summit_register_reading", "text": REGISTER_FIRST if first else REGISTER_AGAIN},
		page_panel(g),
		{"art": &"juniper_house_reading", "text": READING},
		reply_panel(g),
	]
	# The last page ends the story: Jeff goes to write his own.
	if g == PAGES.size() - 1:
		panels.append({"art": &"ending_jeff_page", "text": ENDING})
	return panels


## Nana June's reply after Jeff reads her a page. Its own painting is
## assets/ui/story/juniper_house_reply; until that is saved it shows the
## Reading to Nana painting (juniper_house_reading).
static func reply_panel(grade: int) -> Dictionary:
	var g := clampi(grade, 0, JUNE_REPLIES.size() - 1)
	return {"art": &"juniper_house_reply", "art_fallback": &"juniper_house_reading", "text": JUNE_REPLIES[g]}


## One of June's pages as a panel.
static func page_panel(grade: int) -> Dictionary:
	var g := clampi(grade, 0, PAGES.size() - 1)
	return {"kind": "page", "art": StringName("june_page_%d_%d" % [g, PAGE_YEARS[g]]), "heading": page_heading(g), "text": PAGES[g]}


## "Grade III · Short trails · 1974".
static func page_heading(grade: int) -> String:
	var g := clampi(grade, 0, PAGES.size() - 1)
	var name: String = DifficultyGrades.name_of(g)
	return ("%s · %d" % [name, PAGE_YEARS[g]]) if g == 0 else ("Grade %d · %s · %d" % [g, name, PAGE_YEARS[g]])


# ---- On the mountain (phase 3) ---------------------------------------------------------

## What Jeff says while he climbs, by moment. A line is picked by the move,
## so the same climb always says the same things.
const JEFF_LINES := {
	&"perfect": [
		"Oh! Oh, that was nice. Did you see that, Kevin?",
		"Feet first. Feet first. Yes!",
		"Nana would call that humming.",
		"Don't think. Hum.",
	],
	&"slip": [
		"No, no, I meant to do that.",
		"Sorry! Sorry, rock.",
		"A slip's not a fall. A slip's not a fall.",
		"I did not mean to do that.",
	],
	&"rest": [
		"Just going to sit here and be a person for a minute.",
		"Kevin, chalk. Thank you, Kevin.",
		"Lovely view. Terrible ledge.",
	],
	&"safe": [
		"The long way round. The mountain lets me have this one.",
		"Not today, loose rock.",
	],
	&"top": [
		"Up! Right. Next one.",
		"Got it. Don't look down. Too late.",
		"Thanks for the holds.",
	],
	&"summit": ["Hello, Nana."],
	# Animation pass (22 Dec 2026): a stumble at the top for a missed
	# points target, and the moment he comes off.
	&"missed": [
		"Up. Not pretty. The mountain noticed.",
		"That counts. My knees say it counts.",
		"Made it! Mostly. Ow.",
	],
	&"fall": [
		"Oh no. Oh no no no.",
		"Kevin! KEVIN!",
		"Not again!",
	],
}

## Before each act's major challenge (act index 0 to 2).
const JEFF_CRUX_LINES := [
	"Right. Look up first. Have a plan before it gets there.",
	"Answer it as it comes, calmly. Thanks, Grandad.",
	"The register's up there. Three moves at the top. Don't look down.",
]


## A greeting from each character you meet at an event (polish item 9),
## shown under the event's story and spoken by their voice. One per visit.
const EVENT_GREETINGS := {
	&"dez": [
		"Dez: \"Oh, it's you! Don't worry, I've only been stuck here an hour. Two, tops.\"",
		"Dez: \"June's boy! Grandson, sorry. Mind the ledge, it's got opinions.\"",
		"Dez: \"I came up to help a lad off this ledge. He's fine. I'm not.\"",
	],
	&"hennie": [
		"Hennie: \"Boots off at the door. Arthur's rule, not mine.\"",
		"Hennie: \"You'll be June's grandson. Sit. Stew first, questions after.\"",
		"Hennie: \"Arthur used to say the mountain's patient. Be more patient.\"",
	],
	&"kasia": [
		"Kasia: \"Smile, you're on the Apex channel! No? Fine. Want some chalk?\"",
		"Kasia: \"The accountant! We've got a bet on you. I said summit.\"",
		"Kasia: \"Drone's down, sponsor's furious, and you look like you need a map.\"",
	],
}


## The greeting for [param character] at an event, picked by [param n]
## ("" for characters without one).
static func event_greeting(character: StringName, n: int) -> String:
	var lines: Array = EVENT_GREETINGS.get(character, [])
	return lines[posmod(n, lines.size())] if not lines.is_empty() else ""


## Prue's line for [param moment] (a PRUE_LINES key), picked by [param n].
static func prue_line(moment: StringName, n: int) -> String:
	var lines: Array = PRUE_LINES.get(moment, [])
	return lines[posmod(n, lines.size())] if not lines.is_empty() else ""


## Jeff's line for [param moment] (a JEFF_LINES key), picked by [param n].
static func jeff_line(moment: StringName, n: int) -> String:
	var lines: Array = JEFF_LINES.get(moment, [])
	return lines[posmod(n, lines.size())] if not lines.is_empty() else ""


## Who you meet: a portrait (painted in assets/ui/portraits/<id>, else
## drawn) with a name plate.
const CHARACTERS := {
	&"prue": {"name": "PRUE", "coat": Color("8a5a2b"), "skin": Color("c98e5f"), "hat": true},
	&"dez": {"name": "DEZ", "coat": Color("3f7f8c"), "skin": Color("e0b08a"), "hat": false},
	&"hennie": {"name": "HENNIE", "coat": Color("5d4a3a"), "skin": Color("d9a07a"), "hat": true},
	&"gerald": {"name": "GERALD", "coat": Color("8b6a45"), "skin": Color("8b6a45"), "hat": false},
	&"kasia": {"name": "KASIA", "coat": Color("1f8a8a"), "skin": Color("e6bf9b"), "hat": false},
	&"june": {"name": "JUNE", "coat": Color("4d6b45"), "skin": Color("efe2c4"), "hat": false},
	&"mags": {"name": "MAGS", "coat": Color("5f6a70"), "skin": Color("b07c58"), "hat": false},
}

## Which character each map event belongs to ("june" is her crest).
const EVENT_CHARACTERS := {
	&"stranded_climber": &"dez",
	&"mountain_hut": &"hennie",
	&"abandoned_camp": &"gerald",
	&"other_expedition": &"kasia",
	&"buried_cache": &"june",
	&"fixed_rope": &"june",
	&"practice_boulder": &"june",
	&"ice_cave": &"june",
	&"gerald_revenge": &"gerald",
	&"biscuit_runs_off": &"prue",
	&"apex_drone": &"kasia",
	&"letter_in_tin": &"june",
	&"mags_old_route": &"mags",
}

## What someone says at one particular event (v0.2's new events), shown and
## spoken in place of the character's usual greeting. Voice ids are
## <speaker>_event_<event id> (VoiceLines). Jeff's lines here follow the
## Jeff's voice setting.
const EVENT_LINES := {
	&"gerald_revenge": ["jeff", "Jeff: \"That's my biscuit. That's my other biscuit. Gerald, that's Kevin!\""],
	&"biscuit_runs_off": ["prue", "Prue: \"Biscuit! You absolute pudding! Grab his halter, love, he likes you.\""],
	&"apex_drone": ["kasia", "Kasia: \"Is it still recording? Please tell me it's still recording.\""],
	&"letter_in_tin": ["jeff", "Jeff: \"That's Grandad's writing.\""],
	&"mags_old_route": ["jeff", "Jeff: \"'Left foot. No, the other left.' Thanks, Mags.\""],
}


## The line under an event's story: its own line if it has one
## (EVENT_LINES), else the met character's greeting ("" if none).
static func event_line(event_id: StringName, n: int) -> String:
	if EVENT_LINES.has(event_id):
		return String(EVENT_LINES[event_id][1])
	return event_greeting(event_character(event_id), n)


static func event_character(event_id: StringName) -> StringName:
	return EVENT_CHARACTERS.get(event_id, &"")


# ---- The morning at the inn (RunOpening, 24 Dec 2026) --------------------------------
## Before every run, Mags at the tally board says one line picked from what
## happened last time (documentation/RUN_OPENING.md). Each line has a voice
## id: voice/<speaker>/<id> (VoiceLines, VOICE_SCRIPT.md).

## The first run on a profile, after the prologue.
const MORNING_FIRST := "Your name's on the board now, love. Let's see how long it stays short."

## The first run at each grade (1 to 8), tied to June's page for it and
## naming that grade's v0.3 rule (DifficultyGrades.pitch_rules).
const MORNING_GRADE := [
	"",
	"Grade one. Thin air up there, so every hit lands a bit harder. Don't think. Hum.",
	"Grade two. Cold hands. June wore Arthur's awful gloves for this one.",
	"Grade three. Short rests. June did this one with a baby waiting at home. Sit down when you can, love.",
	"Grade four. Steeper pitches, every one a bit taller. A slip's not a fall, mind.",
	"Grade five. The camps are cold up there. Take the good flask.",
	"Grade six. The tins run thin. Leave something for whoever's next.",
	"Grade seven. Storm season. She climbed through every one of them, for you.",
	"Grade eight. Loose rock. Every hit bites a bit harder. Nobody but June has ever finished this one. Yet.",
]

## The morning after a summit that brought back a new page: Mags asks,
## Jeff answers with what Nana remembered (grade 0 to 8).
const MORNING_HOW_WAS_SHE := "How was she?"
const MORNING_PAGE_REPLIES := [
	"She remembered the sandwich. Cheese and pickle.",
	"She told me not to think. Just hum.",
	"Twenty minutes on Grandad's stew. The nurses came in to see.",
	"I rang Mum. She's going to ring Nana on Sunday.",
	"She tapped the watch and said a slip's not a fall.",
	"She said she's glad it's back.",
	"She asked if I'd been leaving tins. I have now.",
	"The baby in the page was me, Mags.",
	"She told me all of it. Then she said to go and write my own.",
]

## Run milestones: the run's number on the board.
const MORNING_RUNS := {
	10: "Ten lines on the board. June had ten by her second summer.",
	25: "Twenty-five. You're taking up half my board, love.",
	50: "Fifty. I'm going to need a bigger ladder.",
	100: "A hundred mornings. June would have liked you on that board.",
}
## Once Jeff has been sent down ten times (the lore's running joke).
const MORNING_CUSHION_FALLS := 10
const MORNING_CUSHION := "I've put a cushion out on the doorstep. Don't make me regret it."

## The first time a starting kit is taken out.
const MORNING_KITS := {
	&"alpinist": "That's Dez's old rack. They'll want it back, eventually.",
	&"traders_purse": "Prue's put you on credit. Never seen her do that for anyone.",
	&"big_wall": "The Apex lot's kit. Don't let them film you in it.",
}

## The morning after a fall, by the act he fell in (0 to 2).
const MORNING_AFTER_FALL := [
	[
		"Buttress again? Answer the rock before it lands.",
		"That bruise is coming along nicely. Off you go.",
		"Kevin's been dusted off. Try the Buttress again.",
	],
	[
		"Mind the snow bridges. They lied, and you believed them.",
		"The Icefall's still there. Calm, love. Point by point.",
		"Hennie says the stew's on, if you get that far.",
	],
	[
		"So close. The ridge will still be there today.",
		"Thin air yesterday. Breathe slower today.",
		"June came off that ridge once too. Up you get.",
	],
]

## The morning after a summit with no new page.
const MORNING_NO_PAGE := [
	"Same page as last time? The mountain wants harder.",
	"Signed the book and no new page. Go a grade up, love.",
	"Top of the mountain, and still no new page. Harder, she'd say.",
]

## Any other morning.
const MORNING_ANY := [
	"Tea first. Then the mountain.",
	"Got Kevin? Good. Off you go.",
	"The mountain's moved again. It always does.",
	"Mind the marmot. He's been at the bins.",
	"Fresh line on the board. Go and earn a number for it.",
	"Back before dark, or back on my doorstep. Tea either way.",
	"The board's watching, love. So's the mountain.",
	"Watch wound? Good. She'd want it ticking.",
	"Prue's on the glacier this week. Take some beans to trade.",
	"Pack's lighter than you think. So's the mountain, some days.",
]

## The watch panel (the full morning): Jeff winds the watch and the
## mountain shifts. %s is where the run starts and its weather.
const MORNING_WATCH := "Jeff winds Nana's watch, and out of the window the mountain turns towards the tick. Old Tally moved in the night. %s"
const MORNING_WEATHER := "On the %s today: %s."


## Every line of the morning, for the voice script: [{id, speaker, text, when}].
static func morning_lines() -> Array:
	var out: Array = []
	out.append({"id": "mags_morning_first", "speaker": "mags", "text": MORNING_FIRST, "when": "Morning at the inn: the first run on a profile"})
	for g in range(1, MORNING_GRADE.size()):
		out.append({"id": "mags_morning_grade_%d" % g, "speaker": "mags", "text": MORNING_GRADE[g], "when": "Morning at the inn: the first run at Grade %d" % g})
	out.append({"id": "mags_morning_how_was_she", "speaker": "mags", "text": MORNING_HOW_WAS_SHE, "when": "Morning at the inn: after a summit that brought a new page"})
	for g in MORNING_PAGE_REPLIES.size():
		out.append({"id": "jeff_morning_page_%d" % g, "speaker": "jeff", "text": MORNING_PAGE_REPLIES[g], "when": "Morning at the inn: Jeff answers Mags after reading the grade %d page" % g})
	for n in MORNING_RUNS:
		out.append({"id": "mags_morning_run_%d" % n, "speaker": "mags", "text": MORNING_RUNS[n], "when": "Morning at the inn: run %d" % n})
	out.append({"id": "mags_morning_cushion", "speaker": "mags", "text": MORNING_CUSHION, "when": "Morning at the inn: after the tenth fall"})
	for k in MORNING_KITS:
		out.append({"id": "mags_morning_kit_%s" % k, "speaker": "mags", "text": MORNING_KITS[k], "when": "Morning at the inn: the first run with the %s kit" % k})
	for a in MORNING_AFTER_FALL.size():
		for i in MORNING_AFTER_FALL[a].size():
			out.append({"id": "mags_morning_fall_act%d_%02d" % [a + 1, i + 1], "speaker": "mags", "text": MORNING_AFTER_FALL[a][i], "when": "Morning at the inn: after a fall in Act %d" % (a + 1)})
	for i in MORNING_NO_PAGE.size():
		out.append({"id": "mags_morning_no_page_%02d" % (i + 1), "speaker": "mags", "text": MORNING_NO_PAGE[i], "when": "Morning at the inn: after a summit with no new page"})
	for i in MORNING_ANY.size():
		out.append({"id": "mags_morning_any_%02d" % (i + 1), "speaker": "mags", "text": MORNING_ANY[i], "when": "Morning at the inn: any other morning"})
	return out
