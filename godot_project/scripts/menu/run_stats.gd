class_name RunStats
extends RefCounted
## What happened on one expedition, for the end-of-run stats screen.
## GameShell records each section as it finishes and saves this with the
## run, so the stats survive Save and quit / Load save.
##
## PROPOSAL: the mountain has no real heights yet, so "height climbed" is
## every move climbed times METRES_PER_MOVE. Swap in real altitudes when
## the acts get them.

const METRES_PER_MOVE := 12

## Card ids the run started with (to count cards gained).
var start_cards: PackedStringArray = []
## One entry per section played: {"title", "act", "kind", "moves",
## "score", "completed", "peak_multiplier", "triggers", "smashed"}.
var sections: Array[Dictionary] = []
## Seconds spent in the run (map and climbs), counted by GameShell.
var play_seconds: float = 0.0


static func begin(expedition: ExpeditionState) -> RunStats:
	var s := RunStats.new()
	if expedition != null and expedition.deck != null:
		for c in expedition.deck.owned:
			s.start_cards.append(String(c.id))
	return s


func record_section(expedition: ExpeditionState, node: MapNode, result: EncounterResult) -> void:
	sections.append({
		"title": node.title(),
		"act": node.act,
		"kind": int(node.kind),
		"moves": result.beats_resolved,
		"score": result.score_gained,
		"completed": result.completed,
		"peak_multiplier": result.peak_multiplier,
		"triggers": result.trigger_count,
		"smashed": result.smashed,
	})


## v0.3: a pitch ended. "moves" holds the cards played, "metres" the height.
func record_pitch(node: MapNode, result: PitchResult) -> void:
	sections.append({
		"title": node.title(),
		"act": node.act,
		"kind": int(node.kind),
		"moves": result.cards_played,
		"score": int(result.metres),
		"metres": result.metres,
		"completed": result.topped,
		"peak_multiplier": 1.0,
		"triggers": 0,
		"smashed": result.overshoot >= result.height * 0.25,
		"plays": result.plays.duplicate(),
	})


func moves_climbed() -> int:
	var n := 0
	for s in sections:
		n += int(s.moves)
	return n


func height_climbed() -> int:
	var m := 0.0
	var any_pitch := false
	for s in sections:
		if s.has("metres"):
			m += float(s.metres)
			any_pitch = true
	return int(m) if any_pitch else moves_climbed() * METRES_PER_MOVE


func sections_cleared() -> int:
	var n := 0
	for s in sections:
		if bool(s.completed):
			n += 1
	return n


func major_challenges_cleared() -> int:
	var n := 0
	for s in sections:
		if bool(s.completed) and int(s.kind) == MapNode.Kind.CRUX:
			n += 1
	return n


## The best-scoring section ({} if none).
func best_section() -> Dictionary:
	var best: Dictionary = {}
	for s in sections:
		if best.is_empty() or int(s.score) > int(best.score):
			best = s
	return best


func peak_multiplier() -> float:
	var m := 1.0
	for s in sections:
		m = maxf(m, float(s.peak_multiplier))
	return m


## Climbs whose points reached twice their target (Stage 6). Sections
## saved before Stage 6 have no "smashed" and count as not.
func smashed_count() -> int:
	var n := 0
	for s in sections:
		if bool(s.get("smashed", false)):
			n += 1
	return n


func card_triggers() -> int:
	var n := 0
	for s in sections:
		n += int(s.triggers)
	return n


## Cards owned now that the run didn't start with.
func cards_gained(expedition: ExpeditionState) -> Array[CardDefinition]:
	var out: Array[CardDefinition] = []
	if expedition == null or expedition.deck == null:
		return out
	for c in expedition.deck.owned:
		if not start_cards.has(String(c.id)):
			out.append(c)
	return out


## Camps and caches the route went through.
func stops_visited(expedition: ExpeditionState) -> int:
	var n := 0
	for id in expedition.visited:
		var node := expedition.map.node(id)
		if node != null and not node.is_climb():
			n += 1
	return n


## How far up the mountain the climber got, 0..1 (rows reached over rows).
func mountain_fraction(expedition: ExpeditionState) -> float:
	var cur := expedition.current()
	if cur == null:
		return 0.0
	var reached := expedition.map.global_row(cur) + (1 if expedition.status != ExpeditionState.Status.LOST else 0)
	return clampf(float(reached) / float(expedition.map.total_rows()), 0.0, 1.0)


static func format_time(seconds: float) -> String:
	var s := int(seconds)
	if s >= 3600:
		return "%d h %02d min" % [s / 3600, (s / 60) % 60]
	return "%d min %02d s" % [s / 60, s % 60]


func to_dict() -> Dictionary:
	return {"start_cards": Array(start_cards), "sections": sections, "play_seconds": play_seconds}


static func from_dict(d: Dictionary) -> RunStats:
	var s := RunStats.new()
	s.start_cards = PackedStringArray(d.get("start_cards", []))
	for e in d.get("sections", []):
		if e is Dictionary:
			s.sections.append(e)
	s.play_seconds = float(d.get("play_seconds", 0.0))
	return s
