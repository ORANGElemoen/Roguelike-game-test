@tool
class_name RouteDefinition
extends Resource
## A climbing section: an ordered list of beats plus the information the
## player sees before committing (terrain, danger, rewards).

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var terrain: String = ""
## Display label only for now (e.g. "Moderate").
@export var danger_label: String = ""
@export var beats: Array[BeatDefinition] = []
## Points (before the multiplier) for completing the whole section.
@export var completion_points: int = 100
## A major challenge's special rules (CruxRule), copied from its act. Empty
## for every other section.
@export var rules: Array[CruxRule] = []


func is_major_challenge() -> bool:
	return not rules.is_empty()


func beat_count() -> int:
	return beats.size()


func preview_lines() -> PackedStringArray:
	var lines: PackedStringArray = []
	lines.append("%s (%s, danger: %s, %d beats)" % [display_name, terrain, danger_label, beats.size()])
	for i in beats.size():
		lines.append("  %d. %s" % [i + 1, beats[i].summary()])
	return lines
