class_name EncounterRunner
extends RefCounted
## Runs one climbing section: resolves each beat in order, routes every
## event to the CardManager and records events and triggers.
##
## No animation here. A presentation layer (climber on a Path3D, HUD)
## listens to [signal beat_resolved] and plays back the result. Stepping
## one beat at a time leaves room for decision windows later (Phase 3/4).

signal event_emitted(event: ClimbEvent)
signal beat_resolved(resolution: BeatResolution)
signal encounter_finished(result: EncounterResult)

enum Status {
	NOT_STARTED = 0,
	IN_PROGRESS = 1,
	COMPLETED = 2,
	FAILED = 3,
}

var state: RunState
var route: RouteDefinition
var cards: CardManager
var trigger_log: TriggerLog = TriggerLog.new()
var status: Status = Status.NOT_STARTED
var next_beat_index: int = 0
var resolutions: Array[BeatResolution] = []
## Every event in order, including section-level ones.
var events: Array[ClimbEvent] = []
var result: EncounterResult

var _resolver: ClimbResolver
var _score_at_start: int = 0


func _init(p_state: RunState, p_route: RouteDefinition, p_cards: CardManager = null) -> void:
	state = p_state
	route = p_route
	cards = p_cards if p_cards != null else CardManager.new()
	_resolver = ClimbResolver.new(_dispatch)


func start() -> void:
	assert(status == Status.NOT_STARTED, "Encounter already started")
	status = Status.IN_PROGRESS
	_score_at_start = state.score


func is_finished() -> bool:
	return status == Status.COMPLETED or status == Status.FAILED


func has_next_beat() -> bool:
	return status == Status.IN_PROGRESS and next_beat_index < route.beats.size()


## Resolves the next beat. Finishes the encounter after a fall or the last beat.
func step() -> BeatResolution:
	if status == Status.NOT_STARTED:
		start()
	assert(has_next_beat(), "No beat left to resolve")
	var beat: BeatDefinition = route.beats[next_beat_index]
	var resolution := _resolver.resolve(state, beat, next_beat_index)
	resolution.state_after = state.snapshot()
	next_beat_index += 1
	resolutions.append(resolution)
	beat_resolved.emit(resolution)
	if resolution.outcome == BeatResolution.Outcome.FALL:
		_finish(false, resolution.reason)
	elif next_beat_index >= route.beats.size():
		_finish(true, "")
	return resolution


## Resolves every remaining beat and returns the result.
func run_to_end() -> EncounterResult:
	if status == Status.NOT_STARTED:
		start()
	while has_next_beat():
		step()
	return result


func _finish(completed: bool, reason: String) -> void:
	result = EncounterResult.new()
	result.completed = completed
	result.failure_reason = reason
	result.beats_resolved = resolutions.size()
	if completed:
		status = Status.COMPLETED
		# PROPOSAL: completion points also use the current multiplier.
		var awarded := roundi(route.completion_points * state.score_multiplier)
		state.add_score(awarded)
		result.completion_points_awarded = awarded
		_dispatch(ClimbEvent.new(ClimbEvent.Type.SECTION_COMPLETED, -1, {"route": String(route.id)}), null)
		_dispatch(ClimbEvent.new(ClimbEvent.Type.SCORE_AWARDED, -1, {"base": route.completion_points, "multiplier": state.score_multiplier, "awarded": awarded, "source": "section"}), null)
	else:
		status = Status.FAILED
		_dispatch(ClimbEvent.new(ClimbEvent.Type.SECTION_FAILED, -1, {"route": String(route.id), "reason": reason}), null)
	result.score_gained = state.score - _score_at_start
	result.peak_multiplier = state.peak_multiplier
	result.final_state = state.snapshot()
	result.trigger_count = trigger_log.size()
	encounter_finished.emit(result)


func _dispatch(event: ClimbEvent, resolution: BeatResolution) -> void:
	events.append(event)
	event_emitted.emit(event)
	# Follow-up events raised by cards (e.g. grip_changed) are recorded too.
	for followup in cards.handle_event(event, state, resolution, trigger_log):
		events.append(followup)
		if resolution != null:
			resolution.events.append(followup)
		event_emitted.emit(followup)
