extends SceneTree
## How hard the Daily Climb's twists and the challenge routes are (Stage 9):
## plays each with the autopilot (careful, best card) on many mountains,
## with the same rules but other seeds, next to a plain Grade 0 run with
## the starter kit, and on each route's own mountain with several hands.
##
##   godot --headless --script res://scripts/tools/special_report.gd -- --runs=100
##
## --routes: only the plain run and the routes.

const CONFIG := "res://resources/expedition/expedition_config.tres"


func _init() -> void:
	var runs := 100
	var routes_only := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.trim_prefix("--runs="))
		elif a == "--routes":
			routes_only = true
	var cfg: ExpeditionConfig = load(CONFIG)
	var pool := CardPool.load_all()
	var fresh_pool := SpecialRuns.card_pool(pool, PlayerProfile.new(), SpecialRuns.DAILY)
	_row("Grade 0, starter", runs, func(s: int) -> ExpeditionState: return RunSetup.make(cfg, s, 0), pool)
	_row("Grade 0, new profile", runs, func(s: int) -> ExpeditionState: return RunSetup.make(cfg, s, 0), fresh_pool)
	# One day for each neighbouring pair of twists in the ring.
	var seen := {}
	for i in (0 if routes_only else 60):
		var unix := Time.get_unix_time_from_datetime_dict({"year": 2026, "month": 12, "day": 24, "hour": 0, "minute": 0, "second": 0}) + i * 86400
		var d := Time.get_date_dict_from_unix_time(int(unix))
		var date := DailyClimb.date_key(int(d.year), int(d.month), int(d.day))
		var names := DailyClimb.twist_names(date)
		if seen.has(names):
			continue
		seen[names] = true
		_row("Daily: " + names, runs, func(s: int) -> ExpeditionState: return SpecialRuns.make(cfg, SpecialRuns.DAILY, date, s), fresh_pool)
	for r in ChallengeRoutes.ROUTES:
		var id := StringName(r.id)
		var p := SpecialRuns.card_pool(pool, null, id)
		_row("Route: " + String(r.name), runs, func(s: int) -> ExpeditionState: return SpecialRuns.make(cfg, id, "", s), p)
		if not routes_only:
			_row("  its own mountain", runs, func(_s: int) -> ExpeditionState: return SpecialRuns.make(cfg, id), p, true)
	quit()


func _row(label: String, runs: int, make: Callable, pool: CardPool, own_mountain: bool = false) -> void:
	var won := 0
	var score := 0
	for s in runs:
		var e: ExpeditionState = make.call(1000 + s)
		e = ExpeditionAutopilot.play_from(e, ExpeditionAutopilot.Policy.CAREFUL, ExpeditionAutopilot.RewardPick.BEST, pool, (1000 + s) if own_mountain else -1)
		if e.status == ExpeditionState.Status.WON:
			won += 1
		score += e.score
	print("%-48s summit %3d%%  avg score %6d" % [label, won * 100 / runs, score / runs])
