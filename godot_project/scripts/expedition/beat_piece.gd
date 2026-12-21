@tool
class_name BeatPiece
extends Resource
## One reusable building block for generated climbing sections: a template
## beat plus the roles it can fill in a SectionPattern and the terrain it
## belongs to. The EncounterGenerator copies the beat and scales its numbers
## for the act, the row and the weather, so the template itself never changes.
##
## Add a new move to every future expedition by adding one BeatPiece to the
## ExpeditionConfig's pieces list (Inspector), no code needed.

## Bit flags: a piece can fill several roles.
enum Role {
	OPENER = 1,  ## Easy start; builds Momentum.
	BUILD = 2,   ## Ordinary or difficult moves in the middle.
	HAZARD = 4,  ## Has a hazard (opens a decision window before it).
	REST = 8,    ## A resting ledge (opens a decision window after it).
	CRUX = 16,   ## The hardest move of the section.
	FINISH = 32, ## The last move: a strong score opportunity.
}

@export var beat: BeatDefinition
@export_flags("Opener", "Build", "Hazard", "Rest", "Crux", "Finish") var roles: int = Role.BUILD
## Matches ActDefinition.terrain ("rock", "ice", "ridge").
@export var terrain: StringName = &"rock"
## Relative chance of being picked among pieces that fit a slot.
@export var weight: float = 1.0
## Not used before this act (0 = Act I).
@export_range(0, 2) var min_act: int = 0


func fits(role: int, terrain_id: StringName, act_index: int) -> bool:
	return beat != null and (roles & role) != 0 and terrain == terrain_id and act_index >= min_act
