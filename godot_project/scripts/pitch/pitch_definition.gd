class_name PitchDefinition
extends RefCounted
## One pitch: how tall it is, its three terrain bands, and the moves the
## mountain will make, turn by turn. Everything is fixed by the seed, so the
## climbing screen's previews are exact and a reload plays the same pitch.

const TAGS: Array[StringName] = [&"crimp", &"jug", &"dyno"]
const BAND_NAMES := {&"crimp": "Crimpy slab", &"jug": "Jug ledges", &"dyno": "Ice corner"}
## Act I's warm rock has no ice: its dyno band is a sandstone roof (26 Dec 2026).
const ACT_BAND_NAMES := {0: {&"dyno": "Overhang"}}
## Terrain bonus for a move whose hold type matches the band.
const BAND_MULT := 1.5
## A serac's hit is this many times the turn's hit.
const SERAC_MULT := 1.8
## The mountain's first hit on a pitch, low and high, by act.
const HIT_RANGES := [[4, 6], [5, 8], [7, 10]]

enum IntentKind { ROCKFALL, GUST, PUMP, SERAC, BLOCK, WHITEOUT }

## Each act's major challenge plays its own moves (playtest pick, 26 Dec
## 2026): [name, the moves in a line]. Read by the map and the pitch screen.
const CRUX_MOVES := [
	["The Old Buttress", "A loose block every third turn, pumped forearms between. No way round."],
	["The Great Icefall", "A serac every third turn, each bigger than the last, and bitter cold between."],
	["The Summit", "A cornice breaks every fourth turn, whiteouts hide your cards, and the ridge wind steals Stamina."],
]
## How much each serac on the Great Icefall grows on the one before.
const ICEFALL_SHIFT := 0.15

var height: float = 30.0
var bands: Array[StringName] = []
var act: int = 0
var is_crux: bool = false
var is_storm: bool = false
var title: String = "Pitch"
## Damage range per turn before the storm grows, and the growth per turn.
var dmg_lo: int = 4
var dmg_hi: int = 6
var escalate: float = 0.09
## How much harder the mountain hits each turn on new pitches (a balance
## knob the dashboard can set with --set=escalate=...).
static var escalate_default: float = 0.09
## Scales the mountain's first hit on every pitch (a balance knob the
## dashboard can set with --set=hits=...).
static var hit_scale: float = 0.9
var seed: int = 0
## Damage multiplier from the grade.
var grade_dmg: float = 1.0
## Flat Grip added to every hit (Grade 8 and Storm Front).
var hit_add: int = 0
## Pace the climber starts the pitch with (Free Solo: moving light).
var start_pace: int = 0
var _intents: Array[Dictionary] = []


static func make(p_height: float, p_act: int, p_seed: int, crux: bool = false, storm: bool = false) -> PitchDefinition:
	var p := PitchDefinition.new()
	p.height = p_height
	p.act = p_act
	p.seed = p_seed
	p.is_crux = crux
	p.is_storm = storm
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([p_seed, "bands"])
	for i in 3:
		p.bands.append(TAGS[rng.randi() % TAGS.size()])
	var ranges := HIT_RANGES
	var r: Array = ranges[clampi(p_act, 0, 2)]
	p.dmg_lo = r[0]
	p.dmg_hi = r[1]
	p.escalate = escalate_default
	return p


## The band at a height (0 = bottom band).
func band_index(h: float) -> int:
	return clampi(int(h / height * bands.size()), 0, bands.size() - 1)


func band_at(h: float) -> StringName:
	return bands[band_index(h)]


## The mountain's move on turn t (1-based): {kind, damage, stamina_down,
## pump, serac_in, text}. Cached so it's the same however often it's asked.
func intent(t: int) -> Dictionary:
	while _intents.size() < t:
		_intents.append(_roll(_intents.size() + 1))
	return _intents[t - 1]


func _roll(t: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "intent", t])
	var base := float(rng.randi_range(dmg_lo, dmg_hi))
	if is_crux:
		base = dmg_hi
	base *= hit_scale
	if is_storm:
		base *= 1.25
	var dmg := int(round(base * (1.0 + escalate * (t - 1)) * grade_dmg))
	if dmg > 0:
		dmg += hit_add
	if is_crux:
		return _crux_move(t, dmg)
	# Which kind: mostly rockfall; gusts and pump from Act I's later turns,
	# a serac warning on Act II and III pitches every fourth turn.
	var roll := rng.randf()
	var kind := IntentKind.ROCKFALL
	if t >= 2 and roll < 0.2:
		kind = IntentKind.GUST
	elif t >= 2 and roll < 0.32:
		kind = IntentKind.PUMP
	if act >= 1 and t % 4 == 3:
		kind = IntentKind.SERAC
	var out := {"kind": kind, "damage": dmg, "stamina_down": 0, "pump": 0}
	match kind:
		IntentKind.ROCKFALL:
			out.text = "Rockfall %d" % dmg
		IntentKind.GUST:
			out.damage = int(round(dmg * 0.7))
			out.stamina_down = 1
			out.text = "Gust %d, -1 Stamina next turn" % out.damage
		IntentKind.PUMP:
			out.damage = int(round(dmg * 0.6))
			out.pump = 1
			out.text = "Pump %d, adds a Pumped card" % out.damage
		IntentKind.SERAC:
			out.damage = int(round(dmg * SERAC_MULT))
			out.text = "Serac falls %d" % out.damage
	return out


## A major challenge's move on turn t: each act's crux has its own pattern
## (CRUX_MOVES), all of it shown ahead like any other move.
func _crux_move(t: int, dmg: int) -> Dictionary:
	var out := {"kind": IntentKind.ROCKFALL, "damage": dmg, "stamina_down": 0, "pump": 0, "draw_down": 0, "crux": true}
	match clampi(act, 0, 2):
		0:
			if t % 3 == 0:
				out.kind = IntentKind.BLOCK
				out.damage = int(round(dmg * 1.6))
				out.text = "Loose block %d" % out.damage
			elif t % 3 == 2:
				out.kind = IntentKind.PUMP
				out.damage = int(round(dmg * 0.6))
				out.pump = 2
				out.text = "Pumped forearms %d, adds 2 Pumped cards" % out.damage
		1:
			if t % 3 == 0:
				out.kind = IntentKind.SERAC
				out.damage = int(round(dmg * (SERAC_MULT + ICEFALL_SHIFT * (t / 3 - 1))))
				out.text = "Serac falls %d" % out.damage
			elif t % 3 == 2:
				out.kind = IntentKind.GUST
				out.damage = int(round(dmg * 0.7))
				out.stamina_down = 1
				out.text = "Bitter cold %d, -1 Stamina next turn" % out.damage
		_:
			if t % 4 == 0:
				out.kind = IntentKind.SERAC
				out.damage = int(round(dmg * SERAC_MULT))
				out.text = "Cornice breaks %d" % out.damage
			elif t % 4 == 2:
				out.kind = IntentKind.WHITEOUT
				out.damage = int(round(dmg * 0.6))
				out.draw_down = 1
				out.text = "Whiteout %d, draw 1 fewer next turn" % out.damage
			elif t >= 3:
				out.kind = IntentKind.GUST
				out.damage = int(round(dmg * 0.7))
				out.stamina_down = 1
				out.text = "Ridge wind %d, -1 Stamina next turn" % out.damage
	if not out.has("text"):
		out.text = "Rockfall %d" % out.damage
	return out


## True for the moves worth a warning two turns ahead (seracs, cornices
## and loose blocks: the big single hits).
static func is_big(it: Dictionary) -> bool:
	return int(it.get("kind", 0)) in [IntentKind.SERAC, IntentKind.BLOCK]


## The name of a major challenge's act, and its moves in a line.
static func crux_moves(p_act: int) -> Array:
	return CRUX_MOVES[clampi(p_act, 0, CRUX_MOVES.size() - 1)]


func band_name(i: int) -> String:
	var own: Dictionary = ACT_BAND_NAMES.get(act, {})
	return own.get(bands[i], BAND_NAMES.get(bands[i], "Rock"))


## Bands of the same rock next to each other, as stretches bottom up:
## [first band, last band] each. Two Crimpy slab bands in a row are one
## stretch of crimpy slab (the wall and the map show them as one).
func stretches() -> Array:
	var out: Array = []
	for i in bands.size():
		if not out.is_empty() and bands[out[-1][1]] == bands[i]:
			out[-1][1] = i
		else:
			out.append([i, i])
	return out


## Where a stretch sits on the pitch, for the map's list: "" for one band,
## else "whole pitch", "lower two thirds" or "upper two thirds".
func stretch_where(run: Array) -> String:
	var n: int = run[1] - run[0] + 1
	if n <= 1:
		return ""
	if n >= bands.size():
		return "whole pitch"
	return "lower two thirds" if run[0] == 0 else "upper two thirds"
