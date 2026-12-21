class_name DecisionWindow
extends RefCounted
## A pause in the climb where the player may act (design decision 8):
## before the climb, at each hazard, and on each resting ledge.
## In a window the player may play ONE active card (decision 23), take the
## safer route (hazard windows only, decision 9), or just continue.

## Bit values match CardDefinition.play_windows flags.
enum Kind {
	BEFORE_CLIMB = 1,
	HAZARD = 2,
	REST = 4,
}

var kind: Kind
## Index of the beat that comes next.
var next_beat_index: int
## Set once the player has acted; the window then only allows continuing.
var acted: bool = false
var safer_route_chosen: bool = false


func _init(p_kind: Kind, p_next_beat_index: int) -> void:
	kind = p_kind
	next_beat_index = p_next_beat_index


func copy() -> DecisionWindow:
	var c := DecisionWindow.new(kind, next_beat_index)
	c.acted = acted
	c.safer_route_chosen = safer_route_chosen
	return c


func allows_safer_route() -> bool:
	return kind == Kind.HAZARD and not acted


func kind_name() -> String:
	match kind:
		Kind.BEFORE_CLIMB:
			return "before_climb"
		Kind.HAZARD:
			return "hazard"
	return "rest"


func title() -> String:
	match kind:
		Kind.BEFORE_CLIMB:
			return "Before the climb"
		Kind.HAZARD:
			return "Hazard ahead"
	return "On the resting ledge"
