extends SceneTree
## Balance check: plays many expeditions with the autopilot and prints how
## far they get, for several policies and ways of picking rewards.
##
##   godot --headless --script res://scripts/tools/balance_report.gd -- --runs=200
##
## Try numbers without editing files (the change lasts for this run only):
##   -- --set=trail_stamina=10 --set=act2.cost_scale=1.3
## "name=value" sets an ExpeditionConfig field; "actN.name=value" a field of
## act N (1-3). --quick runs only the three policies that take rewards.
## --grade=N plays at difficulty grade N, --kit=ID with a starting kit
## (Unlocks.KITS), as the run setup screen would.

const POLICIES := [
	["careful, best card", ExpeditionAutopilot.Policy.CAREFUL, ExpeditionAutopilot.RewardPick.BEST],
	["careful, first card", ExpeditionAutopilot.Policy.CAREFUL, ExpeditionAutopilot.RewardPick.FIRST],
	["careful, random card", ExpeditionAutopilot.Policy.CAREFUL, ExpeditionAutopilot.RewardPick.RANDOM],
	["sloppy, random card", ExpeditionAutopilot.Policy.SLOPPY, ExpeditionAutopilot.RewardPick.RANDOM],
	["careful, no rewards", ExpeditionAutopilot.Policy.CAREFUL, ExpeditionAutopilot.RewardPick.NONE],
	["passive, no rewards", ExpeditionAutopilot.Policy.PASSIVE, ExpeditionAutopilot.RewardPick.NONE],
]


func _init() -> void:
	var runs := 200
	var quick := false
	var grade := 0
	var kit := &"starter"
	var cfg: ExpeditionConfig = load("res://resources/expedition/expedition_config.tres")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.trim_prefix("--runs="))
		elif a == "--quick":
			quick = true
		elif a.begins_with("--grade="):
			grade = int(a.trim_prefix("--grade="))
		elif a.begins_with("--kit="):
			kit = StringName(a.trim_prefix("--kit="))
		elif a.begins_with("--set="):
			_apply_override(cfg, a.trim_prefix("--set="))
	if grade > 0 or kit != &"starter":
		print("%s, %s kit" % [DifficultyGrades.label(grade), Unlocks.kit_preset(kit).display_name])
	for p in POLICIES:
		if quick and (p[2] == ExpeditionAutopilot.RewardPick.NONE or p[2] == ExpeditionAutopilot.RewardPick.FIRST):
			continue
		_report(cfg, runs, p[0], p[1], p[2], grade, kit)
	quit()


func _apply_override(cfg: ExpeditionConfig, text: String) -> void:
	var parts := text.split("=")
	if parts.size() != 2:
		printerr("Bad --set: ", text)
		return
	var target: Object = cfg
	var field := parts[0]
	if field.begins_with("act") and field.contains("."):
		var act_index := int(field.substr(3, field.find(".") - 3)) - 1
		target = cfg.acts[act_index]
		field = field.substr(field.find(".") + 1)
	var old: Variant = target.get(field)
	var value: Variant = float(parts[1]) if typeof(old) == TYPE_FLOAT else int(parts[1])
	target.set(field, value)
	print("set %s = %s (was %s)" % [parts[0], str(value), str(old)])


func _report(cfg: ExpeditionConfig, runs: int, label: String, policy: int, pick: int, grade: int = 0, kit: StringName = &"starter") -> void:
	var reached := [0, 0, 0]
	var won := 0
	var score := 0
	var sections := 0
	var deaths := {}
	var tried := 0
	var missed := 0
	for s in runs:
		var e := ExpeditionAutopilot.play_with(cfg, 1000 + s, policy, pick, grade, kit)
		tried += e.targets_tried
		missed += e.targets_missed
		score += e.score
		sections += e.sections_climbed
		if e.status == ExpeditionState.Status.WON:
			won += 1
		var cur := e.current()
		var last_act := cur.act if cur else 0
		var cleared_crux := cur != null and cur.kind == MapNode.Kind.CRUX and e.status != ExpeditionState.Status.LOST
		for a in 3:
			if last_act > a or e.status == ExpeditionState.Status.WON or (cleared_crux and cur.act == a):
				reached[a] += 1
		if e.status == ExpeditionState.Status.LOST:
			var key := "%s %s" % [e.act_label(cur.act), cur.kind_name()]
			deaths[key] = int(deaths.get(key, 0)) + 1
	print("%-22s cleared Act I %3d%%, Act II %3d%%, summit %3d%%; avg score %6d; avg sections %.1f" % [
		label, reached[0] * 100 / runs, reached[1] * 100 / runs, won * 100 / runs, score / runs, float(sections) / runs])
	print("    targets missed: %d%% of %d sections; falls: %s" % [missed * 100 / maxi(tried, 1), tried, str(deaths)])
