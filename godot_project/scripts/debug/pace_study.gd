extends SceneTree
## Does Pace earn its place? (v0.3 plan's open question, 27 Dec 2026.)
## Runs whole v0.3 expeditions with the balance bots and writes, per build,
## the summit rate and how many of the climbed metres came from Pace and
## from Flow. One arm per process:
##
##   godot --headless --path . --script res://scripts/debug/pace_study.gd -- \
##       --arm=base|pace_off|pace_x15|flow_off --runs=150 --out=FILE.json
##
## pace_off scales every Pace gain to 0 (the cards still cost and are
## played), pace_x15 to 1.5x, flow_off stops Flow rising between moves.

const CONFIG := "res://resources/expedition/expedition_config.tres"
const KITS := [&"starter", &"alpinist", &"big_wall", &"traders_purse"]
const PACE_CARDS := ["warm_up", "grind", "train", "haul_bag"]


func _initialize() -> void:
	var arm := "base"
	var runs := 150
	var out := "user://pace_study.json"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--arm="):
			arm = a.substr(6)
		elif a.begins_with("--runs="):
			runs = int(a.substr(7))
		elif a.begins_with("--out="):
			out = a.substr(6)
	match arm:
		"pace_off":
			PitchRunner.pace_scale = 0.0
		"pace_x15":
			PitchRunner.pace_scale = 1.5
		"flow_off":
			PitchRunner.flow_step = 0.0
	PitchRunner.measure_sources = true
	PitchExpeditionSim.climb_above = false
	var config: ExpeditionConfig = load(CONFIG)
	var pool := CardPool.load_all()
	var report := {"arm": arm, "runs_per_kit": runs, "players": {}}
	for p in [["smart", PitchExpeditionSim.Pick.SMART], ["first", PitchExpeditionSim.Pick.FIRST]]:
		var by_build := {}
		var by_kit := {}
		var won := 0
		var n := 0
		var plays := {}
		var metres := 0.0
		for kit in KITS:
			var kw := 0
			for i in runs:
				var sim := PitchExpeditionSim.play(config, 5000 + i, p[1], PitchBot.Style.SKILLED, 0, kit, pool)
				var b := String(sim.build())
				if b == "":
					b = "none"
				if not by_build.has(b):
					by_build[b] = {"runs": 0, "won": 0, "move_m": 0.0, "pace_m": 0.0, "flow_m": 0.0}
				var row: Dictionary = by_build[b]
				row.runs += 1
				var w := sim.e.status == ExpeditionState.Status.WON
				row.won += int(w)
				row.move_m += sim.move_metres
				row.pace_m += sim.pace_metres
				row.flow_m += sim.flow_metres
				won += int(w)
				kw += int(w)
				n += 1
				metres += sim.e.metres if "metres" in sim.e else 0.0
				for c in PACE_CARDS:
					plays[c] = int(plays.get(c, 0)) + int(sim.card_played.get(c, 0))
			by_kit[String(kit)] = 100.0 * kw / runs
		var builds := {}
		for b in by_build:
			var r: Dictionary = by_build[b]
			builds[b] = {"runs": r.runs, "summit": 100.0 * r.won / r.runs,
				"pace_share": 100.0 * r.pace_m / maxf(1.0, r.move_m), "flow_share": 100.0 * r.flow_m / maxf(1.0, r.move_m)}
		var per_run := {}
		for c in plays:
			per_run[c] = float(plays[c]) / n
		report.players[p[0]] = {"summit": 100.0 * won / n, "by_kit": by_kit, "builds": builds, "pace_card_plays_per_run": per_run}
		print("%s %s: summit %.1f%% %s" % [arm, p[0], 100.0 * won / n, JSON.stringify(builds)])
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	quit()
