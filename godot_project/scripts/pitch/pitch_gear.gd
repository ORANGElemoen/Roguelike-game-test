class_name PitchGear
extends RefCounted
## Gear: run-long pieces on the rack (up to RACK_SIZE). On every move they
## fire left to right, so order matters: an add after a multiplier is worth
## less than an add before it.
##
## fx fields:
##   add            metres added to every move
##   first_add      metres added to the first move each turn
##   flow_plus      extra Flow per move
##   tag_mult       [tag, x] multiplies moves of that hold type
##   low_grip_mult  multiplies moves while Grip is below 40%
##   per_pitch_mult multiplies moves by 1 + this x pitches topped this run
##   mult           multiplies every move
##   storm_stamina  +1 Stamina from turn 3 on
##   keep_brace     Brace carries between turns
##   draw_plus      draw this many more cards each turn
##   sent_supplies  Supplies per 10 m past the top
##   start_pace     Pace at the start of every pitch
##   low_grip_add   metres added to every move while Grip is below half
##   chain_add      metres added per move already played this turn

## What Prue charges for gear, by rarity, in Supplies.
const PRUE_PRICES := {&"common": 90, &"uncommon": 120, &"rare": 160}
const RACK_SIZE := 5

var id: StringName
var title: String
var text: String
var rarity: StringName = &"common"
var fx: Dictionary = {}
var flavour: String = ""

static var _all: Dictionary = {}


static func all() -> Dictionary:
	if _all.is_empty():
		for g in _build():
			_all[g.id] = g
	return _all


static func get_gear(id: StringName) -> PitchGear:
	return all().get(id)


static func _g(id: StringName, title: String, rarity: StringName, fx: Dictionary, text: String, flavour: String = "") -> PitchGear:
	var g := PitchGear.new()
	g.id = id
	g.title = title
	g.rarity = rarity
	g.fx = fx
	g.text = text
	g.flavour = flavour
	return g


## True when this gear multiplies (so the usual best spot is after the adds).
func is_multiplier() -> bool:
	return fx.has("tag_mult") or fx.has("mult") or fx.has("low_grip_mult") or fx.has("per_pitch_mult")


static func _build() -> Array[PitchGear]:
	return [
		_g(&"chalk_bag", "Chalk Bag", &"common", {"add": 2}, "+2 m on every move.", "Kevin's big brother."),
		_g(&"old_cams", "Old Cams", &"common", {"first_add": 5}, "+5 m on the first move each turn."),
		_g(&"prusik_knot", "Prusik Knot", &"uncommon", {"flow_plus": 0.25}, "Every move raises Flow by 0.25 more."),
		_g(&"crimp_tape", "Crimp Tape", &"common", {"tag_mult": [&"crimp", 1.5]}, "Crimp moves x1.5."),
		_g(&"jug_gloves", "Jug Gloves", &"common", {"tag_mult": [&"jug", 1.5]}, "Jug moves x1.5."),
		_g(&"sticky_rubber", "Sticky Rubber", &"common", {"tag_mult": [&"dyno", 1.75]}, "Dyno moves x1.75."),
		_g(&"summiteers_watch", "Summiteer's Watch", &"uncommon", {"storm_stamina": 1}, "From turn 3 of a pitch, +1 Stamina each turn.", "It ticks louder when the weather turns."),
		_g(&"belay_plate", "Belay Plate", &"rare", {"keep_brace": true}, "Brace carries between turns."),
		_g(&"nanas_rope", "Nana June's Rope", &"uncommon", {"low_grip_mult": 1.5}, "Moves x1.5 while your Grip is below 40%.", "Older than Jeff, and stronger."),
		_g(&"tally_stick", "Tally Stick", &"rare", {"per_pitch_mult": 0.08}, "Moves x(1 + 0.08 for every pitch topped this run).", "Old Tally keeps score. So can you."),
		_g(&"headlamp", "Headlamp", &"uncommon", {"draw_plus": 1}, "Draw 1 more card each turn."),
		_g(&"ice_axe", "Ice Axe", &"uncommon", {"mult": 1.3}, "Every move x1.3."),
		# v0.3 batch 2 (step 20): one piece for each of the three builds that had none.
		_g(&"camp_stove", "Camp Stove", &"common", {"start_pace": 2}, "Start every pitch with Pace 2.", "A hot brew before the first move."),
		_g(&"torn_mitts", "Torn Mitts", &"common", {"low_grip_add": 4}, "+4 m on every move while your Grip is below half.", "Fingers out, and colder for it."),
		_g(&"worry_beads", "Worry Beads", &"uncommon", {"chain_add": 2}, "+2 m on every move for each move already played this turn.", "Mags counts them when the weather turns."),
		_g(&"summit_flag", "Summit Flag", &"common", {"sent_supplies": 3}, "+3 Supplies for every 10 m you climb past the top."),
	]
