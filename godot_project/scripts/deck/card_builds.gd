class_name CardBuilds
extends RefCounted
## The four builds of the builds plan (Stage 3, 24 Dec 2026): each turns one
## resource into points or into another resource, like a Slay the Spire
## archetype. A card belongs to at most one build; its card face says which.
##
## Leaning: once you own a build's key card, one of the three cards in each
## reward comes from that build, so a build you start is one you can find
## more of (see RewardGenerator.draw_cards). With key cards of two builds,
## the one you have more of leads; a tie leans nowhere.

const IRON_GRIP := &"iron_grip_build"
const LONG_HAUL := &"long_haul_build"
const THE_HUM := &"the_hum_build"
const ON_THE_EDGE := &"on_the_edge_build"

## In menu order. "key": the cards that start the lean (the build's own new
## cards, and for The Hum the Momentum spenders). "cards": every card in it.
const BUILDS := {
	IRON_GRIP: {
		"name": "Iron Grip",
		"pitch": "Stay above 70 Grip and spend the extra for points.",
		"key": [&"iron_grip", &"white_knuckles", &"death_grip", &"shake_out"],
		"cards": [&"iron_grip", &"white_knuckles", &"death_grip", &"shake_out", &"chalk_up", &"chalk_bag"],
	},
	LONG_HAUL: {
		"name": "Long Haul",
		"pitch": "Keep a big Stamina tank and spend it on Grip and multiplier.",
		"key": [&"long_haul", &"second_lungs", &"grind", &"big_push"],
		"cards": [&"long_haul", &"second_lungs", &"grind", &"big_push", &"approach_shoes", &"steady_breathing", &"crimp_focus"],
	},
	THE_HUM: {
		"name": "The Hum",
		"pitch": "Build Momentum, spend it on multiplier, bank the rest as Grip.",
		"key": [&"ride_it_out", &"unstoppable_pace", &"send_it", &"all_in"],
		"cards": [&"ride_it_out", &"unstoppable_pace", &"send_it", &"all_in", &"flow_state", &"dynamic_climber", &"quick_thinking"],
	},
	ON_THE_EDGE: {
		"name": "On the Edge",
		"pitch": "Climb with low Grip for a huge multiplier.",
		"key": [&"hanging_on", &"let_go", &"nerves_of_steel", &"ice_in_the_veins"],
		"cards": [&"hanging_on", &"let_go", &"nerves_of_steel", &"ice_in_the_veins", &"grit", &"sticky_gloves", &"climbing_helmet"],
	},
}


## The build [param card] belongs to (its "+" version and copies too), or &"".
static func build_of(card: CardDefinition) -> StringName:
	if card == null:
		return &""
	var f := card.family_id()
	for b: StringName in BUILDS:
		if (BUILDS[b].cards as Array).has(f):
			return b
	return &""


static func name_of(build: StringName) -> String:
	return String(BUILDS[build].name) if BUILDS.has(build) else ""


## True when [param card] belongs to [param build].
static func in_build(card: CardDefinition, build: StringName) -> bool:
	return build != &"" and build_of(card) == build


## How many of [param build]'s key cards [param deck] owns (copies count).
static func key_count(deck: PlayerDeck, build: StringName) -> int:
	if deck == null or not BUILDS.has(build):
		return 0
	var keys: Array = BUILDS[build].key
	var n := 0
	for c in deck.owned:
		if keys.has(c.family_id()):
			n += 1
	return n


## The build rewards lean toward for [param deck], or &"" (see the top).
static func leading(deck: PlayerDeck) -> StringName:
	var best := &""
	var best_n := 0
	var tie := false
	for b: StringName in BUILDS:
		var n := key_count(deck, b)
		if n > best_n:
			best = b
			best_n = n
			tie = false
		elif n == best_n and n > 0:
			tie = true
	return &"" if tie else best
