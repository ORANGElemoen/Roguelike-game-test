@tool
class_name ExpeditionConfig
extends Resource
## Everything an expedition is generated from: the three acts, the section
## patterns, the library of beat pieces, and the numbers for camps and caches.
## One resource (resources/expedition/expedition_config.tres), edited in the
## Inspector. Same config + same seed = the same mountain.

@export var acts: Array[ActDefinition] = []
@export var patterns: Array[SectionPattern] = []
@export var pieces: Array[BeatPiece] = []

@export_group("Start")
@export var start_grip: int = 100
@export var start_stamina: int = 100

@export_group("Between sections")
## PROPOSAL: the walk to the next route point restores this much Stamina
## (Grip does not recover on the trail). Without it a run drains Stamina
## faster than camps can refill it, and missing Stamina is paid in Grip.
## Balance pass 21 Dec 2026: 20 → 10; back to 20 with the points targets
## (the points target rule), whose slips now do the wearing down.
@export var trail_stamina: int = 20

@export_group("Rest camp")
@export var rest_camp_grip: int = 30
@export var rest_camp_stamina: int = 60

@export_group("Supply cache")
## PROPOSAL: a cache gives Supplies (decision 16; spent in shops later) and
## a smaller top-up of both resources than a rest camp.
@export var supply_cache_supplies: int = 20
@export var supply_cache_grip: int = 15
@export var supply_cache_stamina: int = 30

@export_group("Generated sections")
## Completion points multiplier for technical climbs and the act's crux.
@export var technical_points_scale: float = 1.4
@export var technical_hazard_add: int = 4
@export var crux_points_scale: float = 2.5
## Major challenges (see "Major challenges" in DESIGN_DECISIONS.md): added to
## every crux hazard on top of the act's and the weather's.
@export var crux_hazard_add: int = 4
## A crux's test climb answers every hazard (as a careful player would) and
## starts from the act's test Grip and Stamina plus this. Before the crux
## rules it ignored hazards and started 20 higher, so cruxes almost never
## killed.
@export var crux_test_bonus: int = 15
## How many times the generator rebuilds a section that fails its test climb.
@export_range(1, 20) var max_attempts: int = 10
