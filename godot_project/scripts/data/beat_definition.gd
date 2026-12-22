@tool
class_name BeatDefinition
extends Resource
## Data for one climbing beat: one significant movement or challenge
## (not a single hand or foot placement). Edit these in the Inspector.
##
## All numbers are prototype placeholders for balancing, not final values.

enum Kind {
	MOVEMENT = 0,
	REST = 1,
}

## What an unprepared hazard does (see "Hazard kinds" in DESIGN_DECISIONS.md).
## Every kind is a slip: no points, no Momentum, combo and multiplier reset.
## A ward or the safer route answers every kind the same way.
## Saved in .tres files: never renumber.
enum HazardKind {
	## Loses its damage in Grip (the original hazard).
	GRIP = 0,
	## Draining: loses its damage in Stamina. Missing Stamina is paid in Grip.
	DRAINING = 1,
	## Rattling: loses half its damage in Grip and all your Momentum.
	RATTLING = 2,
	## Numbing: loses half its damage in Grip and leaves you Numb: the next
	## NUMB_MOVES movements each cost a quarter of its damage in extra Grip.
	## A resting ledge clears Numb.
	NUMBING = 3,
}

## Movements a Numbing hazard makes Numb.
const NUMB_MOVES := 2

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var kind: Kind = Kind.MOVEMENT

@export_group("Movement")
## Difficult beats emit difficult_movement_succeeded on success.
@export var is_difficult: bool = false
## Dangerous manoeuvre (shown as a warning in previews; base_points reflect it).
@export var is_dangerous: bool = false
@export_range(0, 100) var stamina_cost: int = 0
@export_range(0, 100) var grip_cost: int = 0
@export var momentum_gain: int = 0
## Points before the score multiplier (doc table: normal 10, difficult 25,
## dangerous 75).
@export var base_points: int = 10
@export var can_be_perfect: bool = true
## Grip left after the move must be at least this for a Perfect movement.
@export_range(0, 100) var perfect_grip_threshold: int = 80

@export_group("Hazard")
@export var hazard_name: String = ""
## The hazard's damage if it is not avoided. 0 = no hazard on this beat.
## How the damage lands depends on [member hazard_kind].
@export_range(0, 100) var hazard_severity: int = 0
@export var hazard_kind: HazardKind = HazardKind.GRIP

@export_group("Rest")
@export_range(0, 100) var stamina_restore: int = 0
@export_range(0, 100) var grip_restore: int = 0


func has_hazard() -> bool:
	return kind == Kind.MOVEMENT and hazard_severity > 0


func is_rest() -> bool:
	return kind == Kind.REST


## The keyword for [member hazard_kind] ("" for a plain Grip hazard):
## Draining, Rattling or Numbing. Keyword tooltips use the same words.
static func hazard_kind_keyword(k: int) -> String:
	match k:
		HazardKind.DRAINING:
			return "Draining"
		HazardKind.RATTLING:
			return "Rattling"
		HazardKind.NUMBING:
			return "Numbing"
	return ""


func hazard_keyword() -> String:
	return BeatDefinition.hazard_kind_keyword(hazard_kind)


## Grip an unprepared hit takes straight away for [param damage].
static func hit_grip(k: int, damage: int) -> int:
	match k:
		HazardKind.DRAINING:
			return 0
		HazardKind.RATTLING, HazardKind.NUMBING:
			return int(ceil(damage / 2.0))
	return damage


## Extra Grip each Numb movement costs after a Numbing hit of [param damage].
static func numb_grip_for(damage: int) -> int:
	return maxi(1, roundi(damage / 4.0))


## What an unprepared hit does, as a short phrase: "lose 18 Grip",
## "lose 18 Stamina", "lose 9 Grip and all your Momentum",
## "lose 9 Grip and go Numb (+6 Grip on each of the next 2 moves)".
func hit_text(damage: int = -1) -> String:
	var d := hazard_severity if damage < 0 else damage
	match hazard_kind:
		HazardKind.DRAINING:
			return "lose %d Stamina" % d
		HazardKind.RATTLING:
			return "lose %d Grip and all your Momentum" % BeatDefinition.hit_grip(hazard_kind, d)
		HazardKind.NUMBING:
			return "lose %d Grip and go Numb (+%d Grip on each of the next %d moves)" % [BeatDefinition.hit_grip(hazard_kind, d), BeatDefinition.numb_grip_for(d), NUMB_MOVES]
	return "lose %d Grip" % d


## Short chip text: "-18 Grip", "-18 Stamina", "-9 Grip, Momentum",
## "-9 Grip, Numb". [param damage] -1 = the beat's own severity.
func hit_short(damage: int = -1) -> String:
	var d := hazard_severity if damage < 0 else damage
	match hazard_kind:
		HazardKind.DRAINING:
			return "-%d Stamina" % d
		HazardKind.RATTLING:
			return "-%d Grip, Momentum" % BeatDefinition.hit_grip(hazard_kind, d)
		HazardKind.NUMBING:
			return "-%d Grip, Numb" % BeatDefinition.hit_grip(hazard_kind, d)
	return "-%d Grip" % d


## About how much Grip an unprepared hit costs in the end (for danger
## labels): Draining counts half, Numbing counts its Numb moves too.
func hazard_grip_risk() -> int:
	if not has_hazard():
		return 0
	match hazard_kind:
		HazardKind.DRAINING:
			return roundi(hazard_severity * 0.5)
		HazardKind.RATTLING:
			return BeatDefinition.hit_grip(hazard_kind, hazard_severity)
		HazardKind.NUMBING:
			return BeatDefinition.hit_grip(hazard_kind, hazard_severity) + NUMB_MOVES * BeatDefinition.numb_grip_for(hazard_severity)
	return hazard_severity


## One-line preview for the route screen / debug panel.
func summary() -> String:
	if is_rest():
		return "%s (rest: +%d Stamina, +%d Grip)" % [display_name, stamina_restore, grip_restore]
	var tags: PackedStringArray = []
	if is_difficult:
		tags.append("difficult")
	if is_dangerous:
		tags.append("dangerous")
	if has_hazard():
		var kw := hazard_keyword()
		tags.append("hazard: %s%s %s" % [hazard_name, " (%s)" % kw if kw != "" else "", hit_short()])
	var tag_text := "" if tags.is_empty() else " [%s]" % ", ".join(tags)
	return "%s%s: -%d Stamina, -%d Grip, %d pts" % [display_name, tag_text, stamina_cost, grip_cost, base_points]
