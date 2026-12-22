@tool
class_name MapEventDefinition
extends Resource
## A map event: the "?" stop on the route map. A short story and two or
## three choices (see "Map events" in DESIGN_DECISIONS.md). The library of
## events is MapEventLibrary.

@export var id: StringName
@export var title: String = ""
@export_multiline var story: String = ""
## Acts it can appear in (0 = Act I). Empty = every act.
@export var acts: Array[int] = []
## Which code-drawn picture the event screen shows (EventArt).
@export var art: StringName = &"storm"
@export var choices: Array[MapEventChoice] = []


func fits_act(act: int) -> bool:
	return acts.is_empty() or acts.has(act)
