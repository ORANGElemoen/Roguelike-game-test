@tool
class_name CruxRule
extends Resource
## A special rule of an act's major challenge (crux), like a boss fight's
## gimmick (see "Major challenges" in DESIGN_DECISIONS.md). Each act lists
## its rules in ActDefinition.crux_rules; the generator copies them onto the
## crux's RouteDefinition.rules.
##
## Two kinds of effect:
## - Built into the moves when the section is generated (the move list, the
##   map panel and every preview then show the real numbers): a Grip ramp,
##   Stamina costs, resting ledges, the final pitch.
## - During the climb, applied by the EncounterRunner (so forecasts, forks
##   and the autopilot all see them): no safer route, hazards that grow
##   after each hit.
##
## All numbers are placeholders for balancing.

@export var id: StringName
@export var display_name: String = ""
## One sentence for the player, e.g. "Each move costs 1 more Grip than the last."
@export_multiline var description: String = ""
## A few words for chips and the map, e.g. "+1 Grip a move".
@export var short_text: String = ""

@export_group("Built into the moves")
## Each movement costs this much more Grip than the movement before it,
## counted from the start or the last resting ledge (0, +1, +2, ...).
@export_range(0, 10) var grip_ramp_per_move: int = 0
## Multiplies every movement's Stamina cost (rounded up).
@export var stamina_cost_factor: float = 1.0
## Multiplies what resting ledges restore (rounded down).
@export var rest_stamina_factor: float = 1.0
@export var rest_grip_factor: float = 1.0
## The final pitch: the last N movements (rests skipped) ...
@export_range(0, 10) var final_moves: int = 0
## ... have hazards this much harder (rounded up) ...
@export var final_hazard_factor: float = 1.0
## ... and points multiplied by this.
@export var final_points_factor: float = 1.0

@export_group("During the climb")
## Hazards can't be avoided by the safer route; only cards answer them.
@export var no_safer_route: bool = false
## Each hazard that hits makes every later hazard in the section hit this
## much harder.
@export_range(0, 30) var hazard_hit_escalation: int = 0


## Changes [param beats] (already copies) for the rules that are built into
## the moves. Beats are changed in place.
func apply_to_beats(beats: Array[BeatDefinition]) -> void:
	var since_rest := 0
	for b in beats:
		if b.is_rest():
			since_rest = 0
			if not is_equal_approx(rest_stamina_factor, 1.0):
				b.stamina_restore = clampi(floori(b.stamina_restore * rest_stamina_factor), 0, 100)
			if not is_equal_approx(rest_grip_factor, 1.0):
				b.grip_restore = clampi(floori(b.grip_restore * rest_grip_factor), 0, 100)
			continue
		if grip_ramp_per_move > 0:
			b.grip_cost = clampi(b.grip_cost + grip_ramp_per_move * since_rest, 0, 100)
		if not is_equal_approx(stamina_cost_factor, 1.0):
			b.stamina_cost = clampi(ceili(b.stamina_cost * stamina_cost_factor), 0, 100)
		since_rest += 1
	if final_moves <= 0:
		return
	var left := final_moves
	for i in range(beats.size() - 1, -1, -1):
		if left <= 0:
			break
		var b := beats[i]
		if b.is_rest():
			continue
		left -= 1
		if b.has_hazard() and not is_equal_approx(final_hazard_factor, 1.0):
			b.hazard_severity = clampi(ceili(b.hazard_severity * final_hazard_factor), 1, 100)
		if not is_equal_approx(final_points_factor, 1.0):
			b.base_points = roundi(b.base_points * final_points_factor)


## "Pumped forearms: each move costs 1 more Grip than the last."
func line() -> String:
	return "%s: %s" % [display_name, description]


## The first rule in [param rules] that blocks the safer route, or null.
static func blocking_safer_route(rules: Array[CruxRule]) -> CruxRule:
	for r in rules:
		if r != null and r.no_safer_route:
			return r
	return null


## Extra hazard damage per hit, summed over [param rules].
static func escalation(rules: Array[CruxRule]) -> int:
	var total := 0
	for r in rules:
		if r != null:
			total += r.hazard_hit_escalation
	return total


## "Pumped forearms · One way up"
static func names(rules: Array[CruxRule]) -> String:
	var out: PackedStringArray = []
	for r in rules:
		if r != null:
			out.append(r.display_name)
	return "  ·  ".join(out)
