extends SceneTree
## Major challenge check: generates many mountains and, for each act's crux,
## prints how many test-climb attempts it needed and how it plays from full
## Grip and Stamina with no cards: hazards all hitting (a player who ignores
## them) and hazards all answered.
##
##   godot --headless --script res://scripts/tools/crux_report.gd -- --runs=100
##
## --set works as in balance_report.gd ("crux_test_bonus=10",
## "act3.test_start_grip=80").


func _init() -> void:
	var runs := 100
	var cfg: ExpeditionConfig = load("res://resources/expedition/expedition_config.tres")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.trim_prefix("--runs="))
		elif a.begins_with("--set="):
			_apply_override(cfg, a.trim_prefix("--set="))
	var gen := EncounterGenerator.new(cfg)
	for act in cfg.acts.size():
		var attempts := 0
		var failed := 0
		var passive_survive := 0
		var passive_grip := 0
		var warded_grip := 0
		var moves := 0
		var hazards := 0
		for s in runs:
			var seed := 1000 + s
			var weather: WeatherDefinition = cfg.acts[act].weathers[absi(hash([seed, act])) % cfg.acts[act].weathers.size()]
			var route := gen.generate(act, cfg.acts[act].rows, MapNode.Kind.CRUX, weather, hash([seed, act, "crux"]))
			attempts += gen.last_attempts
			if not gen.passes_test_climb(route, cfg.acts[act], MapNode.Kind.CRUX):
				failed += 1
			moves += route.beats.size()
			for b in route.beats:
				if b.has_hazard():
					hazards += b.hazard_severity
			var p := EncounterRunner.new(RunState.new(cfg.start_grip, cfg.start_stamina), route).run_to_end()
			if p.completed:
				passive_survive += 1
				passive_grip += int(p.final_state.grip)
			var ws := RunState.new(cfg.start_grip, cfg.start_stamina)
			ws.hazard_wards = 99
			var w := EncounterRunner.new(ws, route).run_to_end()
			warded_grip += int(w.final_state.grip) if w.completed else 0
		print("%s %-18s rules: %s" % [["Act I", "Act II", "Act III"][act], cfg.acts[act].crux_name, CruxRule.names(cfg.acts[act].crux_rules)])
		print("    avg attempts %.2f, still failing %d of %d; avg %.1f moves, hazards %.0f Grip in all" % [float(attempts) / runs, failed, runs, float(moves) / runs, float(hazards) / runs])
		print("    from full, no cards: hazards ignored survive %d%% (avg end Grip %d); hazards answered end on avg %d Grip" % [passive_survive * 100 / runs, passive_grip / maxi(passive_survive, 1), warded_grip / runs])
	quit()


func _apply_override(cfg: ExpeditionConfig, text: String) -> void:
	var parts := text.split("=")
	var target: Object = cfg
	var field := parts[0]
	if field.begins_with("act") and field.contains("."):
		target = cfg.acts[int(field.substr(3, field.find(".") - 3)) - 1]
		field = field.substr(field.find(".") + 1)
	var old: Variant = target.get(field)
	target.set(field, float(parts[1]) if typeof(old) == TYPE_FLOAT else int(parts[1]))
	print("set %s = %s (was %s)" % [parts[0], parts[1], str(old)])
