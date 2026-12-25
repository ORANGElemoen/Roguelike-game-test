extends SceneTree
## Balance study for the v0.3 climb: plays whole runs with PitchBots.
##   godot --headless --path godot_project --script res://scripts/debug/pitch_study.gd -- --runs=200 --grade=0
## Prints one JSON line per player: summit rate, acts cleared, turns per
## pitch, metres per turn by act, close decisions.


func _init() -> void:
	var runs := 100
	var grade := 0
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a.begins_with("--grade="):
			grade = int(a.get_slice("=", 1))
		elif a.begins_with("--only="):
			only = a.get_slice("=", 1)
	var players := [
		["skilled", PitchBot.Style.SKILLED, &""],
		["skilled_grip", PitchBot.Style.SKILLED, &"grip"],
		["skilled_hum", PitchBot.Style.SKILLED, &"hum"],
		["skilled_haul", PitchBot.Style.SKILLED, &"haul"],
		["skilled_edge", PitchBot.Style.SKILLED, &"edge"],
		["novice", PitchBot.Style.NOVICE, &""],
		["random", PitchBot.Style.RANDOM, &""],
	]
	for p in players:
		if only != "" and p[0] != only:
			continue
		var wins := 0
		var acts := [0, 0, 0, 0]
		var turns: Array[int] = []
		var mpt := [[], [], []]
		var close := 0
		var dec := 0
		var tallies: Array[float] = []
		var t0 := Time.get_ticks_msec()
		for s in runs:
			var sim := PitchRunSim.new(p[1], s * 7 + 1, p[2], grade)
			if sim.run():
				wins += 1
			acts[sim.act_reached] += 1
			turns.append_array(sim.turns)
			for i in 3:
				mpt[i].append_array(sim.metres_per_turn[i])
			close += sim.bot.close_decisions
			dec += sim.bot.decisions
			tallies.append(sim.tally)
		var cleared := []
		for i in 3:
			var c := 0
			for j in range(i + 1, 4):
				c += acts[j]
			cleared.append(snappedf(float(c) / runs, 0.01))
		var mean := func(a: Array) -> float:
			if a.is_empty():
				return 0.0
			var s := 0.0
			for x in a:
				s += float(x)
			return snappedf(s / a.size(), 0.1)
		tallies.sort()
		print(JSON.stringify({"player": p[0], "grade": grade, "summit": snappedf(float(wins) / runs, 0.01), "cleared": cleared,
			"turns_per_pitch": mean.call(turns), "metres_per_turn": [mean.call(mpt[0]), mean.call(mpt[1]), mean.call(mpt[2])],
			"close": snappedf(float(close) / maxi(1, dec), 0.01), "tally_median": int(tallies[tallies.size() / 2]), "ms": Time.get_ticks_msec() - t0}))
	quit(0)
