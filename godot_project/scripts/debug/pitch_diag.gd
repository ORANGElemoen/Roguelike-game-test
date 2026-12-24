extends SceneTree
## Why builds and players fall: per act, damage per pitch, share blocked,
## turns, Pace reached, falls by act. --runs=N


func _init() -> void:
	var runs := 150
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
	for p in [["skilled_grip", PitchBot.Style.SKILLED, &"grip"], ["skilled_hum", PitchBot.Style.SKILLED, &"hum"], ["skilled_haul", PitchBot.Style.SKILLED, &"haul"], ["skilled_edge", PitchBot.Style.SKILLED, &"edge"], ["novice", PitchBot.Style.NOVICE, &""]]:
		var acts := []
		for i in 3:
			acts.append({"pitches": 0, "dmg": 0, "hits": 0, "blocked": 0, "turns": 0, "pace": 0, "falls": 0, "grip_in": 0})
		for s in runs:
			var sim := PitchRunSim.new(p[1], s * 7 + 1, p[2], 0)
			sim.run()
			for row in sim.pitch_log:
				var a: Dictionary = acts[row.act]
				a.pitches += 1
				a.dmg += row.dmg
				a.hits += row.hits
				a.blocked += row.blocked
				a.turns += row.turns
				a.pace += row.pace
				a.grip_in += row.grip_in
				if not row.topped:
					a.falls += 1
		var out := {"player": p[0]}
		for i in 3:
			var a: Dictionary = acts[i]
			var n := maxi(1, a.pitches)
			out["act%d" % (i + 1)] = {"pitches": a.pitches, "dmg_per_pitch": snappedf(float(a.dmg) / n, 0.1), "blocked_share": snappedf(float(a.blocked) / maxi(1, a.hits), 0.01), "turns": snappedf(float(a.turns) / n, 0.01), "pace_reached": snappedf(float(a.pace) / n, 0.1), "grip_in": snappedf(float(a.grip_in) / n, 0.1), "falls": a.falls}
		print(JSON.stringify(out))
	quit(0)
