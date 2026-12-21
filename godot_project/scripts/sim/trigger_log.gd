class_name TriggerLog
extends RefCounted
## Ordered history of card triggers for an encounter.

var records: Array[TriggerRecord] = []


func add(record: TriggerRecord) -> void:
	record.sequence = records.size() + 1
	records.append(record)


func clear() -> void:
	records.clear()


func size() -> int:
	return records.size()


func for_beat(beat_index: int) -> Array[TriggerRecord]:
	var result: Array[TriggerRecord] = []
	for record in records:
		if record.beat_index == beat_index:
			result.append(record)
	return result


## e.g. "Dynamic Climber → Flow State → Summiteer's Watch"
func chain_for_beat(beat_index: int) -> String:
	var names: PackedStringArray = []
	for record in for_beat(beat_index):
		if not record.is_limit_note:
			names.append(record.card_name)
	return " → ".join(names)


func card_ids_in_order() -> Array[StringName]:
	var ids: Array[StringName] = []
	for record in records:
		if not record.is_limit_note:
			ids.append(record.card_id)
	return ids


func limit_notes() -> Array[TriggerRecord]:
	var out: Array[TriggerRecord] = []
	for record in records:
		if record.is_limit_note:
			out.append(record)
	return out


func format_lines() -> PackedStringArray:
	var lines: PackedStringArray = []
	for record in records:
		var where := record.beat_name if record.beat_index >= 0 else "section"
		lines.append("%d. [%s] %s" % [record.sequence, where, record.describe()])
	return lines
