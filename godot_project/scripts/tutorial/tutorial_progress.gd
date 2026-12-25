class_name TutorialProgress
extends RefCounted
## What the player has seen of the guided climb, kept between sessions in
## user://tutorial.cfg: which lessons showed, whether the core is done,
## whether tips are off, and the seed of the guided run (so Load save of a
## guided run keeps its tips).

## "" = the active profile's file (SaveProfiles.tutorial_path()): each
## profile has its own tips, so a new profile gets the guided climb fresh.
const PATH := ""
const LEGACY_PATH := "user://tutorial.cfg"

## Where to save; tests point this somewhere else ("" = the active profile).
static var path: String = PATH
static var seen: Dictionary = {}  # lesson id (StringName) -> true
static var core_done: bool = false
static var tips_off: bool = false
## Seed of the last guided run (-1 = none).
static var guided_seed: int = -1
static var _loaded: bool = false


static func file() -> String:
	return path if path != "" else SaveProfiles.tutorial_path()


## Forgets what was read, so the next look reads the (new) profile's file.
static func unload() -> void:
	_loaded = false
	reset_values()


static func ensure_loaded() -> void:
	if not _loaded:
		load_progress()


static func load_progress() -> void:
	_loaded = true
	reset_values()
	var cfg := ConfigFile.new()
	if cfg.load(file()) != OK:
		return
	for id in cfg.get_value("tutorial", "seen", PackedStringArray()):
		seen[StringName(id)] = true
	core_done = bool(cfg.get_value("tutorial", "core_done", false))
	tips_off = bool(cfg.get_value("tutorial", "tips_off", false))
	guided_seed = int(cfg.get_value("tutorial", "guided_seed", -1))


static func save_progress() -> void:
	var cfg := ConfigFile.new()
	var ids := PackedStringArray()
	for id in seen:
		ids.append(String(id))
	cfg.set_value("tutorial", "seen", ids)
	cfg.set_value("tutorial", "core_done", core_done)
	cfg.set_value("tutorial", "tips_off", tips_off)
	cfg.set_value("tutorial", "guided_seed", guided_seed)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(file().get_base_dir()))
	cfg.save(file())


static func reset_values() -> void:
	seen = {}
	core_done = false
	tips_off = false
	guided_seed = -1


## A new guided climb: every lesson shows again.
static func start_guided(seed: int) -> void:
	ensure_loaded()
	seen = {}
	tips_off = false
	guided_seed = seed
	save_progress()


static func mark_seen(lesson: StringName) -> void:
	ensure_loaded()
	seen[lesson] = true
	if lesson == TutorialPages.CORE_DONE_LESSON:
		core_done = true
	save_progress()


static func has_seen(lesson: StringName) -> bool:
	ensure_loaded()
	return seen.has(lesson)


static func turn_tips_off() -> void:
	ensure_loaded()
	tips_off = true
	save_progress()


## True once a guided climb has been started on this profile (or the core
## tips were seen), so Start run no longer begins one by itself.
static func has_started_guided() -> bool:
	ensure_loaded()
	return guided_seed >= 0 or core_done or not seen.is_empty()


## True when a loaded run with [param seed] is the guided climb, still with tips to show.
static func is_guided(seed: int) -> bool:
	ensure_loaded()
	return seed == guided_seed and not tips_off and seen.size() < TutorialPages.lesson_order().size()


static func delete() -> void:
	if FileAccess.file_exists(file()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file()))
	reset_values()
