class_name ClimbEvent
extends RefCounted
## One structured gameplay event emitted by the climbing simulation.
##
## Cards listen for events by [enum Type]. An event carries plain data only;
## it never references animation, scenes or nodes, so the simulation can run
## and be tested headless.

## Event types. The numbers are saved inside card resources (.tres), so
## NEVER renumber or reorder them. Add new types at the end with a new value.
enum Type {
	MOVEMENT_STARTED = 0,
	HAZARD_ENCOUNTERED = 1,
	HAZARD_AVOIDED = 2,
	HAZARD_HIT = 3,
	GRIP_CHANGED = 4,
	STAMINA_CHANGED = 5,
	MOVEMENT_SUCCEEDED = 6,
	MOVEMENT_FAILED = 7,
	DIFFICULT_MOVEMENT_SUCCEEDED = 8,
	PERFECT_MOVEMENT = 9,
	## Modifier window: pending Momentum for this beat is known but not yet
	## committed. Multiplier cards (e.g. Flow State) act here.
	MOMENTUM_RESOLVING = 10,
	MOMENTUM_CHANGED = 11,
	## Modifier window: pending points for this beat are known but the score
	## multiplier has not been applied yet (e.g. Summiteer's Watch acts here).
	SCORE_RESOLVING = 12,
	SCORE_AWARDED = 13,
	REST_STARTED = 14,
	SECTION_COMPLETED = 15,
	SECTION_FAILED = 16,
}

var type: Type
## Index of the beat inside the route, or -1 for section-level events.
var beat_index: int
var data: Dictionary


func _init(p_type: Type, p_beat_index: int = -1, p_data: Dictionary = {}) -> void:
	type = p_type
	beat_index = p_beat_index
	data = p_data.duplicate()


static func type_to_name(t: int) -> String:
	var keys: Array = Type.keys()
	for key in keys:
		if Type[key] == t:
			return String(key).to_lower()
	return "unknown_%d" % t


func type_name() -> String:
	return ClimbEvent.type_to_name(type)


func describe() -> String:
	if data.is_empty():
		return type_name()
	return "%s %s" % [type_name(), JSON.stringify(data)]
