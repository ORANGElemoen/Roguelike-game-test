class_name MapNode
extends RefCounted
## One route point on the mountain map.

enum Kind {
	CLIMB = 0,
	TECHNICAL = 1,
	REST_CAMP = 2,
	SUPPLY_CACHE = 3,
	CRUX = 4,
	## A travelling trader: spend Supplies on cards or a hot meal (see "Traders" in DESIGN_DECISIONS.md).
	SHOP = 5,
	## A "?" stop: a short story and a choice (see "Map events" in DESIGN_DECISIONS.md).
	EVENT = 6,
}

var id: int = -1
var act: int = 0
## Row inside the act. The act's crux sits on row == act.rows.
var row: int = 0
var lane: int = 0
## 0..1 across the mountain face (lane / (lanes - 1)), small jitter included.
var x: float = 0.5
var kind: Kind = Kind.CLIMB
var next: Array[int] = []
var prev: Array[int] = []
## The climbing section for climb kinds (null for camps and caches).
var route: RouteDefinition
## True when the route is a hand-made set piece.
var is_set_piece: bool = false
## Seed this point's encounter was built from (for the debug output).
var seed: int = 0
## Points target rule: the section's points target and the Grip a missed target
## costs (0 for camps and caches).
var target_points: int = 0
var slip_grip: int = 0
## The map event at an EVENT point (MapEventLibrary id; "" for other kinds).
var event_id: StringName = &""
## A name for a point that isn't on the map (the pitches above the summit).
var label: String = ""


func is_climb() -> bool:
	return kind == Kind.CLIMB or kind == Kind.TECHNICAL or kind == Kind.CRUX


func kind_name() -> String:
	return MapNode.name_of(kind)


static func name_of(k: Kind) -> String:
	match k:
		Kind.CLIMB:
			return "Climb"
		Kind.TECHNICAL:
			# v0.3: a taller pitch with stronger hits and a gear pick after.
			return "Storm pitch" if ExpeditionGame.use_pitch else "Technical climb"
		Kind.REST_CAMP:
			return "Rest camp"
		Kind.SUPPLY_CACHE:
			return "Supply cache"
		Kind.CRUX:
			return "Major challenge"
		Kind.SHOP:
			return "Prue's stall" if ExpeditionGame.use_pitch else "Trader"
		Kind.EVENT:
			return "Event"
	return "?"


func title() -> String:
	if label != "":
		return label
	if route != null:
		return route.display_name
	return kind_name()
