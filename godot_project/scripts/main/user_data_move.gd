extends Node
## Autoload, first in the list: the game was renamed from its working title
## to Summit Tally (22 Dec 2026), and Godot keeps saves in a folder named
## after the game. On the first start under the new name this copies the
## old folder's files (run save, profile, settings, guided climb progress)
## across, so nobody loses their run or their unlocks. Files already in the
## new folder are left alone, and it only ever runs once.

const OLD_NAME := "Mountain Climbing Roguelike (working title)"
const MARKER := ".moved_from_working_title"


func _init() -> void:
	move_old_files()


## Copies the old folder's top-level files that the new one lacks. Returns
## how many it copied.
static func move_old_files() -> int:
	var new_dir := OS.get_user_data_dir()
	var old_dir := new_dir.get_base_dir().path_join(OLD_NAME)
	if old_dir == new_dir or not DirAccess.dir_exists_absolute(old_dir):
		return 0
	if FileAccess.file_exists(new_dir.path_join(MARKER)):
		return 0
	DirAccess.make_dir_recursive_absolute(new_dir)
	var copied := 0
	for f in DirAccess.get_files_at(old_dir):
		var to := new_dir.path_join(f)
		if FileAccess.file_exists(to):
			continue
		if DirAccess.copy_absolute(old_dir.path_join(f), to) == OK:
			copied += 1
	var m := FileAccess.open(new_dir.path_join(MARKER), FileAccess.WRITE)
	if m != null:
		m.store_string("Copied %d files from %s\n" % [copied, old_dir])
		m.close()
	return copied
