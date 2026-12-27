extends "res://tests/test_case.gd"
## Past runs (RunHistory, RunHistoryPanel): every finished run of a profile
## is kept with its height, biggest move, cards (and how often each was
## played), gear and ending; each profile has its own; profiles from before
## the log keep their recent runs as older lines. Uses a test folder in user://.

const CONFIG := "res://resources/expedition/expedition_config.tres"
const ROOT := "user://test_unit_history"


func _fresh() -> void:
	PlayerProfile.path = PlayerProfile.PATH
	RunHistory.path = ""
	SaveProfiles.root = ROOT
	SaveProfiles.legacy_dir = "user://test_unit_history_legacy/"
	SaveProfiles.wipe_all()


func _done() -> void:
	SaveProfiles.wipe_all()
	SaveProfiles.root = SaveProfiles.ROOT
	SaveProfiles.legacy_dir = SaveProfiles.LEGACY_DIR
	SaveProfiles.reset()


## A finished v0.3 run, played headless on the real mountain, with stats
## made from pitch results that played [param plays].
func _finished_run(seed: int, plays: Dictionary = {"reach": 5, "dyno": 2}) -> Array:
	var sim := PitchExpeditionSim.play(load(CONFIG), seed, PitchExpeditionSim.Pick.SMART)
	var stats := RunStats.begin(sim.e)
	var node := sim.e.map.node(sim.e.visited[0]) if not sim.e.visited.is_empty() else null
	if node == null:
		node = MapNode.new()
	var r := PitchResult.new()
	r.topped = true
	r.metres = 120.0
	r.height = 100.0
	r.cards_played = 7
	r.plays = plays
	stats.record_pitch(node, r)
	return [sim.e, stats]


func test_a_pitch_counts_each_card_it_plays() -> void:
	var p := PitchDefinition.make(400.0, 0, 5)
	var r := PitchRunner.new()
	r.setup(p, ["reach", "reach", "reach", "reach", "reach", "reach+"], [], 60, 60)
	r.start()
	var n := 0
	while n < 3:
		var i := -1
		for j in r.hand.size():
			if r.can_play(j):
				i = j
				break
		if i < 0:
			break
		r.play(i)
		n += 1
	var res := r.result()
	var total := 0
	for k in res.plays:
		total += int(res.plays[k])
	assert_eq(total, res.cards_played, "every play is counted: %s" % str(res.plays))
	assert_true(res.plays.has("reach") or res.plays.has("reach+"), "by deck key: %s" % str(res.plays))
	var f := r.fork()
	assert_eq(f.plays, r.plays, "a fork keeps the counts")
	f.plays["reach"] = 99
	assert_false(r.plays.get("reach", 0) == 99, "but its own copy")


func test_a_finished_run_writes_its_height_best_move_cards_and_ending() -> void:
	_fresh()
	var got := _finished_run(12)
	var e: ExpeditionState = got[0]
	var stats: RunStats = got[1]
	var line := RunHistory.record(e, stats)
	assert_false(line.is_empty())
	var runs := RunHistory.entries()
	assert_eq(runs.size(), 1, "one run in the log")
	var r: Dictionary = runs[0]
	assert_eq(String(r.result), "summit" if e.status == ExpeditionState.Status.WON else "fall")
	assert_eq(int(r.metres), int(e.metres), "the height is the run's metres")
	assert_true(is_equal_approx(float(r.best_move), snappedf(e.best_move, 0.1)), "the biggest move")
	assert_eq((r.deck as Array).size(), e.climb_deck.size(), "the whole deck")
	assert_eq((r.gear as Array).size(), e.gear.size(), "the rack")
	assert_eq(int(r.plays.reach), 5, "plays add up over the pitches")
	assert_true(String(r.ending) != "", "it says how it ended")
	assert_eq(int(r.seed), 12)
	assert_true(FileAccess.file_exists(SaveProfiles.profile_dir().path_join(RunHistory.FILE)), "beside the profile's other files")
	_done()


func test_a_fall_says_where_grip_ran_out() -> void:
	var e := ExpeditionState.create(load(CONFIG), 3)
	e.begin_pitch_run()
	e.status = ExpeditionState.Status.LOST
	e.climb_log = [{"title": "The Lower Slab", "act": 0, "completed": true}, {"title": "Pine Crack", "act": 1, "completed": false, "reason": "Grip ran out"}]
	assert_eq(RunHistory.ending_of(e), "Grip ran out on Pine Crack, %s" % e.act_label(1))
	e.status = ExpeditionState.Status.WON
	e.above = 2
	e.above_fell = true
	assert_eq(RunHistory.ending_of(e), "Summit, then fell 3 pitches above it")
	e.above = 0
	e.above_fell = false
	assert_eq(RunHistory.ending_of(e), "Reached the summit")


func test_newest_first_and_only_the_newest_kept() -> void:
	_fresh()
	var got := _finished_run(4)
	for i in RunHistory.KEEP + 3:
		got[0].seed = i
		RunHistory.record(got[0], got[1])
	var runs := RunHistory.entries()
	assert_eq(runs.size(), RunHistory.KEEP, "only the newest %d" % RunHistory.KEEP)
	assert_eq(int(runs[0].seed), RunHistory.KEEP + 2, "newest first")
	_done()


func test_cards_list_most_played_first() -> void:
	var line := {"mode": "pitch", "deck": ["reach", "reach", "dyno", "flash", "reach+"], "plays": {"dyno": 9, "reach": 4, "reach+": 1}}
	var cards := RunHistory.cards_of(line)
	assert_eq(String(cards[0].key), "dyno", "the most played first")
	assert_eq(int(cards[1].n), 2, "copies counted once: two Reach")
	assert_eq(String(cards[cards.size() - 1].key), "flash", "unplayed last")
	assert_true(String(cards[2].title).ends_with("+"), "upgraded cards keep their +")
	var top := RunHistory.most_played(line)
	assert_eq(top.size(), 3)
	assert_true(top[0].contains("×9"), top[0])


func test_each_profile_has_its_own_log() -> void:
	_fresh()
	var got := _finished_run(9)
	RunHistory.record(got[0], got[1])
	assert_eq(RunHistory.entries(1).size(), 1)
	SaveProfiles.switch_to(2)
	assert_eq(RunHistory.entries().size(), 0, "Profile 2 starts with an empty log")
	RunHistory.record(got[0], got[1])
	RunHistory.record(got[0], got[1])
	assert_eq(RunHistory.entries(2).size(), 2)
	assert_eq(RunHistory.entries(1).size(), 1, "Profile 1's is untouched")
	SaveProfiles.delete_profile(2)
	assert_eq(RunHistory.entries(2).size(), 0, "deleting a profile deletes its log")
	_done()


func test_a_profile_from_before_the_log_keeps_its_recent_runs() -> void:
	_fresh()
	var p := PlayerProfile.new()
	p.runs_finished = 2
	p.recent = [{"result": "summit", "grade": 1, "kit": "starter", "score": 1840, "sections": 9, "seed": 77, "acts": 3}, {"result": "fall", "grade": 0, "kit": "starter", "score": 420, "sections": 3, "seed": 5, "acts": 0}]
	var runs := RunHistory.entries(0, p)
	assert_eq(runs.size(), 2, "the old recent runs come in")
	assert_true(bool(runs[0].legacy), "marked as older lines")
	assert_eq(int(runs[0].metres), 1840)
	# And once only: a new run goes on top of them.
	var got := _finished_run(6)
	RunHistory.record(got[0], got[1], p)
	runs = RunHistory.entries(0, p)
	assert_eq(runs.size(), 3, "no duplicates")
	assert_false(runs[0].has("legacy"), "the new run is a full line")
	_done()


func test_an_old_line_without_new_fields_still_reads() -> void:
	var line := {"result": "fall"}
	assert_eq(RunHistory.cards_of(line).size(), 0)
	assert_true(RunHistory.setup_text(line).begins_with("Grade 0"))
	var t := RunHistory.totals([line, {"result": "summit", "metres": 900, "best_move": 41.5}])
	assert_eq(int(t.summits), 1)
	assert_eq(int(t.best_metres), 900)

