extends RefCounted
## Minimal base class for the plain test runner (no plugin needed).
## Any method whose name starts with "test_" is run by tests/run_tests.gd.

var failures: PackedStringArray = []
var _current_test: String = ""
## True in test files about the v0.2 game (its milestones, chalk line in
## points, guidebook): each test then runs with ExpeditionGame.use_pitch off.
var v02_only: bool = false


func begin(test_name: String) -> void:
	_current_test = test_name
	ExpeditionGame.use_pitch = not v02_only


func fail(message: String) -> void:
	failures.append("%s: %s" % [_current_test, message])


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if typeof(actual) == TYPE_FLOAT or typeof(expected) == TYPE_FLOAT:
		if is_equal_approx(float(actual), float(expected)):
			return
	elif actual == expected:
		return
	fail("expected %s, got %s %s" % [var_to_str(expected), var_to_str(actual), message])


func assert_true(condition: bool, message: String = "") -> void:
	if not condition:
		fail("expected true %s" % message)


func assert_false(condition: bool, message: String = "") -> void:
	if condition:
		fail("expected false %s" % message)


# ---- Shared builders -------------------------------------------------------

func make_beat(id: String, stamina_cost: int = 10, grip_cost: int = 5, points: int = 10, momentum: int = 5) -> BeatDefinition:
	var b := BeatDefinition.new()
	b.id = StringName(id)
	b.display_name = id.capitalize()
	b.stamina_cost = stamina_cost
	b.grip_cost = grip_cost
	b.base_points = points
	b.momentum_gain = momentum
	b.can_be_perfect = false
	return b


func make_route(beats: Array[BeatDefinition], completion_points: int = 100) -> RouteDefinition:
	var r := RouteDefinition.new()
	r.id = &"test_route"
	r.display_name = "Test Route"
	r.beats = beats
	r.completion_points = completion_points
	return r


func event_types(events: Array[ClimbEvent]) -> Array[int]:
	var types: Array[int] = []
	for e in events:
		types.append(e.type)
	return types


func make_card(id: StringName, event_type: ClimbEvent.Type, effects: Array[CardEffect], conditions: Array[TriggerCondition] = []) -> CardDefinition:
	var card := CardDefinition.new()
	card.id = id
	card.display_name = String(id).capitalize()
	var trigger := CardTrigger.new()
	trigger.event_type = event_type
	trigger.effects = effects
	trigger.conditions = conditions
	var triggers: Array[CardTrigger] = [trigger]
	card.triggers = triggers
	return card


func difficult_route(count: int, momentum: int = 5, points: int = 20) -> RouteDefinition:
	var beats: Array[BeatDefinition] = []
	for i in count:
		var b := make_beat("reach_%d" % i, 10, 5, points, momentum)
		b.is_difficult = true
		beats.append(b)
	return make_route(beats)
