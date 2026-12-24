class_name RunLog
extends RefCounted
## A record of each finished run, written as JSON to user://run_logs/
## (Stage 4 of the fun plan, 24 Dec 2026). Playtesters can send the folder
## back, and the files give what Slay the Spire's team balanced from: which
## cards were offered and picked, which builds summit, where Grip went and
## what ended each run. Nothing is sent anywhere; the files stay on the PC.

const DIR := "user://run_logs"
## Older logs past this many are deleted, oldest first.
const KEEP := 300


## Everything worth keeping about finished run [param e].
static func make(e: ExpeditionState) -> Dictionary:
	var build: Array = []
	for c in e.deck.build_cards():
		build.append(String(c.id))
	var hand: Array = []
	for c in e.deck.active_cards():
		hand.append(String(c.id))
	var bench: Array = []
	for c in e.deck.bench():
		bench.append(String(c.id))
	var cur := e.current()
	return {
		"version": GameVersion.label(),
		"finished_at": Time.get_datetime_string_from_system(true),
		"seed": e.seed,
		"grade": e.grade,
		"kit": String(e.kit),
		"result": "summit" if e.status == ExpeditionState.Status.WON else "fall",
		"end_reason": e.end_reason,
		"score": e.score,
		"act_reached": cur.act if cur != null else -1,
		"sections_climbed": e.sections_climbed,
		"build": String(CardBuilds.leading(e.deck)),
		"best_streak": e.best_streak,
		"fingertips_used": e.fingertips_used,
		"cards_removed": e.cards_removed,
		"passives": build,
		"actives": hand,
		"bench": bench,
		"climbs": e.climb_log,
		"offers": e.offers,
	}


## Writes [param e]'s log and returns the file's path ("" if it failed).
static func write(e: ExpeditionState) -> String:
	if DirAccess.make_dir_recursive_absolute(DIR) != OK and not DirAccess.dir_exists_absolute(DIR):
		return ""
	var stamp := Time.get_datetime_string_from_system(true).replace(":", "").replace("-", "").replace("T", "_")
	var path := "%s/run_%s_%d.json" % [DIR, stamp, e.seed]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(JSON.stringify(make(e), "  "))
	f.close()
	_trim()
	return path


## Keeps only the newest KEEP logs.
static func _trim() -> void:
	var files := Array(DirAccess.get_files_at(DIR)).filter(func(n: String) -> bool: return n.ends_with(".json"))
	files.sort()
	while files.size() > KEEP:
		DirAccess.remove_absolute("%s/%s" % [DIR, files.pop_front()])
