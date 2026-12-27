extends SceneTree
## The v0.3 balance dashboard: plays whole runs on the real mountain with
## PitchExpeditionSim and prints one comparable report: summit rate by
## player and kit, where runs fall, Grip on reaching each act, turns per
## pitch, damage per pitch, and card and gear pick and play rates.
##
##   godot --headless --script res://scripts/debug/balance_dashboard.gd -- \
##       --runs=60 [--grade=0] [--label=baseline] [--out=DIR] [--only=smart,first,novice]
##
## With --out, saves <label>.json and <label>.md there so later reports can
## be compared line by line.

const CONFIG := "res://resources/expedition/expedition_config.tres"
const KITS := [&"starter", &"alpinist", &"big_wall", &"traders_purse"]


func _initialize() -> void:
	var runs := 60
	var grade := 0
	var label := "report"
	var out := ""
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.substr(7))
		elif a.begins_with("--grade="):
			grade = int(a.substr(8))
		elif a.begins_with("--label="):
			label = a.substr(8)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7).split(",")
		elif a.begins_with("--set="):
			# Balance knobs to try without editing code: escalate, height, flow.
			var kv := a.substr(6).split("=")
			match kv[0]:
				"escalate":
					PitchDefinition.escalate_default = float(kv[1])
				"height":
					PitchRunSim.height_scale = float(kv[1])
				"flow":
					PitchRunner.flow_step = float(kv[1])
				"hints":
					PitchBot.hint_budget = int(kv[1])
				"storm":
					PitchRunSim.storm_height = float(kv[1])
				"crux":
					PitchRunSim.crux_scale = float(kv[1])
				"hits":
					PitchDefinition.hit_scale = float(kv[1])
				"train":
					PitchExpeditionSim.train_at = float(kv[1])
				"card":
					# One card number to try, e.g. card=quick_feet.m.3 or card=find_the_rhythm.cost.0
					# (can repeat; the step-21 study of The Hum).
					var parts := kv[1].split(".", true, 2)
					var row: Dictionary = PitchCardLibrary.rows()[StringName(parts[0])]
					if parts[1] == "cost":
						row.cost = int(parts[2])
					else:
						row.fx[parts[1]] = float(parts[2]) if "." in parts[2] else int(parts[2])
				"gearfx":
					# One gear number, e.g. gearfx=prusik_knot.flow_plus.0.4
					var gp := kv[1].split(".", true, 2)
					var gd := PitchGear.get_gear(StringName(gp[0]))
					gd.fx[gp[1]] = float(gp[2])
				"give":
					# Every run starts with these too, e.g. give=tick_marks,tick_marks
					for id in kv[1].split(","):
						PitchExpeditionSim.give.append(StringName(id))
				"without":
					# Cards or gear left out of the game, e.g. without=crescendo,camp_stove
					# (the step-20 study's "before" arm).
					for id in kv[1].split(","):
						PitchCardLibrary.rows().erase(StringName(id))
						PitchGear.all().erase(StringName(id))
				"train_card":
					# Train card variants for the step-18 study: cost/now/per_turn, e.g. 1/2/2.
					var v := kv[1].split("/")
					var row: Dictionary = PitchCardLibrary.rows()[&"train"]
					row.cost = int(v[0])
					row.fx = {"pace_per_turn": int(v[2])}
					if int(v[1]) > 0:
						row.fx["pace"] = int(v[1])
				"lighten":
					PitchExpeditionSim.lighten_on = int(kv[1]) != 0
	var config: ExpeditionConfig = load(CONFIG)
	var pool := CardPool.load_all()
	var players := [
		["smart", PitchExpeditionSim.Pick.SMART, PitchBot.Style.SKILLED],
		["first", PitchExpeditionSim.Pick.FIRST, PitchBot.Style.SKILLED],
		["novice", PitchExpeditionSim.Pick.FIRST, PitchBot.Style.NOVICE],
		["careful", PitchExpeditionSim.Pick.FIRST, PitchBot.Style.CAREFUL],
	]
	var report := {"label": label, "runs": runs, "grade": grade, "players": {},
		"knobs": {"escalate": PitchDefinition.escalate_default, "height": PitchRunSim.height_scale, "flow": PitchRunner.flow_step, "storm": PitchRunSim.storm_height}}
	var t0 := Time.get_ticks_msec()
	for p in players:
		if not only.is_empty() and p[0] not in only:
			continue
		var by_kit := {}
		var sims: Array[PitchExpeditionSim] = []
		for kit in KITS:
			var won := 0
			for i in runs:
				var sim := PitchExpeditionSim.play(config, 1000 + i, p[1], p[2], grade, kit, pool)
				sims.append(sim)
				if sim.e.status == ExpeditionState.Status.WON:
					won += 1
			by_kit[String(kit)] = 100.0 * won / runs
		report.players[p[0]] = _stats(sims, by_kit)
	report.seconds = (Time.get_ticks_msec() - t0) / 1000.0
	var md := _markdown(report)
	print(md)
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
		var f := FileAccess.open(out.path_join(label + ".json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(report, "  "))
		f.close()
		f = FileAccess.open(out.path_join(label + ".md"), FileAccess.WRITE)
		f.store_string(md)
		f.close()
	quit(0)


func _stats(sims: Array[PitchExpeditionSim], by_kit: Dictionary) -> Dictionary:
	var n := sims.size()
	var won := 0
	var metres := 0.0
	var falls := {}
	var grip_act := [[], [], []]
	var turns := {"pitch": [], "storm": [], "crux": []}
	var damage := [[], [], []]
	var by_kind := {}
	var deck := 0.0
	var gear := 0.0
	var fingertips := 0
	var above: Array = []
	var picked := {}
	var offered := {}
	var played := {}
	var gear_picked := {}
	var gear_offered := {}
	var builds := {}
	var build_won := {}
	for s in sims:
		var sm := s.summary()
		if sm.won:
			won += 1
		else:
			falls[sm.fell_on] = int(falls.get(sm.fell_on, 0)) + 1
		metres += sm.metres
		deck += sm.deck
		gear += sm.gear
		if sm.fingertips:
			fingertips += 1
		if sm.won:
			above.append(int(sm.above))
		builds[sm.build] = int(builds.get(sm.build, 0)) + 1
		if not build_won.has(sm.build):
			build_won[sm.build] = 0
		if sm.won:
			build_won[sm.build] += 1
		for a in 3:
			if int(sm.grip_at_act[a]) >= 0:
				grip_act[a].append(int(sm.grip_at_act[a]))
		for row in s.pitches:
			turns[row.kind].append(int(row.turns))
			damage[int(row.act)].append(int(row.damage))
			var key := "%s act %d" % [row.kind, int(row.act) + 1]
			if not by_kind.has(key):
				by_kind[key] = {"n": 0, "dmg": 0.0, "turns": 0.0, "topped": 0, "grip_in": 0.0}
			by_kind[key].n += 1
			by_kind[key].dmg += row.damage
			by_kind[key].turns += row.turns
			by_kind[key].grip_in += row.grip_in
			by_kind[key].topped += int(row.topped)
		for d in [[s.card_picked, picked], [s.card_offered, offered], [s.card_played, played], [s.gear_picked, gear_picked], [s.gear_offered, gear_offered]]:
			for k in d[0]:
				d[1][String(k)] = int(d[1].get(String(k), 0)) + int(d[0][k])
	var falls_sorted := falls.keys()
	falls_sorted.sort_custom(func(a, b) -> bool: return falls[a] > falls[b])
	var fall_rows := []
	for k in falls_sorted.slice(0, 6):
		fall_rows.append([k, 100.0 * falls[k] / n])
	var pick_rate := {}
	for k in offered:
		pick_rate[k] = [int(offered[k]), int(picked.get(k, 0)), 100.0 * int(picked.get(k, 0)) / maxi(1, int(offered[k]))]
	var gear_rate := {}
	for k in gear_offered:
		gear_rate[k] = [int(gear_offered[k]), int(gear_picked.get(k, 0))]
	var plays_per_run := {}
	for k in played:
		plays_per_run[k] = float(played[k]) / n
	return {
		"summit": 100.0 * won / n,
		"by_kit": by_kit,
		"metres": metres / n,
		"falls": fall_rows,
		"grip_at_act": grip_act.map(func(a) -> float: return _mean(a)),
		"reached_act": grip_act.map(func(a) -> float: return 100.0 * a.size() / n),
		"turns": {"pitch": _mean(turns.pitch), "storm": _mean(turns.storm), "crux": _mean(turns.crux)},
		"damage_by_act": damage.map(func(a) -> float: return _mean(a)),
		"by_kind": _by_kind(by_kind, n),
		"deck": deck / n,
		"gear": gear / n,
		"fingertips": 100.0 * fingertips / n,
		"above": {"mean": _mean(above), "median": _median(above), "max": above.max() if not above.is_empty() else 0},
		"builds": builds,
		"summit_by_build": _rates(build_won, builds),
		"card_pick": pick_rate,
		"card_plays_per_run": plays_per_run,
		"gear_pick": gear_rate,
	}


func _rates(won: Dictionary, n: Dictionary) -> Dictionary:
	var out := {}
	for k in n:
		out[k] = 100.0 * int(won.get(k, 0)) / maxi(1, int(n[k]))
	return out


func _by_kind(d: Dictionary, runs: int) -> Dictionary:
	var out := {}
	for k in d:
		var b: Dictionary = d[k]
		out[k] = {"per_run": float(b.n) / runs, "dmg": b.dmg / b.n, "turns": b.turns / b.n, "grip_in": b.grip_in / b.n, "topped": 100.0 * b.topped / b.n}
	return out


func _median(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var b := a.duplicate()
	b.sort()
	return float(b[b.size() / 2])


func _mean(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var t := 0.0
	for x in a:
		t += float(x)
	return t / a.size()


func _markdown(r: Dictionary) -> String:
	var L: PackedStringArray = []
	L.append("# Balance report: %s (%d runs per kit, Grade %d, %.0f s)" % [r.label, r.runs, r.grade, r.get("seconds", 0.0)])
	L.append("Knobs: %s" % str(r.get("knobs", {})))
	for name in r.players:
		var p: Dictionary = r.players[name]
		L.append("")
		L.append("## %s: summit %.0f%%, %.0f m average" % [name, p.summit, p.metres])
		L.append("- By kit: " + ", ".join(p.by_kit.keys().map(func(k) -> String: return "%s %.0f%%" % [k, p.by_kit[k]])))
		L.append("- Reached act: I %.0f%%, II %.0f%%, III %.0f%%; Grip on arrival %.0f / %.0f / %.0f" % [p.reached_act[0], p.reached_act[1], p.reached_act[2], p.grip_at_act[0], p.grip_at_act[1], p.grip_at_act[2]])
		L.append("- Turns per pitch: plain %.1f, storm %.1f, crux %.1f; damage per pitch by act %.1f / %.1f / %.1f" % [p.turns.pitch, p.turns.storm, p.turns.crux, p.damage_by_act[0], p.damage_by_act[1], p.damage_by_act[2]])
		var bk: Dictionary = p.by_kind
		var keys := bk.keys()
		keys.sort_custom(func(a, b) -> bool: return a.substr(a.length() - 1) + a < b.substr(b.length() - 1) + b)
		L.append("- Per stop kind (per run, Grip in, damage, turns, topped): " + "; ".join(keys.map(func(k) -> String: return "%s %.1f, %.0f in, %.1f dmg, %.1f t, %.0f%%" % [k, bk[k].per_run, bk[k].grip_in, bk[k].dmg, bk[k].turns, bk[k].topped])))
		L.append("- Falls (share of all runs): " + ", ".join(p.falls.map(func(f) -> String: return "%s %.0f%%" % [f[0], f[1]])))
		L.append("- Summit by the build the deck ended as (runs): " + ", ".join(p.summit_by_build.keys().map(func(k) -> String: return "%s %.0f%% (%d)" % [k if k != "" else "none", p.summit_by_build[k], p.builds[k]])))
		L.append("- End deck %.1f cards, rack %.1f gear, Fingertips used in %.0f%% of runs; builds %s" % [p.deck, p.gear, p.fingertips, str(p.builds)])
		if p.has("above"):
			L.append("- Above the summit (summited runs): %.1f pitches on average, median %d, most %d" % [p.above.mean, int(p.above.median), int(p.above.max)])
		var cp: Dictionary = p.card_pick
		var ids := cp.keys()
		ids.sort_custom(func(a, b) -> bool: return cp[a][2] > cp[b][2])
		L.append("- Card pick rate (offered, picked, %%): " + ", ".join(ids.map(func(k) -> String: return "%s %d/%d %.0f%%" % [k, cp[k][1], cp[k][0], cp[k][2]])))
		var pl: Dictionary = p.card_plays_per_run
		var pids := pl.keys()
		pids.sort_custom(func(a, b) -> bool: return pl[a] > pl[b])
		L.append("- Card plays per run: " + ", ".join(pids.slice(0, 14).map(func(k) -> String: return "%s %.1f" % [k, pl[k]])))
		var gp: Dictionary = p.gear_pick
		L.append("- Gear (offered, picked): " + ", ".join(gp.keys().map(func(k) -> String: return "%s %d/%d" % [k, gp[k][1], gp[k][0]])))
	return "\n".join(L)
