@tool
class_name SectionPattern
extends Resource
## The shape of a generated climbing section: an ordered list of slots, each
## a BeatPiece.Role. The generator fills every slot with a piece of the act's
## terrain, so one pattern gives many different sections.
##
## Example "Steady line": Opener, Build, Hazard, Rest, Finish.

enum Kind {
	CLIMB = 1,
	TECHNICAL = 2,
	CRUX = 4,
}

@export var id: StringName
## For the docs and the debug output only.
@export var display_name: String = ""
## BeatPiece.Role values in climbing order.
@export var slots: PackedInt32Array = PackedInt32Array()
## Which route points this pattern can be used for.
@export_flags("Climb", "Technical", "Crux") var kinds: int = Kind.CLIMB
@export var weight: float = 1.0
