class_name GameVersion
extends RefCounted
## Which build of Summit Tally this is. main holds the v0.1 playtest build
## ("Base Camp"); v0.3 is the build shared as a Windows zip from
## update/v0.3 (28 Dec 2026). An update branch shows "-dev" while its work
## is unfinished. Keep project.godot's
## application/config/version and export_presets.cfg's file and product
## versions in step with NUMBER.

## Semantic version of the build.
const NUMBER := "0.3.0"
## The update's name, chosen by Orange before release ("" until then).
const NAME := ""
## True on update branches while the work is unfinished.
const DEV := false


## Short form for the screen: "v0.1 Base Camp", "v0.3" while the update has
## no name, or "v0.2-dev" on a dev build.
static func label() -> String:
	var parts := NUMBER.split(".")
	var short := "v%s.%s" % [parts[0], parts[1]]
	if DEV:
		return short + "-dev"
	return ("%s %s" % [short, NAME]).strip_edges()
