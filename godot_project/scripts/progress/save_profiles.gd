class_name SaveProfiles
extends RefCounted
## Four player profiles, each with its own progress and its own saved runs.
##
## Each profile keeps, in its own folder (user://profiles/profile_N/):
##   profile.json   unlocks, grades, June's pages, the Summit Log totals,
##                  the last grade and kit picked (PlayerProfile)
##   tutorial.cfg   which guided-climb tips it has seen (TutorialProgress)
##   run_1.json ..  up to RUN_SLOTS saved runs (RunSave)
## Settings (sound, brightness, display, controller) stay shared by every
## profile in user://settings.cfg.
##
## user://profiles/profiles.json remembers which profile was played last.
## The first time the game starts with profiles, the files from before
## (user://run_save.json, profile.json, tutorial.cfg) move into Profile 1,
## so nobody loses a run or an unlock.
##
## A run is saved in one slot (active_slot). Start run takes the first free
## slot; when all are full the player picks one to replace. A finished run
## (summit or fall) empties its slot.

const ROOT := "user://profiles"
const COUNT := 4
const RUN_SLOTS := 3
const INDEX_FILE := "profiles.json"
const VERSION := 1
## Where the files from before profiles were kept, and where each one goes.
const LEGACY_DIR := "user://"
const LEGACY_FILES := {"run_save.json": "run_1.json", "profile.json": "profile.json", "tutorial.cfg": "tutorial.cfg"}

## Where profiles live; tests point this somewhere else.
static var root: String = ROOT
## Where to look for files from before profiles; tests point this somewhere else.
static var legacy_dir: String = LEGACY_DIR
## The profile being played, 1 to COUNT.
static var active: int = 1
## The run slot being played or about to be, 1 to RUN_SLOTS.
static var active_slot: int = 1
static var _ready: bool = false


## Reads which profile was last played, making the folder (and moving the
## old files into Profile 1) the first time.
static func ensure_ready() -> void:
	if _ready:
		return
	_ready = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root))
	var idx := _read_index()
	if idx.is_empty():
		migrate_legacy()
		active = 1
		_write_index()
	else:
		active = clampi(int(idx.get("active", 1)), 1, COUNT)
	active_slot = clampi(active_slot, 1, RUN_SLOTS)


## Forgets what was read (tests, or after changing root).
static func reset() -> void:
	_ready = false
	active = 1
	active_slot = 1
	PlayerProfile.reset_cache()
	TutorialProgress.unload()


# ---- Paths ---------------------------------------------------------------------------

static func profile_dir(n: int = 0) -> String:
	ensure_ready()
	return root.path_join("profile_%d" % (n if n > 0 else active))


static func profile_path(n: int = 0) -> String:
	return profile_dir(n).path_join("profile.json")


static func tutorial_path(n: int = 0) -> String:
	return profile_dir(n).path_join("tutorial.cfg")


## The file of run slot [param slot] (0 = the active slot) of profile [param n] (0 = active).
static func run_path(slot: int = 0, n: int = 0) -> String:
	return profile_dir(n).path_join("run_%d.json" % (slot if slot > 0 else active_slot))


# ---- Profiles ------------------------------------------------------------------------

## Plays profile [param n] from now on (1 to COUNT): its unlocks, its runs.
static func switch_to(n: int) -> void:
	ensure_ready()
	active = clampi(n, 1, COUNT)
	active_slot = 1
	_write_index()
	PlayerProfile.reset_cache()
	TutorialProgress.unload()


## True once profile [param n] has anything saved (progress, tips or a run).
static func has_data(n: int) -> bool:
	if FileAccess.file_exists(profile_path(n)) or FileAccess.file_exists(tutorial_path(n)):
		return true
	return not used_slots(n).is_empty()


## Profile [param n]'s progress, read from disk (the active one's as it stands).
static func load_profile(n: int) -> PlayerProfile:
	if n == active and PlayerProfile.path == PlayerProfile.PATH:
		return PlayerProfile.current()
	return PlayerProfile.load_from(profile_path(n))


## Deletes everything of profile [param n]: progress, tips and every saved
## run. The profile is then empty, ready to start fresh. Returns true when
## nothing is left behind.
static func delete_profile(n: int) -> bool:
	var dir := ProjectSettings.globalize_path(profile_dir(n))
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))
		DirAccess.remove_absolute(dir)
	if n == active:
		active_slot = 1
		PlayerProfile.reset_cache()
		TutorialProgress.unload()
	return not DirAccess.dir_exists_absolute(dir)


## Deletes every profile and the index (tests only).
static func wipe_all() -> void:
	for n in range(1, COUNT + 1):
		delete_profile(n)
	var idx := ProjectSettings.globalize_path(root.path_join(INDEX_FILE))
	if FileAccess.file_exists(idx):
		DirAccess.remove_absolute(idx)
	reset()


# ---- Run slots -----------------------------------------------------------------------

## Run slots of profile [param n] that hold a saved run, in order.
static func used_slots(n: int = 0) -> Array[int]:
	var out: Array[int] = []
	for s in range(1, RUN_SLOTS + 1):
		if FileAccess.file_exists(run_path(s, n)):
			out.append(s)
	return out


## The first empty run slot of profile [param n], or -1 when all are full.
static func free_slot(n: int = 0) -> int:
	for s in range(1, RUN_SLOTS + 1):
		if not FileAccess.file_exists(run_path(s, n)):
			return s
	return -1


## The slot of the run saved most recently (-1 = none).
static func newest_slot(n: int = 0) -> int:
	var best := -1
	var best_time := -1.0
	for s in used_slots(n):
		var t := _saved_time(run_path(s, n))
		if t > best_time:
			best_time = t
			best = s
	return best


static func _saved_time(p: String) -> float:
	var f := FileAccess.open(p, FileAccess.READ)
	if f != null:
		var json := JSON.new()
		var ok := json.parse(f.get_as_text()) == OK
		f.close()
		if ok and json.data is Dictionary and json.data.has("saved_unix"):
			return float(json.data.saved_unix)
	return float(FileAccess.get_modified_time(p))


static func delete_run(slot: int, n: int = 0) -> void:
	var p := run_path(slot, n)
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


# ---- Moving the old files in ---------------------------------------------------------

## Moves the save, profile and tips from before profiles into Profile 1.
## Files Profile 1 already has are left alone. Returns how many it moved.
static func migrate_legacy() -> int:
	var to_dir := ProjectSettings.globalize_path(root.path_join("profile_1"))
	var from_dir := ProjectSettings.globalize_path(legacy_dir)
	var moved := 0
	for f in LEGACY_FILES:
		var from := from_dir.path_join(f)
		if not FileAccess.file_exists(from):
			continue
		DirAccess.make_dir_recursive_absolute(to_dir)
		var to := to_dir.path_join(LEGACY_FILES[f])
		if FileAccess.file_exists(to):
			continue
		if DirAccess.copy_absolute(from, to) == OK and FileAccess.file_exists(to):
			DirAccess.remove_absolute(from)
			moved += 1
	return moved


static func _read_index() -> Dictionary:
	var p := root.path_join(INDEX_FILE)
	if not FileAccess.file_exists(p):
		return {}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {}
	var json := JSON.new()
	var ok := json.parse(f.get_as_text()) == OK
	f.close()
	return json.data if ok and json.data is Dictionary else {}


static func _write_index() -> void:
	var f := FileAccess.open(root.path_join(INDEX_FILE), FileAccess.WRITE)
	if f == null:
		push_warning("Could not save the profile list: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify({"version": VERSION, "active": active}, "\t"))
	f.close()
