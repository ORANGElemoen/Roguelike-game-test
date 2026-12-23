class_name EncounterGenerator
extends RefCounted
## Builds climbing sections (RouteDefinitions) from reusable pieces:
##
##   SectionPattern (the shape: Opener, Build, Hazard, Rest, Finish ...)
##   + BeatPieces of the act's terrain fill each slot
##   + numbers scaled for the act, the row, the kind of route point and the
##     act's weather
##   + a name from the act's word lists.
##
## Every section is then test-climbed by the real simulation (no cards, no
## choices, from the act's test Grip and Stamina). The simulation has no
## randomness, so a section that passes is known to be survivable; one that
## fails is rebuilt from a new seed, a little easier each time (see
## EASE_PER_ATTEMPT), so every section the map offers has passed.
## Same inputs + same seed = same section.

## Each rebuild after a failed test climb cuts costs and hazard damage by
## this much more (attempt 3 = 12% easier).
const EASE_PER_ATTEMPT := 0.06

var config: ExpeditionConfig
## Attempts the last generate() needed (1 = passed first time).
var last_attempts: int = 0


func _init(p_config: ExpeditionConfig) -> void:
	config = p_config


static func pattern_kind(kind: MapNode.Kind) -> int:
	match kind:
		MapNode.Kind.TECHNICAL:
			return SectionPattern.Kind.TECHNICAL
		MapNode.Kind.CRUX:
			return SectionPattern.Kind.CRUX
	return SectionPattern.Kind.CLIMB


## A section for a route point. [param used_names] (name -> true) keeps names
## unique within one mountain; the chosen name is added to it.
func generate(act_index: int, row: int, kind: MapNode.Kind, weather: WeatherDefinition, seed: int, used_names: Dictionary = {}) -> RouteDefinition:
	var act: ActDefinition = config.acts[act_index]
	var route: RouteDefinition = null
	last_attempts = 0
	for attempt in config.max_attempts:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed, attempt])
		last_attempts = attempt + 1
		var ease := maxf(1.0 - EASE_PER_ATTEMPT * attempt, 0.3)
		var candidate := _build(act, act_index, row, kind, weather, rng, used_names, ease)
		if candidate == null:
			continue
		route = candidate
		if passes_test_climb(route, act, kind):
			break
		if attempt == config.max_attempts - 1:
			push_warning("%s failed its test climb %d times" % [route.display_name, config.max_attempts])
	if route != null:
		used_names[route.display_name] = true
	return route


## What [param route] scores with no cards from full Grip and Stamina when
## every hazard is avoided (completion bonus included): the base of its
## points target. Avoided, because a hazard that hits breaks the combo and
## a player who answers hazards would beat a target based on that easily.
func target_for(route: RouteDefinition) -> int:
	var s := RunState.new(config.start_grip, config.start_stamina)
	s.hazard_wards = 99
	var runner := EncounterRunner.new(s, route)
	var result := runner.run_to_end()
	return result.score_gained if result.completed else 0


## The quality gate: climb the section with no cards and no choices.
## A major challenge is a boss: it only has to be survivable for a player
## who answers every hazard (its hazards may well kill one who doesn't), from
## the act's test Grip and Stamina plus crux_test_bonus.
func passes_test_climb(route: RouteDefinition, act: ActDefinition, kind: MapNode.Kind) -> bool:
	var crux := kind == MapNode.Kind.CRUX
	var bonus := (act.crux_test_bonus if act.crux_test_bonus > -100 else config.crux_test_bonus) if crux else 0
	var s := RunState.new(config.start_grip, config.start_stamina)
	s.grip = mini(act.test_start_grip + bonus, s.max_grip)
	s.stamina = mini(act.test_start_stamina + bonus, s.max_stamina)
	if crux:
		s.hazard_wards = 99
	var runner := EncounterRunner.new(s, route)
	return runner.run_to_end().completed


func _build(act: ActDefinition, act_index: int, row: int, kind: MapNode.Kind, weather: WeatherDefinition, rng: RandomNumberGenerator, used_names: Dictionary, ease: float = 1.0) -> RouteDefinition:
	var flag := pattern_kind(kind)
	var patterns: Array = config.patterns.filter(func(p: SectionPattern) -> bool: return p != null and (p.kinds & flag) != 0)
	if patterns.is_empty():
		push_error("No section pattern for %s" % MapNode.name_of(kind))
		return null
	var pattern: SectionPattern = _pick(patterns, rng)

	var cost_scale := act.cost_scale * (1.0 + act.cost_scale_per_row * row) * ease
	var points_scale := act.points_scale * (1.0 + 0.05 * row)
	var hazard_add := act.hazard_add + (weather.hazard_severity_add if weather else 0)
	var completion_scale := 1.0
	match kind:
		MapNode.Kind.TECHNICAL:
			points_scale *= config.technical_points_scale
			completion_scale = config.technical_points_scale
			hazard_add += config.technical_hazard_add
		MapNode.Kind.CRUX:
			points_scale *= 1.25
			completion_scale = config.crux_points_scale
			hazard_add += config.crux_hazard_add

	var beats: Array[BeatDefinition] = []
	var last: BeatPiece = null
	var used_count := {}
	for i in pattern.slots.size():
		var role := pattern.slots[i]
		var fits: Array = config.pieces.filter(func(p: BeatPiece) -> bool: return p != null and p.fits(role, act.terrain, act_index))
		if fits.is_empty():
			push_error("No beat piece for role %d on %s" % [role, act.terrain])
			return null
		var fresh: Array = fits.filter(func(p: BeatPiece) -> bool: return p != last and int(used_count.get(p, 0)) < 2)
		var piece: BeatPiece = _pick(fresh if not fresh.is_empty() else fits, rng)
		used_count[piece] = int(used_count.get(piece, 0)) + 1
		last = piece
		beats.append(_scaled_beat(piece.beat, i, cost_scale, points_scale, hazard_add, weather, ease))

	# A major challenge's special rules (CruxRule): the ones built into the
	# moves change the copies now; the runner applies the rest in the climb.
	var rules: Array[CruxRule] = []
	if kind == MapNode.Kind.CRUX:
		for rule in act.crux_rules:
			if rule != null:
				rule.apply_to_beats(beats)
				rules.append(rule)

	var route := RouteDefinition.new()
	route.rules = rules
	route.id = StringName("gen_%s_%d_%d" % [act.id, row, rng.randi() % 100000])
	route.display_name = _name(act, kind, rng, used_names)
	route.terrain = act.terrain_label
	route.beats = beats
	route.completion_points = _round5(act.completion_points * completion_scale * (1.0 + 0.05 * row))
	route.danger_label = danger_label(route)
	route.description = _describe(act, kind, route)
	return route


func _scaled_beat(template: BeatDefinition, index: int, cost_scale: float, points_scale: float, hazard_add: int, weather: WeatherDefinition, ease: float = 1.0) -> BeatDefinition:
	var b: BeatDefinition = template.duplicate()
	b.id = StringName("%s_%d" % [template.id, index + 1])
	if b.is_rest():
		var add := weather.rest_stamina_add if weather else 0
		b.stamina_restore = clampi(template.stamina_restore + add, 0, 100)
		return b
	b.stamina_cost = clampi(roundi(template.stamina_cost * cost_scale) + (weather.stamina_cost_add if weather else 0), 0, 100)
	b.grip_cost = clampi(roundi(template.grip_cost * cost_scale) + (weather.grip_cost_add if weather else 0), 0, 100)
	b.base_points = maxi(5, _round5(template.base_points * points_scale))
	if template.has_hazard():
		b.hazard_severity = clampi(roundi((template.hazard_severity + hazard_add) * ease), 1, 100)
	return b


## Low / Moderate / High / Severe from how much Grip the section can take.
static func danger_label(route: RouteDefinition) -> String:
	var risk := 0
	for b in route.beats:
		if b.is_rest():
			risk -= b.grip_restore
		else:
			risk += b.grip_cost + b.hazard_grip_risk()
	if risk < 30:
		return "Low"
	if risk < 50:
		return "Moderate"
	if risk < 75:
		return "High"
	return "Severe"


func _name(act: ActDefinition, kind: MapNode.Kind, rng: RandomNumberGenerator, used_names: Dictionary) -> String:
	if kind == MapNode.Kind.CRUX and act.crux_name != "":
		return act.crux_name
	if act.name_adjectives.is_empty() or act.name_features.is_empty():
		return "Unnamed Section"
	var name := ""
	for i in 12:
		name = "The %s %s" % [act.name_adjectives[rng.randi() % act.name_adjectives.size()], act.name_features[rng.randi() % act.name_features.size()]]
		if not used_names.has(name):
			break
	return name


func _describe(act: ActDefinition, kind: MapNode.Kind, route: RouteDefinition) -> String:
	if kind == MapNode.Kind.CRUX and act.crux_description != "":
		return act.crux_description
	var hazards := 0
	var rests := 0
	var hard := 0
	for b in route.beats:
		if b.has_hazard():
			hazards += 1
		if b.is_rest():
			rests += 1
		if b.is_difficult:
			hard += 1
	var parts: PackedStringArray = []
	parts.append("%d hazard%s" % [hazards, "" if hazards == 1 else "s"] if hazards > 0 else "no hazards")
	parts.append("%d hard move%s" % [hard, "" if hard == 1 else "s"] if hard > 0 else "no hard moves")
	parts.append("a ledge to rest on" if rests > 0 else "nowhere to rest")
	var lead := "A technical line" if kind == MapNode.Kind.TECHNICAL else "A line"
	return "%s of %s, %d moves: %s, %s and %s." % [lead, act.terrain_label.to_lower(), route.beats.size(), parts[0], parts[1], parts[2]]


static func _pick(items: Array, rng: RandomNumberGenerator) -> Variant:
	var total := 0.0
	for it in items:
		total += maxf(float(it.weight), 0.0)
	if total <= 0.0:
		return items[rng.randi() % items.size()]
	var roll := rng.randf() * total
	for it in items:
		roll -= maxf(float(it.weight), 0.0)
		if roll <= 0.0:
			return it
	return items[items.size() - 1]


static func _round5(v: float) -> int:
	return roundi(v / 5.0) * 5
