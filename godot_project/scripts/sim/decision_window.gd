class_name DecisionWindow
extends RefCounted
## A pause in the climb where the player may act (design decision 8):
## before the climb, at each hazard, and on each resting ledge.
## In a window the player may play up to MAX_PLAYS active cards from their
## hand (decision 23, raised from one on 21 Dec 2026 when the hand grew to
## six), take the safer route (hazard windows only, decision 9; it ends the
## window's choices), or just continue.

## Bit values match CardDefinition.play_windows flags.
enum Kind {
	BEFORE_CLIMB = 1,
	HAZARD = 2,
	REST = 4,
}

var kind: Kind
## Index of the beat that comes next.
var next_beat_index: int
## PROPOSAL: active cards per window (was 1). Tune here.
const MAX_PLAYS := 2

## Active cards played in this window so far.
var plays: int = 0
var safer_route_chosen: bool = false
## A card was dropped from the hand here for Stamina (one per window).
var dropped: bool = false
## True once the window allows nothing more than continuing: every play is
## used, or the safer route was taken. Setting it true uses up the window.
var acted: bool:
	get:
		return plays >= MAX_PLAYS or safer_route_chosen
	set(value):
		plays = MAX_PLAYS if value else 0


func _init(p_kind: Kind, p_next_beat_index: int) -> void:
	kind = p_kind
	next_beat_index = p_next_beat_index


func copy() -> DecisionWindow:
	var c := DecisionWindow.new(kind, next_beat_index)
	c.plays = plays
	c.safer_route_chosen = safer_route_chosen
	c.dropped = dropped
	return c


## Cards still playable in this window.
func plays_left() -> int:
	return 0 if acted else MAX_PLAYS - plays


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
