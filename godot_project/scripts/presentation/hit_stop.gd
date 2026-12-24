class_name HitStop
extends RefCounted
## A split-second freeze on a big moment (polish item 8, 23 Dec 2026): a
## perfect move, a slip, a fall. The whole game slows to almost nothing for
## [param seconds] of real time, then carries on, so the hit lands.
## Presentation only. Skipped at x4 speed and above, while skipping, and
## in smoke runs and tests, so it never changes how long a test takes.
##
## Fix (24 Dec 2026): the freeze used to end only if the clock had reached
## the planned end time when its timer fired. The timer counts frame steps
## from the start of the frame, so it often fired a millisecond or two
## "early" by that clock, and then nothing ever set the speed back: the game
## stayed in slow motion after a slip or a fall. Now each freeze carries a
## number, and the newest freeze's timer always ends it.

const SLOW := 0.03
static var _until_msec: int = 0
static var _token: int = 0


static func hit(tree: SceneTree, seconds: float) -> void:
	if tree == null or seconds <= 0.0 or DisplayServer.get_name() == "headless":
		return
	var token := _begin(seconds)
	if token < 0:
		return
	await tree.create_timer(seconds, true, false, true).timeout
	_end(token)


## Starts (or lengthens) a freeze. Returns its number, or -1 when a freeze
## already running lasts at least as long, so that one ends it instead.
static func _begin(seconds: float) -> int:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	if Engine.time_scale < 1.0 and until <= _until_msec:
		return -1
	_until_msec = until
	_token += 1
	Engine.time_scale = SLOW
	return _token


## Ends the freeze if [param token] is still the newest one.
static func _end(token: int) -> void:
	if token == _token:
		reset()


## Back to normal speed at once (also used when the climb screen closes).
static func reset() -> void:
	_until_msec = 0
	_token += 1
	if Engine.time_scale != 1.0:
		Engine.time_scale = 1.0
