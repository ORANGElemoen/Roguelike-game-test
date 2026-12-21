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
## Grip lost if the hazard is not avoided. 0 = no hazard on this beat.
@export_range(0, 100) var hazard_severity: int = 0

@export_group("Rest")
@export_range(0, 100) var stamina_restore: int = 0
@export_range(0, 100) var grip_restore: int = 0


func has_hazard() -> bool:
	return kind == Kind.MOVEMENT and hazard_severity > 0


func is_rest() -> bool:
	return kind == Kind.REST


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
		tags.append("hazard: %s -%d Grip" % [hazard_name, hazard_severity])
	var tag_text := "" if tags.is_empty() else " [%s]" % ", ".join(tags)
	return "%s%s: -%d Stamina, -%d Grip, %d pts" % [display_name, tag_text, stamina_cost, grip_cost, base_points]
