@tool
class_name DeckPreset
extends Resource
## A starting deck (decision 32): four techniques, one equipment item and
## two active cards, set by the starting speciality. Specialities (decision
## 33) will each be one of these.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
## Techniques and equipment, in their starting left-to-right order.
@export var build: Array[CardDefinition] = []
## Active cards taken into a section.
@export var actives: Array[CardDefinition] = []
@export var supplies: int = 0
