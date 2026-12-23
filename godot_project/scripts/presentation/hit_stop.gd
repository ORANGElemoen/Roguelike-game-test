class_name HitStop
extends RefCounted
## A split-second freeze on a big moment (polish item 8, 23 Dec 2026): a
## perfect move, a slip, a fall. The whole game slows to almost nothing for
## [param seconds] of real time, then carries on, so the hit lands.
## Presentation only. Skipped at x4 speed and above, while skipping, and
## in smoke runs and tests, so it never changes how long a test takes.

const SLOW := 0.03
static var _until_msec: int = 0


static func hit(tree: SceneTree, seconds: float) -> void:
	if tree == null or seconds <= 0.0 or DisplayServer.get_name() == "headless":
		return
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	if until <= _until_msec:
		return
	_until_msec = until
	Engine.time_scale = SLOW
	await tree.create_timer(seconds, true, false, true).timeout
	if Time.get_ticks_msec() >= _until_msec:
		Engine.time_scale = 1.0
