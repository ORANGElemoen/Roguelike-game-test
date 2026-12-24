class_name GameVersion
extends RefCounted
## Which build of Summit Tally this is. main holds the playtest build
## (v0.1 "Base Camp"); the next update grows on update/v0.2 and shows
## "-dev" until it is merged into main. Keep project.godot's
## application/config/version and export_presets.cfg's file and product
## versions in step with NUMBER.

## Semantic version of the build.
const NUMBER := "0.1.0"
## The update's name, chosen for each release.
const NAME := "Base Camp"
## True on update branches while the work is unfinished.
const DEV := false


## Short form for the screen: "v0.1 Base Camp", or "v0.2-dev" on a dev build.
static func label() -> String:
	var parts := NUMBER.split(".")
	var short := "v%s.%s" % [parts[0], parts[1]]
	if DEV:
		return short + "-dev"
	return "%s %s" % [short, NAME]
