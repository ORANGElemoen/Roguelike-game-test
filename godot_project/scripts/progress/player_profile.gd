class_name PlayerProfile
extends RefCounted
## What carries from run to run in one profile (SaveProfiles: each of the
## four profiles has its own profile.json, beside its saved runs): totals over every finished run, the milestones reached
## (Unlocks), the highest grade open (DifficultyGrades) and the last
## grade and kit picked, so Start run offers them again.
##
## Only finished runs count (a summit or a fall): a run abandoned with
## Start run over a save, or still saved, adds nothing yet. record_run()
## adds a finished run and returns what it newly unlocked.

## "" = the active profile's file (SaveProfiles.profile_path()).
const PATH := ""
## Where it was kept before profiles (moved into Profile 1 once).
const LEGACY_PATH := "user://profile.json"
const VERSION := 1

## Where to save; tests point this somewhere else ("" = the active profile).
static var path: String = PATH
## How many pool lines of the morning a profile remembers, so none repeats soon.
const MORNING_RECENT_MAX := 3
static var _current: PlayerProfile = null

var runs_finished: int = 0
var summits: int = 0
var falls: int = 0
var best_score: int = 0
var best_sections: int = 0
## Above the summit (v0.3 endless): the most pitches topped above it in one run.
var best_above: int = 0
## Whether the run just recorded beat best_above (for the end screen; not saved).
var last_above_best: bool = false
## Major challenges (act cruxes) climbed in one run, the best so far.
var best_acts_cleared: int = 0
## Totals over every run.
var sections_climbed: int = 0
var traders_visited: int = 0
## Runs that finished with at least one "+" card in the deck.
var upgraded_runs: int = 0
## Kits and ladders (Stage 8): each starting kit climbs its own grade
## ladder. kit_grades is kit id -> the highest grade open for that kit (a
## kit not listed has only grade 0); a summit with a kit at its highest open
## grade opens the next grade for that kit alone.
var kit_grades: Dictionary = {}
## Kit id -> the grades that kit has reached the summit at, lowest first
## (the ticks on the Progress screen's ladder grid).
var kit_summits: Dictionary = {}
## Card family id -> the highest grade a summit was reached at with that
## card in the deck (the chalk mark on its face; Stage 8).
var card_grades: Dictionary = {}
## v0.3 climbing cards keep their chalk marks in card_grades under this prefix.
const PITCH_MARK := "pitch:"
## The highest grade open on any kit (0 until the first summit). Setting
## it opens grades 0 to [param value] on every kit, which is what a profile
## from before Stage 8 had (and what tests and captures use as a shortcut).
var highest_grade: int:
	get:
		var top := 0
		for k in kit_grades:
			top = maxi(top, int(kit_grades[k]))
		return top
	set(value):
		value = DifficultyGrades.clamp_grade(value)
		kit_grades = {}
		for k in Unlocks.KITS:
			kit_grades[String(k)] = value
## The highest grade a summit was reached at (-1 = no summit yet).
var best_summit_grade: int = -1
## Summits at each grade, as {"0": n, ...}.
var summits_by_grade: Dictionary = {}
## Milestone ids reached (Unlocks.MILESTONES).
var unlocked: Array[String] = []
## Picked on the run setup screen last time.
var last_grade: int = 0
var last_kit: String = "starter"
## The last few runs, newest first: {"result", "grade", "kit", "score", "sections", "seed"}.
var recent: Array = []
const RECENT_MAX := 8
## The story (LoreText): the opening has played, and which of June's
## register pages (by grade) a summit has brought back.
var opening_seen: bool = false
## The first v0.3 pitch's lesson (moves, Brace, End turn) has been finished.
var pitch_lesson_done: bool = false
## The morning at the inn (RunOpening): runs started (the marks on the tally
## board), the lines that play once and have played, and the last few lines
## from the pools, so a morning doesn't repeat them.
var runs_started: int = 0
var morning_seen: Array[String] = []
var morning_recent: Array[String] = []
var pages_read: Array[int] = []
## The tally board (v0.2, TallyBoard): lines earned, the ones not yet
## chalked on in a morning, and summits signed while named Gerald.
var board: Array[String] = []
var board_new: Array[String] = []
var gerald_summits: int = 0
## The chalk line (Stage 7, ChalkLine): every finished run's score, added
## up. Profiles from before Stage 7 start from their best score, so a
## player who already scored big has the first marks open at once (the
## runs before were never added up, so that's the most that can be shown
## honestly).
var lifetime_score: int = 0
## v0.3's chalk line and records, in metres: every v0.3 run's metres added
## up, and the most in one run. Kept apart from v0.2's points so the two
## scales never mix (ChalkLine.PITCH_STEPS, Unlocks' score milestone).
var pitch_lifetime_metres: int = 0
var pitch_best_metres: int = 0
## The lifetime total before the last recorded run (-1 = none recorded
## since loading), for the end screen's chalk line. Not saved.
var last_chalk_before: int = -1
## Mags's guidebook (Guidebook): the goals ticked, by id.
var goals_done: Array[String] = []
## The Daily Climb (Stage 9, DailyClimb): the best score of each day's
## climb, as {"YYYY-MM-DD": score}, and how many Daily Climbs were finished
## in all. Never "days in a row": missing a day costs nothing.
var daily_best: Dictionary = {}
var daily_played: int = 0
## Challenge routes summited (ChallengeRoutes), by id. Each opens the next.
var challenges_done: Array[String] = []
## The last Daily Climb recorded since loading, for the end screen:
## {"date", "score", "before" (-1 = first today), "best" (a new best for
## that day)}. Not saved.
var last_daily: Dictionary = {}
## How the profile shows on the menus (ProfileEditPanel): a name ("" =
## "Profile N"), a colour (ProfileLook.COLORS) and a picture
## (ProfileLook.AVATARS, by id); -1 and "" mean the profile slot's default.
var display_name: String = ""
var color_index: int = -1
var avatar_id: String = ""
## The file it was read from, so it saves back there even after the
## player switches profile ("" = wherever file() points).
var _file: String = ""


## The profile on disk (loaded once, then kept).
static func current() -> PlayerProfile:
	if _current == null:
		_current = load_profile()
	return _current


## Forgets the loaded profile (tests, or after changing path).
static func reset_cache() -> void:
	_current = null


## The file this profile is saved to.
static func file() -> String:
	return path if path != "" else SaveProfiles.profile_path()


static func exists() -> bool:
	return FileAccess.file_exists(file())


static func delete() -> void:
	if exists():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file()))
	_current = null


static func load_profile() -> PlayerProfile:
	return load_from(file())


## Reads the profile at [param p] (a new, empty one if there is none).
static func load_from(p: String) -> PlayerProfile:
	var prof := PlayerProfile.new()
	prof._file = p
	if not FileAccess.file_exists(p):
		return prof
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return prof
	var json := JSON.new()
	var ok := json.parse(f.get_as_text()) == OK
	f.close()
	if ok and json.data is Dictionary:
		prof.from_dict(json.data)
		# Profiles from before the tally board get the lines they've earned.
		TallyBoard.update(prof)
	return prof


func save() -> bool:
	var to := _file if _file != "" else file()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(to.get_base_dir()))
	var f := FileAccess.open(to, FileAccess.WRITE)
	if f == null:
		push_warning("Could not save the profile: %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.close()
	return true


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"runs_finished": runs_finished,
		"summits": summits,
		"falls": falls,
		"best_score": best_score,
		"best_sections": best_sections,
		"best_above": best_above,
		"best_acts_cleared": best_acts_cleared,
		"sections_climbed": sections_climbed,
		"traders_visited": traders_visited,
		"upgraded_runs": upgraded_runs,
		# Kept so a build from before Stage 8 can still read the profile.
		"highest_grade": highest_grade,
		"kit_grades": kit_grades.duplicate(),
		"kit_summits": kit_summits.duplicate(true),
		"card_grades": card_grades.duplicate(),
		"best_summit_grade": best_summit_grade,
		"summits_by_grade": summits_by_grade,
		"unlocked": Array(unlocked),
		"last_grade": last_grade,
		"last_kit": last_kit,
		"recent": recent,
		"opening_seen": opening_seen,
		"pitch_lesson_done": pitch_lesson_done,
		"runs_started": runs_started,
		"morning_seen": Array(morning_seen),
		"morning_recent": Array(morning_recent),
		"pages_read": Array(pages_read),
		"board": Array(board),
		"board_new": Array(board_new),
		"gerald_summits": gerald_summits,
		"lifetime_score": lifetime_score,
		"pitch_lifetime_metres": pitch_lifetime_metres,
		"pitch_best_metres": pitch_best_metres,
		"goals_done": Array(goals_done),
		"daily_best": daily_best,
		"daily_played": daily_played,
		"challenges_done": Array(challenges_done),
		"display_name": display_name,
		"color_index": color_index,
		"avatar_id": avatar_id,
	}


func from_dict(d: Dictionary) -> void:
	runs_finished = int(d.get("runs_finished", 0))
	summits = int(d.get("summits", 0))
	falls = int(d.get("falls", 0))
	best_score = int(d.get("best_score", 0))
	best_sections = int(d.get("best_sections", 0))
	best_above = int(d.get("best_above", 0))
	best_acts_cleared = int(d.get("best_acts_cleared", 0))
	sections_climbed = int(d.get("sections_climbed", 0))
	traders_visited = int(d.get("traders_visited", 0))
	upgraded_runs = int(d.get("upgraded_runs", 0))
	_read_ladders(d)
	best_summit_grade = int(d.get("best_summit_grade", -1))
	summits_by_grade = {}
	var sbg: Variant = d.get("summits_by_grade", {})
	if sbg is Dictionary:
		for k in sbg:
			summits_by_grade[str(k)] = int(sbg[k])
	unlocked.clear()
	for id in d.get("unlocked", []):
		unlocked.append(String(id))
	last_grade = int(d.get("last_grade", 0))
	last_kit = String(d.get("last_kit", "starter"))
	opening_seen = bool(d.get("opening_seen", false))
	pitch_lesson_done = bool(d.get("pitch_lesson_done", false))
	# Profiles from before the morning count their finished runs as started.
	runs_started = maxi(int(d.get("runs_started", 0)), runs_finished)
	morning_seen.clear()
	for id in d.get("morning_seen", []):
		morning_seen.append(String(id))
	morning_recent.clear()
	for id in d.get("morning_recent", []):
		morning_recent.append(String(id))
	display_name = ProfileLook.clean_name(String(d.get("display_name", "")))
	color_index = clampi(int(d.get("color_index", -1)), -1, ProfileLook.COLORS.size() - 1)
	avatar_id = String(d.get("avatar_id", ""))
	if ProfileLook.avatar_index(avatar_id) < 0:
		avatar_id = ""
	pages_read.clear()
	for g in d.get("pages_read", []):
		if not pages_read.has(int(g)):
			pages_read.append(int(g))
	gerald_summits = int(d.get("gerald_summits", 0))
	# Before Stage 7 nothing added runs up: start from the best score.
	lifetime_score = maxi(int(d.get("lifetime_score", best_score)), 0)
	pitch_lifetime_metres = maxi(int(d.get("pitch_lifetime_metres", 0)), 0)
	pitch_best_metres = maxi(int(d.get("pitch_best_metres", 0)), 0)
	goals_done.clear()
	for id in d.get("goals_done", []):
		if not goals_done.has(String(id)) and not Guidebook.goal(StringName(id)).is_empty():
			goals_done.append(String(id))
	daily_best = {}
	var db: Variant = d.get("daily_best", {})
	if db is Dictionary:
		for k in db:
			if DailyClimb.day_number(str(k)) >= 0:
				daily_best[str(k)] = maxi(int(db[k]), 0)
	daily_played = maxi(int(d.get("daily_played", 0)), 0)
	challenges_done.clear()
	for id in d.get("challenges_done", []):
		if not challenges_done.has(String(id)) and ChallengeRoutes.is_route(StringName(id)):
			challenges_done.append(String(id))
	board.clear()
	for id in d.get("board", []):
		if not board.has(String(id)):
			board.append(String(id))
	board_new.clear()
	for id in d.get("board_new", []):
		if board.has(String(id)) and not board_new.has(String(id)):
			board_new.append(String(id))
	recent = []
	var r: Variant = d.get("recent", [])
	if r is Array:
		for run in r:
			if run is Dictionary:
				recent.append({"result": String(run.get("result", "")), "grade": int(run.get("grade", 0)), "kit": String(run.get("kit", "starter")), "score": int(run.get("score", 0)), "sections": int(run.get("sections", 0)), "seed": int(run.get("seed", 0)), "acts": int(run.get("acts", 0)), "new_page": bool(run.get("new_page", false)), "special": String(run.get("special", ""))})
	if not d.has("kit_summits"):
		# From before Stage 8: the summits in the last few runs say which kit
		# summited at which grade, so those ticks are true. Older summits
		# didn't keep their kit, so they get no tick (their grades stay open).
		for run in recent:
			if String(run.result) == "summit":
				# A Daily Climb or challenge route counts as Grade 0 (Stage 9).
				_tick_summit(String(run.kit), 0 if String(run.get("special", "")) != "" else int(run.grade))


## Reads the kit ladders and card marks from [param d]. A profile from
## before Stage 8 has one "highest_grade" for every kit. Migration: every
## kit keeps that grade open. Under the old rule a summit opened the grade
## for every kit, so the player earned it on every kit; opening it on the
## starter alone would take away grades a player was already climbing with
## another kit, and nothing earned is ever taken back.
func _read_ladders(d: Dictionary) -> void:
	kit_grades = {}
	var kg: Variant = d.get("kit_grades", null)
	if kg is Dictionary:
		for k in kg:
			kit_grades[str(k)] = DifficultyGrades.clamp_grade(int(kg[k]))
	else:
		highest_grade = int(d.get("highest_grade", 0))
	kit_summits = {}
	var ks: Variant = d.get("kit_summits", {})
	if ks is Dictionary:
		for k in ks:
			if ks[k] is Array:
				for g in ks[k]:
					_tick_summit(str(k), int(g))
	card_grades = {}
	var cg: Variant = d.get("card_grades", {})
	if cg is Dictionary:
		for k in cg:
			card_grades[str(k)] = DifficultyGrades.clamp_grade(int(cg[k]))


## The name shown for this profile in slot [param n]: its own, or "Profile N".
func name_in_slot(n: int) -> String:
	return display_name if display_name != "" else "Profile %d" % n


## Its colour index, or slot [param n]'s default.
func color_in_slot(n: int) -> int:
	return color_index if color_index >= 0 else ProfileLook.default_color(n)


## Its picture index, or slot [param n]'s default.
func avatar_in_slot(n: int) -> int:
	var i := ProfileLook.avatar_index(avatar_id)
	return i if i >= 0 else ProfileLook.default_avatar(n)


## Sets the name, colour and picture and saves.
func set_look(p_name: String, p_color: int, p_avatar: int) -> void:
	display_name = ProfileLook.clean_name(p_name)
	color_index = clampi(p_color, 0, ProfileLook.COLORS.size() - 1)
	avatar_id = ProfileLook.AVATARS[clampi(p_avatar, 0, ProfileLook.AVATARS.size() - 1)].id
	save()


func has_read_page(grade: int) -> bool:
	return pages_read.has(grade)


## Marks June's page for [param grade] as read and saves. Returns true if
## it's new.
func read_page(grade: int) -> bool:
	if pages_read.has(grade):
		return false
	pages_read.append(grade)
	pages_read.sort()
	TallyBoard.update(self)
	save()
	return true


## The last finished run brought back a new page of June's (the morning
## after asks how she was). Saves.
func mark_last_run_new_page() -> void:
	if not recent.is_empty():
		recent[0]["new_page"] = true
		save()


## A run starts: one more mark on the tally board, and the morning's line
## [param line_id] remembered ([param once]: it never plays again; else it's
## kept with the last few so the pools don't repeat). Saves.
func start_run(line_id: String = "", once: bool = false) -> void:
	runs_started += 1
	# The morning before this run chalked the new board lines on.
	board_new.clear()
	if line_id != "":
		if once:
			if not morning_seen.has(line_id):
				morning_seen.append(line_id)
		else:
			morning_recent.push_front(line_id)
			if morning_recent.size() > MORNING_RECENT_MAX:
				morning_recent.resize(MORNING_RECENT_MAX)
	save()


## The opening has played; saves.
func see_opening() -> void:
	if not opening_seen:
		opening_seen = true
		save()


func has_unlocked(milestone_id: StringName) -> bool:
	return unlocked.has(String(milestone_id))


## Grades open to pick with [param kit] (any kit when empty): 0 to that
## kit's highest open grade.
func grade_open(grade: int, kit: StringName = &"") -> bool:
	return grade >= 0 and grade <= (highest_grade if kit == &"" else kit_top_grade(kit))


## The highest grade open for [param kit] (0 until it summits).
func kit_top_grade(kit: StringName) -> int:
	return DifficultyGrades.clamp_grade(int(kit_grades.get(String(kit), 0)))


## The grades [param kit] has reached the summit at, lowest first.
func kit_summit_grades(kit: StringName) -> Array[int]:
	var out: Array[int] = []
	for g in kit_summits.get(String(kit), []):
		out.append(int(g))
	return out


## Whether [param kit] has reached the summit at [param grade].
func kit_summited(kit: StringName, grade: int) -> bool:
	return kit_summits.get(String(kit), []).has(grade)


## The highest grade [param kit] has summited at (-1 = never).
func kit_best_grade(kit: StringName) -> int:
	var best := -1
	for g in kit_summit_grades(kit):
		best = maxi(best, g)
	return best


## The highest grade a summit was reached at with a card of [param family]
## in the deck (-1 = none yet). Takes a card id or a family id.
func card_grade(family: StringName) -> int:
	var f := String(CardUpgrades.family_id(family))
	return int(card_grades.get(f, -1)) if card_grades.has(f) else -1


## The chalk mark of v0.3 climbing card [param id] (-1 = none yet).
func pitch_card_grade(id: StringName) -> int:
	var f := PITCH_MARK + String(id).trim_suffix("+")
	return int(card_grades.get(f, -1)) if card_grades.has(f) else -1


## How many card families carry a chalk mark (v0.3 climbing cards in a
## v0.3 game, v0.2 families otherwise).
func cards_marked() -> int:
	var n := 0
	for k in card_grades:
		if String(k).begins_with(PITCH_MARK) == ExpeditionGame.use_pitch:
			n += 1
	return n


func _tick_summit(kit: String, grade: int) -> void:
	grade = DifficultyGrades.clamp_grade(grade)
	var list: Array = kit_summits.get(kit, [])
	if not list.has(grade):
		list.append(grade)
		list.sort()
	kit_summits[kit] = list


## Whether Start run should show the setup screen: once there is a choice
## to make (a grade above 0, or a second kit).
func has_choices() -> bool:
	return highest_grade > 0 or Unlocks.open_kits(self).size() > 1


## What a finished expedition did, read from its state: acts cleared,
## traders visited, upgraded cards. {} while it's still climbing.
static func summarize(e: ExpeditionState) -> Dictionary:
	if e == null or e.status == ExpeditionState.Status.CLIMBING:
		return {}
	var acts := 0
	var traders := 0
	var last := e.visited.size() - 1
	for i in e.visited.size():
		var n := e.map.node(e.visited[i])
		if n == null:
			continue
		if n.kind == MapNode.Kind.CRUX and not (i == last and e.status == ExpeditionState.Status.LOST):
			acts += 1
		elif n.kind == MapNode.Kind.SHOP:
			traders += 1
	var upgraded := false
	if e.pitch_mode:
		upgraded = e.climb_deck.any(func(k: String) -> bool: return k.ends_with("+"))
	elif e.deck != null:
		for c in e.deck.owned:
			if c.is_plus:
				upgraded = true
				break
	return {
		"won": e.status == ExpeditionState.Status.WON,
		"score": e.score,
		"sections": e.sections_climbed,
		"acts_cleared": acts,
		"traders": traders,
		"upgraded": upgraded,
		"grade": e.grade,
		"kit": String(e.kit),
		"seed": e.seed,
		"special": String(e.special),
		"daily_date": e.daily_date,
	}


## Adds a finished run. Returns what it opened, as a list of
## {"text": "...", "kind": "milestone" | "grade"}, in order, and saves.
func record_run(e: ExpeditionState, save_now: bool = true) -> Array:
	var r := summarize(e)
	if r.is_empty():
		return []
	runs_finished += 1
	# A run started some other way (a test, an old save) still has its mark.
	runs_started = maxi(runs_started, runs_finished)
	# A Daily Climb or a challenge route (Stage 9) counts like any run, but
	# on the grade ladders, for card marks and June's pages it's a Grade 0
	# climb with its kit: its rules aren't a grade's, so Big Wall Only
	# (Grade 3 rules) can't open Grade 4 early.
	var special := StringName(r.special)
	var ladder_grade := ladder_grade_of(e)
	if r.won:
		summits += 1
		var key := str(ladder_grade)
		summits_by_grade[key] = int(summits_by_grade.get(key, 0)) + 1
		best_summit_grade = maxi(best_summit_grade, ladder_grade)
		_tick_summit(String(r.kit), ladder_grade)
		# Every card in the deck at the summit keeps the grade, in chalk.
		if e.pitch_mode:
			for k in e.climb_deck:
				var pf := PITCH_MARK + String(k).trim_suffix("+")
				card_grades[pf] = maxi(int(card_grades.get(pf, -1)), ladder_grade)
		elif e.deck != null:
			for c in e.deck.owned:
				if c == null:
					continue
				var f := String(c.family_id())
				card_grades[f] = maxi(int(card_grades.get(f, -1)), ladder_grade)
		if TallyBoard.is_gerald(display_name):
			gerald_summits += 1
	else:
		falls += 1
	best_score = maxi(best_score, int(r.score))
	best_sections = maxi(best_sections, int(r.sections))
	last_above_best = e.above > best_above
	best_above = maxi(best_above, e.above)
	best_acts_cleared = maxi(best_acts_cleared, int(r.acts_cleared))
	sections_climbed += int(r.sections)
	traders_visited += int(r.traders)
	if r.upgraded:
		upgraded_runs += 1
	recent.push_front({"result": "summit" if r.won else "fall", "grade": int(r.grade), "kit": r.kit, "score": int(r.score), "sections": int(r.sections), "seed": int(r.seed), "acts": int(r.acts_cleared), "new_page": false, "special": String(special)})
	if recent.size() > RECENT_MAX:
		recent.resize(RECENT_MAX)
	last_chalk_before = chalk_total()
	if e.pitch_mode:
		pitch_lifetime_metres += maxi(int(r.score), 0)
		pitch_best_metres = maxi(pitch_best_metres, int(r.score))
	else:
		lifetime_score += maxi(int(r.score), 0)
	var news := []
	for m in Unlocks.milestones():
		if not has_unlocked(m.id) and Unlocks.met(m, self):
			unlocked.append(String(m.id))
			var gift: String = LoreText.milestone_gift(m.id)
			news.append({"kind": "milestone", "id": m.id, "text": ("%s: %s is unlocked." % [m.done, Unlocks.reward_text(m)]) + ((" " + gift) if gift != "" else "")})
	if SpecialRuns.is_daily(special):
		record_daily(String(r.daily_date), int(r.score), false)
	elif r.won and ChallengeRoutes.is_route(special) and finish_challenge(special, false):
		var cr := ChallengeRoutes.route(special)
		var nxt := ChallengeRoutes.next_after(special)
		var opened := (" %s is open." % String(nxt.name)) if not nxt.is_empty() else " That's every route on the board."
		news.append({"kind": "challenge", "id": special, "text": "Challenge route: %s, done.%s" % [String(cr.name), opened]})
	# A summit at the kit's highest open grade opens that kit's next grade
	# (Stage 8: each kit climbs its own ladder; a Daily Climb or challenge
	# route counts as Grade 0 with its kit).
	var kit := StringName(r.kit)
	if r.won and Unlocks.KITS.has(kit):
		var top := kit_top_grade(kit)
		if ladder_grade >= top and top < DifficultyGrades.MAX:
			var next := ladder_grade + 1
			kit_grades[String(kit)] = next
			var kit_name := Unlocks.kit_preset(kit).display_name
			news.append({"kind": "grade", "id": next, "kit": String(kit), "text": "%s is open for the %s kit. %s" % [DifficultyGrades.label(next), kit_name, DifficultyGrades.rule_text(next, e.config_base())]})
	# The chalk line's marks this run passed (Stage 7).
	var steps := ChalkLine.steps()
	for i in steps.size():
		var st: Dictionary = steps[i]
		if last_chalk_before < int(st.at) and chalk_total() >= int(st.at):
			news.append({"kind": "chalk", "id": i, "text": "Chalk line at %s: %s is unlocked." % [ChalkLine.amount(int(st.at)), ChalkLine.reward_text(st)]})
	# Mags's guidebook: goals this run did for the first time.
	for gid in Guidebook.tick(self, e):
		var g := Guidebook.goal(StringName(gid))
		news.append({"kind": "goal", "id": StringName(gid), "text": "Guidebook: %s. %s: \"%s\"" % [String(g.title), String(g.who), String(g.tick)]})
	TallyBoard.update(self)
	if save_now:
		save()
	return news


## The chalk line's total for the game being played: v0.3 metres or v0.2 points.
func chalk_total() -> int:
	return pitch_lifetime_metres if ExpeditionGame.use_pitch else lifetime_score


## The grade [param e] counts as on the grade ladder (and for June's
## pages): its own, or 0 for a Daily Climb or a challenge route.
static func ladder_grade_of(e: ExpeditionState) -> int:
	if e == null or e.special != &"":
		return 0
	return e.grade


## A Daily Climb on [param date] finished with [param score]: one more
## played, and the day's best kept. Returns (and keeps in last_daily)
## {"date", "score", "before" (the day's best before, -1 if none),
## "best" (true when it beat it, or was the day's first)}.
func record_daily(date: String, score: int, save_now: bool = true) -> Dictionary:
	if date == "":
		date = DailyClimb.today()
	daily_played += 1
	var before := best_daily(date)
	var best := score > before
	if best:
		daily_best[date] = maxi(score, 0)
	last_daily = {"date": date, "score": score, "before": before, "best": best}
	if save_now:
		save()
	return last_daily


## The best Daily Climb score on [param date] (-1 if none was finished).
func best_daily(date: String) -> int:
	return int(daily_best.get(date, -1))


## The best Daily Climb score on any day (-1 if none was finished).
func best_daily_ever() -> int:
	var out := -1
	for k in daily_best:
		out = maxi(out, int(daily_best[k]))
	return out


## Ticks challenge route [param id] as summited. Returns true if it's new.
func finish_challenge(id: StringName, save_now: bool = true) -> bool:
	if not ChallengeRoutes.is_route(id) or challenges_done.has(String(id)):
		return false
	challenges_done.append(String(id))
	if save_now:
		save()
	return true


## Remembers the setup picked for the next Start run.
func remember_setup(grade: int, kit: StringName) -> void:
	last_grade = clampi(grade, 0, highest_grade)
	last_kit = String(kit)
	save()
