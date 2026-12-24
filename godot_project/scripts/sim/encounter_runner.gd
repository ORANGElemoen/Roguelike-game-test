class_name EncounterRunner
extends RefCounted
## Runs one climbing section: resolves each beat in order, routes every
## event to the CardManager and records events and triggers.
##
## No animation here. A presentation layer (climber on a Path3D, HUD)
## listens to [signal beat_resolved] and plays back the result.
##
## Decision windows (design decisions 8, 9, 22, 23): a window opens before
## the climb, before each hazard beat and after each resting ledge. While
## one is open the player may play up to DecisionWindow.MAX_PLAYS active
## cards from the hand drawn for this section (each card once per section), or take the safer route at a hazard, then
## continue_climb(). step() and run_to_end() simply continue past any open
## window, so code that ignores windows still works.

signal event_emitted(event: ClimbEvent)
signal beat_resolved(resolution: BeatResolution)
signal encounter_finished(result: EncounterResult)
signal window_opened(window: DecisionWindow)
## An active card was played; [param record] is its trigger-log entry.
signal active_card_played(record: TriggerRecord)

## The hand: active cards drawn for this section (PlayerDeck.HAND_SIZE).
const MAX_ACTIVE_CARDS := 6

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
## Active cards taken into this section (up to MAX_ACTIVE_CARDS).
var active_cards: Array[CardDefinition] = []
## The open decision window, or null.
var window: DecisionWindow = null

## Points target for the section (0 = none; see "Points targets" in DESIGN_DECISIONS.md). Reaching the top
## passes the section; if its points (score gained, completion bonus
## included) fall short of the target, the climber slips near the top and
## loses [member target_slip_grip] Grip. Grip at 0 from that slip is a fall.
var target_points: int = 0
var target_slip_grip: int = 0

## Stage 1 of the builds plan (Orange's pick, 24 Dec 2026): the target has
## teeth both ways. PROPOSALS, tune here.
## Grip back for meeting the target ("the mountain leans in").
const TARGET_MET_GRIP := 4
## Grip back instead for beating it by a quarter
## (RewardGenerator.OUTSTANDING_TARGET_RATIO).
const TARGET_BEATEN_GRIP := 12
## Stage 6 ("the big moment", 24 Dec 2026): a climb whose points reach this
## many times its target is SMASHED: a banner and the biggest sound, once a
## climb, logged and counted on the end screen. Presentation and records
## only: it changes no reward, Grip or score.
const SMASHED_TARGET_RATIO := 2.0
## A missed target's slip grows with how far it was missed: the act's slip
## times (1 + SLIP_SCALING x the share missed), so missing by half costs
## double and a total miss three times.
const SLIP_SCALING := 2.0
var _resolver: ClimbResolver
var _score_at_start: int = 0
var _used_actives: Array[StringName] = []
## Cards dropped from the hand this section (drop_card).
var _dropped: Array[StringName] = []

## Stage 4: once in each pause, before its choices are used up, an unused
## hand card can be dropped for this much Stamina. It's spent for the
## section like a played card, but nothing fires. Study 24 Dec 2026: +5
## turned a third of hands into real choices (close calls 33% to 72%);
## +10 was too generous.
const DROP_STAMINA := 5

## Stage 5: before the first move of a climb with a points target (not a
## major challenge), the player can raise the stakes: the target goes up by
## this factor, and meeting it earns a second reward pick. Study (24 Dec):
## a skilled player raised them about 3 times a run and won 3 in 4.
const STAKES_FACTOR := 1.25
var stakes_raised: bool = false
## False on the guided first climb, which keeps its choices simple.
var stakes_allowed: bool = true
var _safer_route_next: bool = false


func _init(p_state: RunState, p_route: RouteDefinition, p_cards: CardManager = null, p_active_cards: Array[CardDefinition] = []) -> void:
	state = p_state
	route = p_route
	cards = p_cards if p_cards != null else CardManager.new()
	for card in p_active_cards:
		if card != null and active_cards.size() < MAX_ACTIVE_CARDS:
			active_cards.append(card)
	_resolver = ClimbResolver.new(_dispatch)


func start() -> void:
	assert(status == Status.NOT_STARTED, "Encounter already started")
	status = Status.IN_PROGRESS
	_score_at_start = state.score
	_open_window(DecisionWindow.Kind.BEFORE_CLIMB, 0)


# ---- Decision windows --------------------------------------------------------

func has_open_window() -> bool:
	return window != null


## Why [param card] can't be played now, or "" if it can.
func why_not_playable(card: CardDefinition) -> String:
	if window == null:
		return "No decision window is open."
	if window.acted:
		if window.safer_route_chosen:
			return "You've taken the safer route in this window."
		return "You've played %d cards in this window." % DecisionWindow.MAX_PLAYS
	if not active_cards.has(card):
		return "%s isn't in your active cards." % card.display_name
	if _used_actives.has(card.id):
		return "%s was already used this section." % card.display_name
	if (card.play_windows & window.kind) == 0:
		return "%s can't be played here." % card.display_name
	if state.momentum < card.cost_momentum:
		return "Needs %d Momentum (you have %d)." % [card.cost_momentum, state.momentum]
	if state.stamina < card.cost_stamina:
		return "Needs %d Stamina (you have %d)." % [card.cost_stamina, state.stamina]
	if card.cost_grip > 0 and state.grip <= card.cost_grip:
		return "Needs more than %d Grip (you have %d)." % [card.cost_grip, state.grip]
	return ""


## Plays an active card in the open window. Returns "" on success, or the
## reason it couldn't be played. Passive cards then react to
## active_card_played, left to right.
func play_active(card: CardDefinition) -> String:
	var why := why_not_playable(card)
	if why != "":
		return why
	state.change_momentum(-card.cost_momentum)
	state.change_stamina(-card.cost_stamina)
	state.change_grip(-card.cost_grip)
	var label := _window_label()
	var event := ClimbEvent.new(ClimbEvent.Type.ACTIVE_CARD_PLAYED, window.next_beat_index, {"card": String(card.id), "window": window.kind_name()})
	var ctx := TriggerContext.new(state, event, null, card)
	var texts: PackedStringArray = ["paid %s" % card.cost_text()]
	for effect in card.play_effects:
		if effect != null:
			var text := effect.apply(ctx)
			if text != "":
				texts.append(text)
	var record := TriggerRecord.new(window.next_beat_index, label, event.type, card.id, card.display_name, ", ".join(texts))
	trigger_log.add(record)
	_used_actives.append(card.id)
	window.plays += 1
	active_card_played.emit(record)
	# Passives react to the play, then to anything the play changed.
	_dispatch(event, null, label)
	for raised in ctx.take_raised():
		_dispatch(raised, null, label)
	return ""


## Why the safer route can't be taken now, or "" if it can.
func why_no_safer_route() -> String:
	var rule := CruxRule.blocking_safer_route(route.rules)
	if rule != null:
		return "%s: there's no way round on this climb." % rule.display_name
	if window == null or window.kind != DecisionWindow.Kind.HAZARD:
		return "The safer route is only offered at a hazard."
	if window.acted:
		return "This window is used."
	return ""


## True when a major challenge rule takes the safer route away.
func safer_route_blocked() -> bool:
	return CruxRule.blocking_safer_route(route.rules) != null


## Grip the hazard of the beat at [param index] costs if it hits now
## (Shifting Seracs and the like included). 0 without a hazard.
func hazard_damage_at(index: int) -> int:
	if index < 0 or index >= route.beats.size():
		return 0
	return ClimbResolver.hazard_damage(state, route.beats[index])


## Takes the safer route around the coming hazard (hazard windows only).
func take_safer_route() -> bool:
	if window == null or not window.allows_safer_route() or safer_route_blocked():
		return false
	window.safer_route_chosen = true
	_safer_route_next = true
	_dispatch(ClimbEvent.new(ClimbEvent.Type.SAFER_ROUTE_TAKEN, window.next_beat_index, {"chosen": true}), null, _window_label())
	return true


func continue_climb() -> void:
	window = null


func is_active_used(card: CardDefinition) -> bool:
	return _used_actives.has(card.id)


## True when [param card] was dropped for Stamina this section.
func was_dropped(card: CardDefinition) -> bool:
	return _dropped.has(card.id)


## Why the stakes can't be raised now, or "" if they can.
func why_not_raise_stakes() -> String:
	if not stakes_allowed:
		return "Not on the guided climb."
	if stakes_raised:
		return "The stakes are already raised."
	if target_points <= 0:
		return "This climb has no points target."
	if route.is_major_challenge():
		return "A major challenge's stakes are high enough."
	if window == null or window.kind != DecisionWindow.Kind.BEFORE_CLIMB or has_started_climbing():
		return "Raise the stakes before the first move."
	return ""


## The target if the stakes were raised now.
func raised_target() -> int:
	return roundi(target_points * STAKES_FACTOR / 10.0) * 10


## Raises the points target by STAKES_FACTOR for a second reward pick.
func raise_stakes() -> bool:
	if why_not_raise_stakes() != "":
		return false
	target_points = raised_target()
	stakes_raised = true
	return true


## Why [param card] can't be dropped for Stamina now, or "" if it can.
func why_not_drop(card: CardDefinition) -> String:
	if window == null:
		return "Cards can only be dropped during a pause."
	if card == null or not active_cards.has(card):
		return "That card isn't in your hand."
	if _used_actives.has(card.id):
		return "%s was already used this section." % card.display_name
	if window.dropped:
		return "You've already dropped a card at this pause."
	if window.acted:
		return "This pause's choices are used up."
	if state.stamina >= state.max_stamina:
		return "Your Stamina is already full."
	return ""


## The Stamina dropping [param card] would give now (Stamina is capped).
func drop_gain() -> int:
	return mini(DROP_STAMINA, state.max_stamina - state.stamina)


## Drops [param card] from the hand for DROP_STAMINA Stamina. Returns ""
## on success, or why it can't be dropped.
func drop_card(card: CardDefinition) -> String:
	var why := why_not_drop(card)
	if why != "":
		return why
	var gained := state.change_stamina(DROP_STAMINA)
	_used_actives.append(card.id)
	_dropped.append(card.id)
	window.dropped = true
	var record := TriggerRecord.new(window.next_beat_index, _window_label(), ClimbEvent.Type.ACTIVE_CARD_PLAYED, card.id, card.display_name, "dropped for +%d Stamina" % gained)
	trigger_log.add(record)
	return ""


func _open_window(kind: DecisionWindow.Kind, next_index: int) -> void:
	window = DecisionWindow.new(kind, next_index)
	_dispatch(ClimbEvent.new(ClimbEvent.Type.DECISION_WINDOW_OPENED, next_index, {"window": window.kind_name()}), null, _window_label())
	window_opened.emit(window)


func _window_label() -> String:
	if window == null or window.next_beat_index >= route.beats.size():
		return "section"
	return "Before %s" % route.beats[window.next_beat_index].display_name


## A private copy of this encounter at its current point: same route, same
## build order, copied resources, window and used cards. Nothing done to the
## fork reaches this runner or its signals, so the UI can ask "what if?"
## (see EncounterForecast). The simulation has no randomness, so a fork
## plays out exactly as the real climb would.
func fork() -> EncounterRunner:
	var f := EncounterRunner.new(state.copy(), route, cards.copy(), active_cards)
	f.status = status
	f.next_beat_index = next_beat_index
	f.window = window.copy() if window != null else null
	f._score_at_start = _score_at_start
	f._used_actives = _used_actives.duplicate()
	f._dropped = _dropped.duplicate()
	f.stakes_raised = stakes_raised
	f._safer_route_next = _safer_route_next
	f.target_points = target_points
	f.target_slip_grip = target_slip_grip
	return f


## True once the first beat has been resolved (the build is then locked).
func has_started_climbing() -> bool:
	return not resolutions.is_empty()


func is_finished() -> bool:
	return status == Status.COMPLETED or status == Status.FAILED


func has_next_beat() -> bool:
	return status == Status.IN_PROGRESS and next_beat_index < route.beats.size()


## Resolves the next beat. Finishes the encounter after a fall or the last beat.
func step() -> BeatResolution:
	if status == Status.NOT_STARTED:
		start()
	assert(has_next_beat(), "No beat left to resolve")
	continue_climb()  # moving on closes any open window
	var beat: BeatDefinition = route.beats[next_beat_index]
	var safer := _safer_route_next
	_safer_route_next = false
	var resolution := _resolver.resolve(state, beat, next_beat_index, safer)
	_apply_escalation(beat, resolution)
	resolution.state_after = state.snapshot()
	next_beat_index += 1
	resolutions.append(resolution)
	beat_resolved.emit(resolution)
	if resolution.outcome == BeatResolution.Outcome.FALL:
		_finish(false, resolution.reason)
	elif next_beat_index >= route.beats.size():
		_finish(true, "")
	elif route.beats[next_beat_index].has_hazard():
		_open_window(DecisionWindow.Kind.HAZARD, next_beat_index)
	elif beat.is_rest():
		_open_window(DecisionWindow.Kind.REST, next_beat_index)
	return resolution


## Major challenge rule (Shifting Seracs): a hazard that hit makes every
## later hazard in the section hit harder.
func _apply_escalation(beat: BeatDefinition, resolution: BeatResolution) -> void:
	if not beat.has_hazard() or resolution.hazard_avoided:
		return
	var add := CruxRule.escalation(route.rules)
	if add > 0:
		state.hazard_bonus += add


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
	result.major_challenge = route.is_major_challenge()
	result.drops = _dropped.size()
	result.stakes_raised = stakes_raised
	if completed:
		status = Status.COMPLETED
		# PROPOSAL: completion points also use the current multiplier.
		var awarded := roundi(route.completion_points * state.score_multiplier)
		state.add_score(awarded)
		result.completion_points_awarded = awarded
		_dispatch(ClimbEvent.new(ClimbEvent.Type.SECTION_COMPLETED, -1, {"route": String(route.id)}), null)
		_dispatch(ClimbEvent.new(ClimbEvent.Type.SCORE_AWARDED, -1, {"base": route.completion_points, "multiplier": state.score_multiplier, "awarded": awarded, "source": "section"}), null)
		_apply_target()
		if result.slip_grip_lost > 0 and state.grip <= 0:
			# The slip for a missed target took the last Grip: a fall.
			completed = false
			reason = "Missed the points target (%d of %d) and slipped near the top: Grip ran out." % [result.target_score, target_points]
			result.completed = false
			result.failure_reason = reason
	if not completed:
		status = Status.FAILED
		_dispatch(ClimbEvent.new(ClimbEvent.Type.SECTION_FAILED, -1, {"route": String(route.id), "reason": reason}), null)
	for r in resolutions:
		if r.outcome == BeatResolution.Outcome.SLIP:
			result.slipped = true
	result.score_gained = state.score - _score_at_start
	result.peak_multiplier = state.peak_multiplier
	result.final_state = state.snapshot()
	result.trigger_count = trigger_log.size()
	encounter_finished.emit(result)


## Points target rule: compares the section's points with its target and, when
## they fall short, takes the slip's Grip. No card reacts to this slip.
func _apply_target() -> void:
	result.target_points = target_points
	result.target_score = state.score - _score_at_start
	result.target_met = target_points <= 0 or result.target_score >= target_points
	if not result.target_met:
		result.slip_grip_lost = -state.change_grip(-slip_for(target_points, result.target_score, target_slip_grip))
	elif target_points > 0:
		result.target_grip_back = state.change_grip(grip_back_for(target_points, result.target_score))
	result.smashed = is_smashed(target_points, result.target_score)


## True when [param got] points reach SMASHED_TARGET_RATIO times [param target]
## (never without a target).
static func is_smashed(target: int, got: int) -> bool:
	return target > 0 and got >= ceili(target * SMASHED_TARGET_RATIO)


## Grip a missed target costs: [param slip] grown by the share missed.
static func slip_for(target: int, got: int, slip: int) -> int:
	if target <= 0 or got >= target:
		return 0
	var short := clampf(1.0 - float(maxi(got, 0)) / float(target), 0.0, 1.0)
	return roundi(slip * (1.0 + SLIP_SCALING * short))


## Grip a met target gives back (before the Grip cap).
static func grip_back_for(target: int, got: int) -> int:
	if target <= 0 or got < target:
		return 0
	if got >= target * RewardGenerator.OUTSTANDING_TARGET_RATIO:
		return TARGET_BEATEN_GRIP
	return TARGET_MET_GRIP


func _dispatch(event: ClimbEvent, resolution: BeatResolution, label: String = "section") -> void:
	events.append(event)
	event_emitted.emit(event)
	# Follow-up events raised by cards (e.g. grip_changed) are recorded too.
	for followup in cards.handle_event(event, state, resolution, trigger_log, label):
		events.append(followup)
		if resolution != null:
			resolution.events.append(followup)
		event_emitted.emit(followup)
