@tool
class_name ActDefinition
extends Resource
## One act of the mountain (decisions 36, 38, 40): its terrain, its look,
## its weather options, how hard its sections are and how to name them.

@export var id: StringName
@export var display_name: String = ""
## Short line under the name on the map.
@export var subtitle: String = ""
## Which BeatPieces it uses ("rock", "ice", "ridge").
@export var terrain: StringName = &"rock"
## Shown as the section's terrain in the climbing view.
@export var terrain_label: String = ""

@export_group("Map layout")
## Rows of route points before the act's major challenge.
@export_range(3, 12) var rows: int = 6
## Columns a route point can sit in.
@export_range(3, 9) var lanes: int = 7
## Trails drawn from the bottom of the act to the top (they share points).
@export_range(2, 8) var paths: int = 6
## Relative chance of each kind on the middle rows.
@export var weight_climb: float = 45.0
@export var weight_technical: float = 18.0
@export var weight_rest_camp: float = 12.0
@export var weight_supply_cache: float = 18.0
## Traders: a travelling trader who sells cards and a hot meal for
## Supplies. Not on the first two rows, never twice in a row.
@export var weight_shop: float = 10.0
## Map events: a "?" stop with a short story and a choice. Not on the first
## row, never twice in a row (see "Map events" in DESIGN_DECISIONS.md).
@export var weight_event: float = 10.0

@export_group("Difficulty")
## Multiplies movement Stamina and Grip costs.
@export var cost_scale: float = 1.0
## Extra cost scale per row climbed inside the act (0.04 = +4% a row).
@export var cost_scale_per_row: float = 0.04
## Added to every hazard's Grip damage.
@export var hazard_add: int = 0
## Multiplies movement points and completion points.
@export var points_scale: float = 1.0
@export var completion_points: int = 100
## Sections must survive a test climb from this Grip and Stamina with no
## cards and no choices, or they are rebuilt.
@export var test_start_grip: int = 60
@export var test_start_stamina: int = 60

@export_group("Points target")
## Points target rule: each section's points target is what the section scores
## with no cards and no choices, times this (rounded to 10). Reaching the
## top passes; missing the target there is a slip that costs Grip.
@export var target_factor: float = 1.3
## Grip the slip for a missed target costs (a major challenge: x1.5).
@export var slip_grip: int = 10

@export_group("Weather")
@export var weathers: Array[WeatherDefinition] = []

@export_group("Hand-made sections")
## Authored sections (e.g. The Broken Ridge) that can replace a generated
## climb in this act. Each appears at most once per expedition.
@export var set_pieces: Array[RouteDefinition] = []
@export_range(0.0, 1.0) var set_piece_chance: float = 0.6

@export_group("Naming")
@export var name_adjectives: PackedStringArray = PackedStringArray()
@export var name_features: PackedStringArray = PackedStringArray()
## The act's major challenge.
@export var crux_name: String = ""
@export_multiline var crux_description: String = ""

@export_group("Major challenge")
## The crux's special rules, like a boss fight's (see "Major challenges" in
## DESIGN_DECISIONS.md).
@export var crux_rules: Array[CruxRule] = []
## The Grip and Stamina this act's crux test climb gets on top of the act's
## test start, in place of ExpeditionConfig.crux_test_bonus (-100: use the
## config's). Lower means the generator keeps rebuilding the crux until it
## is gentler. The grades lower it for the Old Buttress so the Summit stays
## the hardest climb (DifficultyGrades).
@export var crux_test_bonus: int = -100

@export_group("Look")
## Map and climbing-view colours.
@export var rock_color: Color = Color("c98a55")
@export var rock_dark_color: Color = Color("8a5a38")
@export var cover_color: Color = Color("6f8a4a")
@export var sky_top_color: Color = Color(0.36, 0.55, 0.82)
@export var sky_horizon_color: Color = Color(0.74, 0.82, 0.92)
@export var ground_color: Color = Color(0.55, 0.36, 0.24)
## 0 = none. Snow or ice drift in the climbing view.
@export_range(0.0, 1.0) var snowfall: float = 0.0
