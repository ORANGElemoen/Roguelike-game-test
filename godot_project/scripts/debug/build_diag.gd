extends SceneTree
## Where each build loses runs, for the step-21 study of The Hum: per build,
## damage taken, damage blocked, turns and metres per turn on each kind of
## pitch, where runs fall, and the average end deck.
##
##   godot --headless --script res://scripts/debug/build_diag.gd -- --runs=150 [--pick=smart|first] [--out=FILE.json]

const CONFIG := "res://resources/expedition/expedition_config.tres"
const KITS := [&"starter", &"alpinist", &"big_wall", &"traders_purse"]


func _initialize() -> void:
	var runs := 60
	var pick := PitchExpeditionSim.Pick.SMART
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.substr(7))
		elif a == "--pick=first":
			pick = PitchExpeditionSim.Pick.FIRST
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--give="):
			for id in a.substr(7).split(","):
				PitchExpeditionSim.give.append(StringName(id))
	var config: ExpeditionConfig = load(CONFIG)
	var pool := CardPool.load_all()
	PitchExpeditionSim.climb_above = false
	var by := {}
	for kit in KITS:
		for i in runs:
			var sim := PitchExpeditionSim.play(config, 1000 + i, pick, PitchBot.Style.SKILLED, 0, kit, pool)
			var s := sim.summary()
			var b: String = s.build
			if not by.has(b):
				by[b] = {"runs": 0, "won": 0, "falls": {}, "rows": {}, "deck": {}, "gear": {}}
			var B: Dictionary = by[b]
			B.runs += 1
			B.won += int(s.won)
			if s.fell_on != "":
				B.falls[s.fell_on] = int(B.falls.get(s.fell_on, 0)) + 1
			for row in sim.pitches:
				var k := "%s act %d" % [row.kind, int(row.act) + 1]
				if not B.rows.has(k):
					B.rows[k] = {"n": 0, "damage": 0.0, "blocked": 0.0, "turns": 0.0, "metres": 0.0, "height": 0.0, "topped": 0}
				var R: Dictionary = B.rows[k]
				R.n += 1
				R.damage += row.damage
				R.blocked += row.blocked
				R.turns += row.turns
				R.metres += row.metres
				R.height += row.height
				R.topped += int(row.topped)
			for c in sim.e.climb_deck:
				B.deck[c] = int(B.deck.get(c, 0)) + 1
			for g in sim.e.gear:
				B.gear[g] = int(B.gear.get(g, 0)) + 1
	var report := {}
	for b in by:
		var B: Dictionary = by[b]
		var rows := {}
		for k in B.rows:
			var R: Dictionary = B.rows[k]
			rows[k] = {"n": R.n, "damage": R.damage / R.n, "blocked": R.blocked / R.n, "turns": R.turns / R.n,
				"m_per_turn": R.metres / max(1.0, R.turns), "height": R.height / R.n, "topped": 100.0 * R.topped / R.n}
		var deck := {}
		for c in B.deck:
			deck[c] = snappedf(float(B.deck[c]) / B.runs, 0.01)
		var gear := {}
		for g in B.gear:
			gear[g] = snappedf(float(B.gear[g]) / B.runs, 0.01)
		report[b] = {"runs": B.runs, "summit": 100.0 * B.won / B.runs, "falls": B.falls, "rows": rows, "deck": deck, "gear": gear}
		print("%s: %d runs, summit %.1f%%, falls %s" % [b, B.runs, 100.0 * B.won / B.runs, str(B.falls)])
		var ks: Array = rows.keys()
		ks.sort()
		for k in ks:
			var r: Dictionary = rows[k]
			print("   %-14s n %4d  dmg %5.1f  blocked %5.1f  turns %4.1f  m/turn %5.1f  topped %5.1f%%" % [k, r.n, r.damage, r.blocked, r.turns, r.m_per_turn, r.topped])
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string(JSON.stringify(report, "\t"))
	quit()
