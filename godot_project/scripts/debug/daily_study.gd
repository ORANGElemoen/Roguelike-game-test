extends SceneTree
## How fair are the v0.3 Daily Climbs? (BALANCE_V0_3.md step 19.)
## Plays each day's Daily Climb, and the same mountain and kit with normal
## rules, with the balance bots, and writes per-day and per-twist summit
## rates beside normal runs of each kit.
##
##   godot --headless --path . --script res://scripts/debug/daily_study.gd -- \
##       --days=220 --start=2027-01-01 --out=FILE.json [--player=smart|first]
##
## Or one twist on many mountains (each run a different seed), against no
## twist: --twist=cold_snap|none --runs=200 (the starter kit unless the
## twist lends another)

const CONFIG := "res://resources/expedition/expedition_config.tres"


func _initialize() -> void:
	var days := 220
	var start := "2027-01-01"
	var out := "user://daily_study.json"
	var player := "smart"
	var twist := ""
	var runs := 200
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--days="):
			days = int(a.substr(7))
		elif a.begins_with("--start="):
			start = a.substr(8)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--player="):
			player = a.substr(9)
		elif a.begins_with("--twist="):
			twist = a.substr(8)
		elif a.begins_with("--runs="):
			runs = int(a.substr(7))

	ExpeditionGame.use_pitch = true
	PitchExpeditionSim.climb_above = false
	var pick := PitchExpeditionSim.Pick.SMART if player == "smart" else PitchExpeditionSim.Pick.FIRST
	var config: ExpeditionConfig = load(CONFIG)
	var pool := CardPool.load_all()
	if twist != "":
		_twist_arm(config, pool, pick, player, twist, runs, out)
		return
	var t0 := DailyClimb.day_number(start)
	var rows := []
	for d in days:
		var date := Time.get_date_string_from_unix_time((t0 + d) * 86400)
		var e := SpecialRuns.make(config, SpecialRuns.DAILY, date)
		var won := _play(e, pick, pool)
		var n := RunSetup.make(config, DailyClimb.seed_for(date), 0, DailyClimb.kit_for(date))
		var won_normal := _play(n, pick, pool)
		rows.append({"date": date, "twists": DailyClimb.twist_ids(date).map(func(t) -> String: return String(t)),
			"kit": String(DailyClimb.kit_for(date)), "won": won, "won_normal": won_normal})
	var report := {"player": player, "days": days, "start": start, "rows": rows}
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	var w := 0
	var wn := 0
	for r in rows:
		w += int(r.won)
		wn += int(r.won_normal)
	print("daily %s: %.1f%% daily, %.1f%% same mountains with normal rules" % [player, 100.0 * w / days, 100.0 * wn / days])
	quit()


func _twist_arm(config: ExpeditionConfig, pool: CardPool, pick: PitchExpeditionSim.Pick, player: String, twist: String, runs: int, out: String) -> void:
	DailyClimb.force_twists = [] if twist == "none" else [StringName(twist)]
	var won := 0
	for i in runs:
		var e := SpecialRuns.make(config, SpecialRuns.DAILY, "2027-01-01", 7000 + i)
		won += int(_play(e, pick, pool))
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify({"player": player, "twist": twist, "runs": runs, "summit": 100.0 * won / runs}))
	f.close()
	print("twist %s %s: %.1f%%" % [twist, player, 100.0 * won / runs])
	quit()


func _play(e: ExpeditionState, pick: PitchExpeditionSim.Pick, pool: CardPool) -> bool:
	var sim := PitchExpeditionSim.new()
	sim.pick = pick
	sim.pool = pool
	sim.bot = PitchBot.new(PitchBot.Style.SKILLED, e.seed)
	sim.e = e
	e.begin_pitch_run()
	sim._run()
	return e.status == ExpeditionState.Status.WON
