class_name MagsTips
extends RefCounted
## Mags's first-time tips (polish item 17, v0.2): the first time a profile
## meets a hazard, a trader, a major challenge and a slip, Mags says one
## short line about it (MagsTipToast shows it, VoiceDirector speaks it as
## voice/mags/mags_tip_<moment>). Each shows once per profile, never in the
## guided climb (its coach teaches the same moments).
##
## What has shown lives in the profile's own folder, mags_tips.cfg
## (SaveProfiles.profile_dir), so a new profile hears them fresh.

const FILE_NAME := "mags_tips.cfg"

## The moments, in the order they usually come up on a first run.
const ORDER: Array[StringName] = [&"hazard", &"slip", &"trader", &"major"]

## Mags's line for each moment (her voice: dry, warm, tea solves everything).
const LINES := {
	&"hazard": "That's the mountain asking you a question, love. Answer it with a card, take the long way round, or take the knock. Best have your answer before it lands.",
	&"slip": "A slip's not a fall, love. June's words. It costs you Grip and breaks the hum, that's all. Run out of Grip, though, and it's my doorstep.",
	&"trader": "That's Prue and Biscuit. She takes Supplies, not money. Whatever's on sale, she'll tell you it's a mistake. Buy it anyway.",
	&"major": "This is one of the big three, love. Each one plays by its own rules, so read them before you start. And breathe.",
}

## The small heading over each tip.
const TITLES := {
	&"hazard": "YOUR FIRST HAZARD",
	&"slip": "YOUR FIRST SLIP",
	&"trader": "YOUR FIRST TRADER",
	&"major": "YOUR FIRST MAJOR CHALLENGE",
}

## When each line plays, for the voice script.
const WHEN := {
	&"hazard": "Mags's tip: the first hazard on a profile",
	&"slip": "Mags's tip: the first slip on a profile",
	&"trader": "Mags's tip: the first trader on a profile",
	&"major": "Mags's tip: the first major challenge on a profile",
}

## Where to save; tests point this somewhere else ("" = the active profile's folder).
static var path: String = ""
static var _seen: Dictionary = {}
static var _loaded_from: String = ""


static func file() -> String:
	return path if path != "" else SaveProfiles.profile_dir().path_join(FILE_NAME)


static func voice_id(moment: StringName) -> String:
	return "mags_tip_%s" % moment


static func line(moment: StringName) -> String:
	return String(LINES.get(moment, ""))


## The on-screen caption ("Mags: "...""), as the morning lines show.
static func caption(moment: StringName) -> String:
	return "Mags: \"%s\"" % line(moment)


static func has_seen(moment: StringName) -> bool:
	_ensure_loaded()
	return _seen.has(moment)


static func mark_seen(moment: StringName) -> void:
	_ensure_loaded()
	_seen[moment] = true
	_save()


## Every tip shows again (tests, and a fresh profile).
static func reset() -> void:
	_seen = {}
	_loaded_from = file()
	if FileAccess.file_exists(file()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file()))


## Re-reads the file whenever the active profile changed, or its file went
## away (the profile was deleted), so tips follow the profile.
static func _ensure_loaded() -> void:
	var f := file()
	if f == _loaded_from and (_seen.is_empty() or FileAccess.file_exists(f)):
		return
	_loaded_from = f
	_seen = {}
	var cfg := ConfigFile.new()
	if cfg.load(f) != OK:
		return
	for id in cfg.get_value("mags_tips", "seen", PackedStringArray()):
		_seen[StringName(id)] = true


static func _save() -> void:
	var cfg := ConfigFile.new()
	var ids := PackedStringArray()
	for id in _seen:
		ids.append(String(id))
	cfg.set_value("mags_tips", "seen", ids)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(file().get_base_dir()))
	cfg.save(file())
