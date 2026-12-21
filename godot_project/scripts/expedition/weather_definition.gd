@tool
class_name WeatherDefinition
extends Resource
## An act's weather (design decision 40): it changes the numbers of every
## generated section in that act. Each expedition rolls one weather per act
## from the act's list.

@export var id: StringName
@export var display_name: String = ""
## One sentence for the map, e.g. "Hazards hit harder in the cold."
@export var description: String = ""
## Added to every hazard's Grip damage.
@export var hazard_severity_add: int = 0
## Added to every movement's Stamina cost.
@export var stamina_cost_add: int = 0
## Added to every movement's Grip cost.
@export var grip_cost_add: int = 0
## Added to every resting ledge's Stamina restore (can be negative).
@export var rest_stamina_add: int = 0


## Short effect text for the map, e.g. "Hazards +5 Grip · Moves +2 Stamina".
func effect_text() -> String:
	var parts: PackedStringArray = []
	if hazard_severity_add != 0:
		parts.append("Hazards %s Grip" % _signed(hazard_severity_add))
	if stamina_cost_add != 0:
		parts.append("Moves %s Stamina" % _signed(stamina_cost_add))
	if grip_cost_add != 0:
		parts.append("Moves %s Grip" % _signed(grip_cost_add))
	if rest_stamina_add != 0:
		parts.append("Rests %s Stamina" % _signed(rest_stamina_add))
	return "No effect" if parts.is_empty() else "  ·  ".join(parts)


static func _signed(v: int) -> String:
	return ("+%d" % v) if v > 0 else str(v)
