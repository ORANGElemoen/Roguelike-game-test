class_name RunOpening
extends RefCounted
## The morning at the Sent-Down Inn before every run (Orange's pick, 24 Dec
## 2026; documentation/RUN_OPENING.md). Mags at the inn says one line,
## picked from what happened last time; then, in the full version, Jeff
## winds Nana's watch and the mountain shifts; last, on a black screen, the
## run's tally mark chalks itself on. GameShell plays the panels in
## its StoryScene once the mountain is built, then the map camera glides
## from the inn to base camp (MountainView.glide_from_inn).
##
## Which line, first match wins:
##   1. the first run on the profile
##   2. the first run at a grade (1 to 8)
##   3. the morning after a summit that brought a new page ("How was she?")
##   4. a run milestone (10, 25, 50, 100) or the tenth fall (the cushion)
##   5. the first run with a starting kit
##   6. after a fall, by the act he fell in (a pool of 3 per act)
##   7. after a summit with no new page (a pool of 3)
##   8. any other morning (a pool of 10)
## 1 to 5 play once each (PlayerProfile.morning_seen); the pools skip the
## last few lines played (PlayerProfile.morning_recent).
##
## Presentation only: the simulation never reads any of it.

## GameSettings.run_opening.
enum Mode { AUTO, FULL, SHORT, OFF }
const MODE_NAMES: Array[String] = ["Auto", "Full", "Short", "Off"]
## Auto plays the full morning on runs 1 to this, and on special mornings.
const FULL_RUNS := 3
## The inn painting, and the one it borrows until it's painted.
const INN_ART := &"inn_morning"
const INN_ART_FALLBACK := &"opening_4_inn_door"
## How long the tally on black stays up, in seconds (the newest mark takes
## about half a second to chalk on).
const TALLY_TIME := 1.6
## New tally board lines on that beat: at most this many, and this much
## longer on screen for each.
const BOARD_LINES_MAX := 3
const BOARD_LINE_TIME := 1.3
const WATCH_ART := &"opening_3_watch"
## The inn's music under the whole morning.
const MUSIC := "music/sent_down_inn"


## This morning's line for [param profile], about to start a run at
## [param grade] with [param kit]: {"id", "once", "special", "text",
## "voices"}. "text" is the caption ("Mags: \"...\"").
static func choose(profile: PlayerProfile, grade: int, kit: StringName) -> Dictionary:
	var seen := profile.morning_seen
	var run_no := profile.runs_started + 1
	var last: Dictionary = profile.recent[0] if not profile.recent.is_empty() else {}
	# 1. The very first morning.
	if profile.runs_started == 0 and not seen.has("first"):
		return _mags("first", LoreText.MORNING_FIRST, true)
	# 2. A new grade.
	var g := clampi(grade, 0, LoreText.MORNING_GRADE.size() - 1)
	if g > 0 and not seen.has("grade_%d" % g):
		return _mags("grade_%d" % g, LoreText.MORNING_GRADE[g], true)
	# 3. The morning after a new page.
	if String(last.get("result", "")) == "summit" and bool(last.get("new_page", false)):
		var pg := clampi(int(last.get("grade", 0)), 0, LoreText.MORNING_PAGE_REPLIES.size() - 1)
		if not seen.has("page_%d" % pg):
			var reply: String = LoreText.MORNING_PAGE_REPLIES[pg]
			return {
				"id": "page_%d" % pg, "once": true, "special": true,
				"text": "Mags: \"%s\"   Jeff: \"%s\"" % [LoreText.MORNING_HOW_WAS_SHE, reply],
				"voices": ["mags_morning_how_was_she", "jeff_morning_page_%d" % pg],
			}
	# 4. Milestones on the tally.
	if LoreText.MORNING_RUNS.has(run_no) and not seen.has("run_%d" % run_no):
		return _mags("run_%d" % run_no, LoreText.MORNING_RUNS[run_no], true)
	if profile.falls >= LoreText.MORNING_CUSHION_FALLS and not seen.has("cushion"):
		return _mags("cushion", LoreText.MORNING_CUSHION, true)
	# 5. A starting kit's first outing.
	if LoreText.MORNING_KITS.has(kit) and not seen.has("kit_%s" % kit):
		return _mags("kit_%s" % kit, LoreText.MORNING_KITS[kit], true)
	# 6 to 8. The pools.
	var pool: Array = LoreText.MORNING_ANY
	var prefix := "any"
	if String(last.get("result", "")) == "fall":
		var act := clampi(int(last.get("acts", 0)), 0, LoreText.MORNING_AFTER_FALL.size() - 1)
		pool = LoreText.MORNING_AFTER_FALL[act]
		prefix = "fall_act%d" % (act + 1)
	elif String(last.get("result", "")) == "summit":
		pool = LoreText.MORNING_NO_PAGE
		prefix = "no_page"
	var i := _pick(pool.size(), prefix, run_no, profile.morning_recent)
	var r := _mags("%s_%02d" % [prefix, i + 1], pool[i], false)
	r.special = false
	return r


## The panels for the morning: Mags at the inn, then (full) the watch,
## then Jeff walking out of the inn (the film, full or short), then the
## last beat before the map: a black screen with the tally marks, the
## newest one chalking itself on (Orange's ask, 24 Dec 2026).
## [param mode] is GameSettings.run_opening; [param where] is the line on
## the watch panel naming the act and its weather; [param grade_line] names
## the grade's rule ("" at Grade 0). Empty with the opening off.
static func panels(profile: PlayerProfile, grade: int, kit: StringName, mode: int, where: String = "", grade_line: String = "") -> Array:
	if mode == Mode.OFF:
		return []
	var line := choose(profile, grade, kit)
	var inn := {
		"art": INN_ART, "art_fallback": INN_ART_FALLBACK,
		"text": line.text, "voices": line.voices, "line_id": line.id, "once": line.once,
		"music": MUSIC, "auto": true,
	}
	var out: Array = [inn]
	var full := is_full(profile, mode, bool(line.special))
	if full:
		var watch := LoreText.MORNING_WATCH % where
		if grade_line != "":
			watch += "\n" + grade_line
		out.append({"art": WATCH_ART, "text": watch.strip_edges(), "voices": [], "music": MUSIC, "auto": true})
	# GameShell adds "mountain" (today's mountain, the route map's mesh).
	out.append({"kind": "film", "full": full, "text": "", "voices": [], "music": MUSIC})
	var tally := tally_facts(profile)
	out.append({"kind": "tally", "text": "", "voices": [], "tally": tally, "music": MUSIC, "auto": true, "auto_after": TALLY_TIME + BOARD_LINE_TIME * (tally.board as Array).size()})
	return out


## Full or short: Full always, Short never, Auto on the first few runs and
## on special mornings.
static func is_full(profile: PlayerProfile, mode: int, special: bool) -> bool:
	match mode:
		Mode.FULL:
			return true
		Mode.SHORT, Mode.OFF:
			return false
	return profile.runs_started < FULL_RUNS or special


## The tally this morning, counting the run about to start: {"runs"},
## and the tally board lines earned since the last morning, chalked on
## under the marks: {"board": [line, ...]} (at most BOARD_LINES_MAX).
static func tally_facts(profile: PlayerProfile) -> Dictionary:
	var lines: Array = []
	for id in profile.board_new:
		if lines.size() < BOARD_LINES_MAX:
			lines.append(TallyBoard.text(StringName(id)))
	return {"runs": profile.runs_started + 1, "board": lines}


## A pool line: starts at a place set by the run number and skips the lines
## played lately.
static func _pick(n: int, prefix: String, run_no: int, recent: Array[String]) -> int:
	var start := (run_no * 7) % n
	for k in n:
		var i := (start + k) % n
		if not recent.has("%s_%02d" % [prefix, i + 1]):
			return i
	return start


static func _mags(id: String, text: String, once: bool) -> Dictionary:
	return {"id": id, "once": once, "special": once, "text": "Mags: \"%s\"" % text, "voices": ["mags_morning_%s" % id]}
