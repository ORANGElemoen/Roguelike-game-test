class_name RunHistory
extends RefCounted
## Past runs (v0.3, 27 Dec 2026): one line for every finished run of a
## profile, newest first, for the Past runs screen (RunHistoryPanel, from
## Progress). Each line keeps how high the run got, its biggest move, the
## cards it climbed with (and how often each was played), its gear and how
## it ended.
##
## Kept per profile, beside the profile's other files, in
## user://profiles/profile_N/history.json (SaveProfiles), so deleting a
## profile deletes its history too. A profile from before this screen has
## no history file yet: the first time one is read, the short "recent"
## list the profile already kept (its last 8 runs: result, grade, kit and
## score) comes in as older lines marked "legacy", so nothing goes blank.
##
## Only finished runs are written (a summit or a fall), the same runs
## PlayerProfile.record_run() counts. Nothing is sent anywhere.

const FILE := "history.json"
const VERSION := 1
## The newest runs kept; older ones drop off the end.
const KEEP := 100
## How many most-played cards a line names first.
const TOP_PLAYED := 3

## "" = the active profile's file; tests point this somewhere else.
static var path: String = ""


## The history file of profile [param n] (0 = the active one).
static func file_path(n: int = 0) -> String:
	if path != "" and n == 0:
		return path
	return SaveProfiles.profile_dir(n).path_join(FILE)


# ---- Reading and writing ------------------------------------------------------------

## Profile [param n]'s past runs, newest first. When the profile has no
## history file yet, [param profile]'s short recent list comes in as older
## lines (and is written, so it only happens once).
static func entries(n: int = 0, profile: PlayerProfile = null) -> Array:
	var p := file_path(n)
	if not FileAccess.file_exists(p):
		var old := from_recent(profile.recent if profile != null else [])
		if not old.is_empty():
			_write(p, old)
		return old
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return []
	var json := JSON.new()
	var ok := json.parse(f.get_as_text()) == OK
	f.close()
	if not ok or not json.data is Dictionary:
		return []
	var out: Array = []
	for e in json.data.get("runs", []):
		if e is Dictionary:
			out.append(e)
	return out


## Adds finished run [param e] at the top of the active profile's history
## ([param stats] is its RunStats; [param profile] seeds an empty history
## from its recent list first). Call before PlayerProfile.record_run(),
## which adds the run to that list too. Returns the line written.
static func record(e: ExpeditionState, stats: RunStats, profile: PlayerProfile = null) -> Dictionary:
	var line := make(e, stats)
	if line.is_empty():
		return line
	var all := entries(0, profile)
	all.push_front(line)
	if all.size() > KEEP:
		all.resize(KEEP)
	_write(file_path(), all)
	return line


static func _write(p: String, runs: Array) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(p.get_base_dir()))
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		push_warning("Could not save the run history: %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify({"version": VERSION, "runs": runs}, "\t"))
	f.close()
	return true


# ---- One line ------------------------------------------------------------------------

## Everything the Past runs screen shows about finished run [param e]
## ({} while it is still being climbed).
static func make(e: ExpeditionState, stats: RunStats) -> Dictionary:
	if e == null or e.status == ExpeditionState.Status.CLIMBING:
		return {}
	if stats == null:
		stats = RunStats.begin(e)
	var won := e.status == ExpeditionState.Status.WON
	var deck: Array = []
	var gear: Array = []
	var metres := 0
	if e.pitch_mode:
		for k in e.climb_deck:
			deck.append(String(k))
		for g in e.gear:
			gear.append(String(g))
		metres = int(e.metres)
	else:
		if e.deck != null:
			for c in e.deck.owned:
				if c != null:
					deck.append(c.display_name)
		metres = stats.height_climbed()
	var plays := {}
	for s in stats.sections:
		var p: Dictionary = s.get("plays", {})
		for k in p:
			plays[String(k)] = int(plays.get(String(k), 0)) + int(p[k])
	var best := stats.best_section()
	var cur := e.current()
	var stamp := Time.get_datetime_dict_from_system()
	return {
		"v": VERSION,
		"mode": "pitch" if e.pitch_mode else "classic",
		"version": GameVersion.label(),
		"when": "%04d-%02d-%02d %02d:%02d" % [stamp.year, stamp.month, stamp.day, stamp.hour, stamp.minute],
		"unix": int(Time.get_unix_time_from_system()),
		"result": "summit" if won else "fall",
		"ending": ending_of(e),
		"metres": metres,
		"best_move": snappedf(e.best_move, 0.1),
		"best_pitch": {"title": String(best.get("title", "")), "metres": int(best.get("score", 0))} if not best.is_empty() else {},
		"pitches_topped": stats.sections_cleared(),
		"pitches": stats.sections.size(),
		"above": e.above,
		"above_metres": int(e.above_metres),
		"act": cur.act if cur != null else 0,
		"deck": deck,
		"gear": gear,
		"plays": plays,
		"cards_played": stats.moves_climbed(),
		"grade": e.grade,
		"kit": String(e.kit),
		"special": String(e.special),
		"daily_date": e.daily_date,
		"seed": e.seed,
		"name": e.run_name,
		"seconds": int(stats.play_seconds),
		"fingertips": e.fingertips_used,
	}


## How run [param e] ended, in a few plain words: "Reached the summit",
## "Grip ran out on The Lower Slab, Act I", "Summit, then fell 3 pitches above it".
static func ending_of(e: ExpeditionState) -> String:
	if e.status == ExpeditionState.Status.WON:
		if e.above > 0 or e.above_fell:
			var n := e.above
			if e.above_fell:
				return "Summit, then fell %d pitch%s above it" % [n + 1, "" if n == 0 else "es"]
			return "Summit, and %d pitch%s above it" % [n, "" if n == 1 else "es"]
		return "Reached the summit"
	# The last climb that wasn't topped is where the run ended.
	for i in range(e.climb_log.size() - 1, -1, -1):
		var c: Dictionary = e.climb_log[i]
		if not bool(c.get("completed", true)):
			var why := String(c.get("reason", ""))
			if why == "":
				why = "Fell"
			return "%s on %s, %s" % [why, String(c.get("title", "the mountain")), e.act_label(int(c.get("act", 0)))]
	return e.end_reason if e.end_reason != "" else "Sent down"


## Older lines from a profile's recent list (before this screen).
static func from_recent(recent: Array) -> Array:
	var out: Array = []
	for r in recent:
		if not r is Dictionary:
			continue
		var won := String(r.get("result", "fall")) == "summit"
		out.append({
			"v": VERSION,
			"legacy": true,
			"result": "summit" if won else "fall",
			"ending": "Reached the summit" if won else "Sent down",
			"metres": int(r.get("score", 0)),
			"pitches_topped": int(r.get("sections", 0)),
			"grade": int(r.get("grade", 0)),
			"kit": String(r.get("kit", "starter")),
			"special": String(r.get("special", "")),
			"seed": int(r.get("seed", 0)),
			"deck": [],
			"gear": [],
			"plays": {},
		})
	return out


# ---- Reading a line ------------------------------------------------------------------

## [param line]'s cards, most played first: [{"key", "title", "plays",
## "build", "n" (copies in the deck)}]. Cards played but no longer in the
## deck (removed later) are listed too.
static func cards_of(line: Dictionary) -> Array:
	var plays: Dictionary = line.get("plays", {})
	var counts := {}
	var order: Array = []
	for k in line.get("deck", []):
		var key := String(k)
		if not counts.has(key):
			order.append(key)
		counts[key] = int(counts.get(key, 0)) + 1
	for k in plays:
		if not counts.has(String(k)):
			order.append(String(k))
			counts[String(k)] = 0
	var out: Array = []
	var pitch := String(line.get("mode", "pitch")) == "pitch"
	for key in order:
		var title: String = key
		var build := &"any"
		if pitch:
			var c := _card(key)
			if c != null:
				title = c.title + ("+" if c.upgraded else "")
				build = c.build
		out.append({"key": key, "title": title, "plays": int(plays.get(key, 0)), "build": build, "n": int(counts[key])})
	# Most played first; ties keep the deck's order.
	var idx := {}
	for i in out.size():
		idx[out[i].key] = i
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.plays) != int(b.plays):
			return int(a.plays) > int(b.plays)
		return int(idx[a.key]) < int(idx[b.key]))
	return out


## The names of [param line]'s most-played cards, "Crimp ×14".
static func most_played(line: Dictionary, n: int = TOP_PLAYED) -> PackedStringArray:
	var out: PackedStringArray = []
	for c in cards_of(line):
		if int(c.plays) <= 0 or out.size() >= n:
			break
		out.append("%s ×%d" % [String(c.title), int(c.plays)])
	return out


static func _card(key: String) -> PitchCard:
	var id := StringName(key.trim_suffix("+"))
	if not PitchCardLibrary.rows().has(id):
		return null
	return PitchCardLibrary.make(id, key.ends_with("+"))


## [param line]'s gear names, left to right on the rack.
static func gear_names(line: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	for g in line.get("gear", []):
		var gd := PitchGear.get_gear(StringName(g))
		out.append(gd.title if gd != null else String(g))
	return out


## "Grade 2 · Alpinist kit", "Daily Climb · 26 December" or "Challenge · Free Solo".
static func setup_text(line: Dictionary) -> String:
	var special := String(line.get("special", ""))
	if SpecialRuns.is_daily(StringName(special)):
		var d := String(line.get("daily_date", ""))
		return ("Daily Climb · %s" % DailyClimb.pretty(d)) if d != "" else "Daily Climb"
	var r := ChallengeRoutes.route(StringName(special)) if special != "" else {}
	if not r.is_empty():
		return "Challenge · %s" % String(r.name)
	return "Grade %d · %s" % [int(line.get("grade", 0)), kit_name(String(line.get("kit", "starter")))]


static func kit_name(kit: String) -> String:
	if Unlocks.KITS.has(StringName(kit)):
		var p := Unlocks.kit_preset(StringName(kit))
		if p != null and p.display_name != "":
			var low := p.display_name.to_lower()
			return p.display_name if low.ends_with("kit") or low.ends_with("deck") else "%s kit" % p.display_name
	return "%s kit" % kit.capitalize()


## Totals over [param runs]: {"runs", "summits", "best_metres", "best_move",
## "favourite" (the card played most over every run, "" if none)}.
static func totals(runs: Array) -> Dictionary:
	var t := {"runs": runs.size(), "summits": 0, "best_metres": 0, "best_move": 0.0, "favourite": "", "favourite_plays": 0}
	var plays := {}
	for line in runs:
		if String(line.get("result", "")) == "summit":
			t.summits += 1
		t.best_metres = maxi(int(t.best_metres), int(line.get("metres", 0)))
		t.best_move = maxf(float(t.best_move), float(line.get("best_move", 0.0)))
		if String(line.get("mode", "pitch")) != "pitch":
			continue
		var p: Dictionary = line.get("plays", {})
		for k in p:
			var id := String(k).trim_suffix("+")
			plays[id] = int(plays.get(id, 0)) + int(p[k])
	for id in plays:
		if int(plays[id]) > int(t.favourite_plays):
			t.favourite_plays = int(plays[id])
			var c := _card(id)
			t.favourite = c.title if c != null else id
	return t
