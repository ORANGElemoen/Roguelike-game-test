class_name PitchCardLibrary
extends RefCounted
## Every card of the v0.3 climb. Numbers are first-pass values from the
## prototype simulator (see documentation/V0_3_PITCH.md); balance them here.
##
## fx fields (all optional):
##   m            metres a move gains before Pace, Flow, terrain and gear
##   hits         a move lands this many times (each hit scores on its own)
##   m_from_brace metres added per point of Brace you hold
##   m_if_brace   metres added if you hold any Brace
##   m_per_move   metres added per move already played this turn
##   m_per_missing metres added per point of Grip below your maximum
##   edge_double  a move's metres x2 while Grip is below half
##   flow_add     extra Flow after this move
##   brace        Brace gained (blocks the mountain's next hit)
##   brace_mult   multiply your Brace
##   brace_missing Brace gained = this share of your missing Grip
##   draw         cards drawn
##   heal         Grip healed
##   self_grip    Grip lost (never your last point)
##   stamina      Stamina gained now
##   stamina_next Stamina gained at the start of next turn
##   pace         Pace gained (every move after gains this many metres)
##   per_move_bonus metres every later move gains this turn
##   m_per_flow   metres added per 0.25 of Flow above x1
##   brace_per_move Brace gained per move already played this turn
##   stamina_per_missing +1 Stamina per this many Grip below your maximum
##   pace_from_brace Pace +1 per this many Brace you hold
##   exhaust      the card is gone for the rest of the pitch once played
## Powers (last the pitch): brace_per_turn, pace_per_turn, keep_brace,
##   flow_step, edge_mult, pace_double.

## What Prue charges for a card, by rarity, in Supplies.
const PRUE_PRICES := {&"common": 50, &"uncommon": 75, &"rare": 110}
const K := PitchCard.Kind

static var _rows: Dictionary = {}


static func rows() -> Dictionary:
	if _rows.is_empty():
		for r in _build():
			_rows[r.id] = r
	return _rows


static func make(id: StringName, plus: bool = false) -> PitchCard:
	var r: Dictionary = rows().get(id, {})
	if r.is_empty():
		push_error("PitchCardLibrary: no card %s" % id)
		return null
	return PitchCard.from_row(r, plus)


## A deck key is "id" or "id+".
static func from_key(key: String) -> PitchCard:
	var plus := key.ends_with("+")
	return make(StringName(key.trim_suffix("+")), plus)


static func ids_by(filter: Callable) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in rows():
		if filter.call(rows()[id]):
			out.append(id)
	return out


## Cards rewards and traders can offer (no starters, no status cards).
static func reward_pool() -> Array[StringName]:
	return ids_by(func(r: Dictionary) -> bool: return r.get("rarity", &"common") in [&"common", &"uncommon", &"rare"])


const STARTER_DECK: Array[String] = ["reach", "reach", "reach", "pull_up", "pull_up", "chalk_up", "chalk_up", "chalk_up", "chalk_up", "dyno"]

## Each kit swaps one Chalk Up for its build's first card.
const KIT_CARD := {&"grip": "clip_in", &"hum": "flash", &"haul": "warm_up", &"edge": "run_it_out"}


## What each starting kit is in a v0.3 run, for Choose your climb.
const KIT_TEXT := {
	&"starter": "Ten plain cards: Reach and Pull Up to climb, Chalk Up to Brace, one big Dyno. No build yet, so the first rewards decide where it goes.",
	&"alpinist": "Light and fast. Flash takes a Chalk Up's place: it climbs, raises Flow and Braces 5. Leans to The Hum: chain moves in one turn and ride Flow.",
	&"big_wall": "Heavy and steady. Warm Up takes a Chalk Up's place. Leans to Long Haul: build Pace early and every move after it climbs further.",
	&"traders_purse": "The plain ten cards and a purse of %d Supplies for Prue's stall: buy the build you want instead of waiting for it.",
}


## The kit's v0.3 deck as [[card id, copies], ...] in deck order, its kit card first.
static func starter_counts(kit: StringName) -> Array:
	var out: Array = []
	var seen := {}
	var deck := starter_deck(ExpeditionState.KIT_BUILDS.get(kit, &""))
	var kit_card: String = KIT_CARD.get(ExpeditionState.KIT_BUILDS.get(kit, &""), "")
	if kit_card != "":
		deck.erase(kit_card)
		out.append([StringName(kit_card), 1])
	for k in deck:
		if seen.has(k):
			out[seen[k]][1] += 1
		else:
			seen[k] = out.size()
			out.append([StringName(k), 1])
	return out


static func starter_deck(kit: StringName = &"") -> Array[String]:
	var d: Array[String] = STARTER_DECK.duplicate()
	if KIT_CARD.has(kit):
		d.erase("chalk_up")
		d.append(KIT_CARD[kit])
	return d


static func _c(id: StringName, title: String, kind: int, cost: int, build: StringName, rarity: StringName, tag: StringName, fx: Dictionary, text: String, flavour: String = "", up: Dictionary = {}) -> Dictionary:
	return {"id": id, "title": title, "kind": kind, "cost": cost, "build": build, "rarity": rarity, "tag": tag, "fx": fx, "text": text, "flavour": flavour, "up": up}


static func _build() -> Array[Dictionary]:
	var L: Array[Dictionary] = []
	# --- starter
	L.append(_c(&"reach", "Reach", K.MOVE, 1, &"start", &"basic", &"crimp", {"m": 4}, "Climb {m} m.", "Jeff's oldest move, and still his best one."))
	L.append(_c(&"pull_up", "Pull Up", K.MOVE, 1, &"start", &"basic", &"jug", {"m": 4}, "Climb {m} m."))
	L.append(_c(&"chalk_up", "Chalk Up", K.SKILL, 1, &"start", &"basic", &"", {"brace": 5}, "Brace {brace}.", "Kevin the chalk bag never runs dry."))
	L.append(_c(&"dyno", "Dyno", K.MOVE, 2, &"start", &"basic", &"dyno", {"m": 10}, "Climb {m} m."))
	# --- any build
	L.append(_c(&"smear", "Smear", K.MOVE, 0, &"any", &"common", &"crimp", {"m": 2}, "Climb {m} m."))
	L.append(_c(&"heel_hook", "Heel Hook", K.MOVE, 1, &"any", &"common", &"jug", {"m": 3, "brace": 4}, "Climb {m} m. Brace {brace}."))
	L.append(_c(&"lunge", "Lunge", K.MOVE, 1, &"any", &"common", &"dyno", {"m": 7, "self_grip": 2}, "Climb {m} m. Lose {self_grip} Grip."))
	L.append(_c(&"shake_out", "Shake Out", K.SKILL, 1, &"any", &"common", &"", {"heal": 5, "exhaust": true}, "Heal {heal} Grip. Gone for this pitch."))
	L.append(_c(&"read_the_route", "Read the Route", K.SKILL, 1, &"any", &"common", &"", {"draw": 2}, "Draw {draw} cards."))
	L.append(_c(&"rest_step", "Rest Step", K.SKILL, 1, &"any", &"common", &"", {"brace": 3, "stamina_next": 1}, "Brace {brace}. Next turn, +{stamina_next} Stamina."))
	# --- Iron Grip: Brace into metres
	L.append(_c(&"clip_in", "Clip In", K.SKILL, 1, &"grip", &"common", &"", {"brace": 9}, "Brace {brace}."))
	L.append(_c(&"body_weight", "Body Weight", K.MOVE, 1, &"grip", &"common", &"jug", {"m": 2, "m_from_brace": 1.5}, "Climb {m} m, plus {m_from_brace} m for each Brace you hold.", "", {"m_from_brace": 2.0}))
	L.append(_c(&"mantle", "Mantle", K.MOVE, 1, &"grip", &"common", &"jug", {"m": 4, "m_if_brace": 5}, "Climb {m} m, {m_if_brace} more if you hold Brace."))
	L.append(_c(&"lock_off", "Lock Off", K.SKILL, 1, &"grip", &"uncommon", &"", {"brace_mult": 2, "draw": 1}, "Double your Brace. Draw {draw}.", "", {"cost": 0}))
	L.append(_c(&"belay", "Belay", K.POWER, 1, &"grip", &"uncommon", &"", {"brace_per_turn": 4}, "Every turn this pitch: Brace {brace_per_turn}."))
	# v0.3 batch 2 (step 20): Brace into Pace, a bridge to Long Haul.
	L.append(_c(&"plant_your_feet", "Plant Your Feet", K.SKILL, 0, &"grip", &"uncommon", &"", {"pace_from_brace": 3}, "Pace +1 for every {pace_from_brace} Brace you hold.", "Heavy boots, heavy pack, one step at a time.", {"pace_from_brace": 2}))
	L.append(_c(&"iron_will", "Iron Will", K.POWER, 2, &"grip", &"rare", &"", {"keep_brace": true}, "Brace no longer clears between turns this pitch.", "", {"cost": 1}))
	# --- The Hum: chain many moves in one turn
	L.append(_c(&"quick_feet", "Quick Feet", K.MOVE, 0, &"hum", &"common", &"crimp", {"m": 2, "draw": 1}, "Climb {m} m. Draw {draw}."))
	L.append(_c(&"flash", "Flash", K.MOVE, 1, &"hum", &"common", &"crimp", {"m": 3, "flow_add": 0.5, "brace": 5}, "Climb {m} m. Flow +{flow_add}. Brace {brace}."))
	# Step 21: Flash Brace 3 to 5 and this card 1 to 0 Stamina, as careful Hum
	# decks fell on the cruxes (was upgraded to cost 0; now to draw 3).
	L.append(_c(&"find_the_rhythm", "Find the Rhythm", K.SKILL, 0, &"hum", &"common", &"", {"draw": 2}, "Draw {draw} cards.", "", {"draw": 3}))
	L.append(_c(&"in_the_zone", "In the Zone", K.SKILL, 1, &"hum", &"uncommon", &"", {"per_move_bonus": 2}, "Every move this turn climbs {per_move_bonus} m more."))
	L.append(_c(&"send_it", "Send It", K.MOVE, 2, &"hum", &"uncommon", &"dyno", {"m_per_move": 4}, "Climb {m_per_move} m for each move already played this turn."))
	L.append(_c(&"second_wind", "Second Wind", K.SKILL, 0, &"hum", &"uncommon", &"", {"stamina": 2, "exhaust": true}, "+{stamina} Stamina. Gone for this pitch.", "", {"stamina": 3}))
	# v0.3 batch 2 (step 20): Brace at the end of a chain, metres from Flow.
	L.append(_c(&"tick_marks", "Tick Marks", K.SKILL, 0, &"hum", &"common", &"", {"brace": 2, "brace_per_move": 3, "draw": 1}, "Brace {brace}, plus {brace_per_move} for each move already played this turn. Draw {draw}.", "Chalk on every hold, so the hands know the way.", {"brace_per_move": 4}))
	L.append(_c(&"crescendo", "Crescendo", K.MOVE, 1, &"hum", &"uncommon", &"crimp", {"m": 3, "m_per_flow": 3}, "Climb {m} m, plus {m_per_flow} m for every 0.25 Flow above x1.", "", {"m_per_flow": 4}))
	L.append(_c(&"flow_state", "Flow State", K.POWER, 1, &"hum", &"rare", &"", {"flow_step": 0.25}, "Each move this pitch raises Flow by {flow_step} more.", "", {"flow_step": 0.5}))
	# --- Long Haul: build Pace, cash it in
	L.append(_c(&"warm_up", "Warm Up", K.SKILL, 1, &"haul", &"common", &"", {"pace": 3}, "Pace +{pace}."))
	L.append(_c(&"steady", "Steady", K.MOVE, 1, &"haul", &"common", &"crimp", {"m": 4, "brace": 4}, "Climb {m} m. Brace {brace}."))
	L.append(_c(&"grind", "Grind", K.SKILL, 1, &"haul", &"common", &"", {"pace": 3, "self_grip": 3}, "Pace +{pace}. Lose {self_grip} Grip.", "", {"pace": 5}))
	# v0.3 batch 2 (step 20): a move that builds Pace as it climbs.
	L.append(_c(&"fixed_line", "Fixed Line", K.MOVE, 1, &"haul", &"common", &"jug", {"pace": 2, "m": 4}, "Pace +{pace}, then climb {m} m.", "Clip it once, and every trip up is quicker.", {"pace": 3}))
	L.append(_c(&"big_wall", "Big Wall", K.MOVE, 3, &"haul", &"uncommon", &"jug", {"m": 8, "hits": 3}, "Climb {m} m, {hits} times."))
	# Was "Train" (2 Stamina, Pace +3 from the next turn on): rarely worth it,
	# and the camp's Train shared its name. BALANCE_V0_3.md step 18.
	L.append(_c(&"train", "Pace Yourself", K.POWER, 1, &"haul", &"uncommon", &"", {"pace": 3, "pace_per_turn": 3}, "Pace +{pace} now, and +{pace_per_turn} every turn this pitch.", "", {"pace": 4, "pace_per_turn": 4}))
	L.append(_c(&"haul_bag", "Haul Bag", K.POWER, 1, &"haul", &"rare", &"", {"pace_double": true}, "Double your Pace, and every Pace you gain this pitch.", "", {"cost": 0}))
	# --- On the Edge: low Grip, big multiplier
	L.append(_c(&"run_it_out", "Run It Out", K.MOVE, 1, &"edge", &"common", &"dyno", {"m": 10, "self_grip": 4}, "Climb {m} m. Lose {self_grip} Grip.", "", {"m": 14, "self_grip": 3}))
	L.append(_c(&"let_go", "Let Go", K.SKILL, 0, &"edge", &"common", &"", {"self_grip": 4, "stamina": 2, "draw": 2}, "Lose {self_grip} Grip. +{stamina} Stamina. Draw {draw}.", "", {"self_grip": 2}))
	L.append(_c(&"hang_tough", "Hang Tough", K.SKILL, 1, &"edge", &"common", &"", {"brace": 3, "brace_missing": 0.5}, "Brace {brace}, plus half the Grip you're missing.", "", {"cost": 0}))
	L.append(_c(&"commit", "Commit", K.MOVE, 2, &"edge", &"uncommon", &"dyno", {"m": 9, "edge_double": true}, "Climb {m} m. Double it while your Grip is below half."))
	L.append(_c(&"nerve", "Nerve", K.POWER, 1, &"edge", &"uncommon", &"", {"edge_mult": true}, "This pitch, moves gain more the lower your Grip: up to x2 at 0.", "", {"cost": 0}))
	# v0.3 batch 2 (step 20): Stamina from the Grip you've spent.
	L.append(_c(&"dig_deep", "Dig Deep", K.SKILL, 0, &"edge", &"uncommon", &"", {"stamina": 1, "stamina_per_missing": 6, "draw": 1, "exhaust": true}, "+{stamina} Stamina, and +1 more for every {stamina_per_missing} Grip you're missing. Draw {draw}. Gone for this pitch.", "", {"stamina_per_missing": 4}))
	L.append(_c(&"fingertip_dance", "Fingertip Dance", K.MOVE, 1, &"edge", &"rare", &"crimp", {"m": 3, "m_per_missing": 0.5}, "Climb {m} m, plus {m_per_missing} m for each Grip you're missing.", "", {"m_per_missing": 0.8}))
	# --- status
	L.append(_c(&"pumped", "Pumped", K.STATUS, 0, &"status", &"status", &"", {}, "Can't be played. Your forearms are burning. Goes when the pitch ends."))
	return L
