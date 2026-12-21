extends SceneTree
## Balance check: plays many expeditions with the autopilot and prints how
## far they get.
##
##   godot --headless --script res://scripts/tools/balance_report.gd -- --runs=200

func _init() -> void:
	var runs := 200
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.trim_prefix("--runs="))
	var cfg: ExpeditionConfig = load("res://resources/expedition/expedition_config.tres")
	for run in [[ExpeditionAutopilot.Policy.CAREFUL, true], [ExpeditionAutopilot.Policy.CAREFUL, false], [ExpeditionAutopilot.Policy.PASSIVE, false]]:
		var policy: int = run[0]
		var rewards: bool = run[1]
		var reached := [0, 0, 0]
		var won := 0
		var score := 0
		var sections := 0
		var deaths := {}
		for s in runs:
			var e := ExpeditionAutopilot.play(cfg, 1000 + s, policy, rewards)
			score += e.score
			sections += e.sections_climbed
			if e.status == ExpeditionState.Status.WON:
				won += 1
			var cur := e.current()
			var last_act := cur.act if cur else 0
			for a in 3:
				if last_act > a or e.status == ExpeditionState.Status.WON or (cur and cur.act == a and cur.kind == MapNode.Kind.CRUX and e.status != ExpeditionState.Status.LOST):
					reached[a] += 1
			if e.status == ExpeditionState.Status.LOST:
				var key := "%s %s" % [e.act_label(cur.act), cur.kind_name()]
				deaths[key] = int(deaths.get(key, 0)) + 1
		print("%s%s: cleared Act I %d%%, Act II %d%%, summit %d%%; avg score %d; avg sections %.1f" % [
			"careful" if policy == 0 else "passive", " + rewards" if rewards else "", reached[0] * 100 / runs, reached[1] * 100 / runs, won * 100 / runs, score / runs, float(sections) / runs])
		print("  falls: ", deaths)
	quit()
