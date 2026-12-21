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
	## The one scoring pass of a successful movement. Every card listening
	## here resolves strictly left to right. data: consecutive, difficult,
	## dangerous, perfect, hazard_avoided, pending_momentum, pending_points.
	MOVEMENT_SUCCEEDED = 6,
	MOVEMENT_FAILED = 7,
	# 8, 9, 10 and 12 are retired (difficult/perfect events and the old
	# modifier windows). Difficult and perfect are now conditions on
	# MOVEMENT_SUCCEEDED, so all scoring cards share one left-to-right pass.
	# Don't reuse these numbers.
	MOMENTUM_CHANGED = 11,
	SCORE_AWARDED = 13,
	REST_STARTED = 14,
	SECTION_COMPLETED = 15,
	SECTION_FAILED = 16,
	## A decision window opened. data: window ("before_climb" | "hazard" | "rest").
	DECISION_WINDOW_OPENED = 17,
	## The player played an active card. data: card, window. Passive cards can
	## react to it, left to right, like any other event.
	ACTIVE_CARD_PLAYED = 18,
	## The player took the safer route around a hazard.
	SAFER_ROUTE_TAKEN = 19,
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
