extends "res://tests/test_case.gd"
## Profiles and run slots (SaveProfiles): each profile keeps its own
## progress, tips and saved runs; deleting one leaves the others; the files
## from before profiles move into Profile 1. Uses a test folder in user://.

const CONFIG := "res://resources/expedition/expedition_config.tres"
const ROOT := "user://test_unit_profiles"
const LEGACY := "user://test_unit_legacy/"


func _fresh() -> void:
	RunSave.path = RunSave.PATH
	PlayerProfile.path = PlayerProfile.PATH
	TutorialProgress.path = TutorialProgress.PATH
	SaveProfiles.root = ROOT
	SaveProfiles.legacy_dir = LEGACY
	SaveProfiles.wipe_all()
	_clear_legacy()


func _done() -> void:
	SaveProfiles.wipe_all()
	_clear_legacy()
	SaveProfiles.root = SaveProfiles.ROOT
	SaveProfiles.legacy_dir = SaveProfiles.LEGACY_DIR
	SaveProfiles.reset()


func _clear_legacy() -> void:
	var dir := ProjectSettings.globalize_path(LEGACY)
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))
		DirAccess.remove_absolute(dir)


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _run(seed: int) -> ExpeditionState:
	return ExpeditionState.create(load(CONFIG), seed)


func test_each_profile_keeps_its_own_unlocks() -> void:
	_fresh()
	var p1 := PlayerProfile.current()
	p1.unlocked.append("clear_act_1")  # the Alpinist kit
	p1.unlocked.append("finish_3_runs")  # the Guide Rope card
	p1.highest_grade = 3
	p1.summits = 2
	p1.save()
	SaveProfiles.switch_to(2)
	var p2 := PlayerProfile.current()
	assert_true(p2 != p1, "profile 2 is its own")
	assert_true(p2.unlocked.is_empty() and p2.highest_grade == 0, "profile 2 has no unlocks and only the standard grade")
	assert_eq(Unlocks.open_kits(p2).size(), 1, "profile 2 has only the starter kit")
	assert_true(Unlocks.open_kits(p1).has(&"alpinist"), "profile 1 has the Alpinist")
	assert_false(Unlocks.locked_cards(p1).has(&"guide_rope"), "Guide Rope can be offered to profile 1")
	assert_true(Unlocks.locked_cards(p2).has(&"guide_rope"), "but not to profile 2")
	p2.summits = 7
	p2.save()
	SaveProfiles.switch_to(1)
	var back := PlayerProfile.current()
	assert_true(back.has_unlocked(&"clear_act_1") and back.highest_grade == 3, "profile 1 still has its unlocks")
	assert_eq(back.summits, 2, "and its own Summit Log")
	assert_eq(SaveProfiles.load_profile(2).summits, 7, "profile 2's totals are read from its own file")
	_done()


func test_the_last_profile_played_is_remembered() -> void:
	_fresh()
	SaveProfiles.switch_to(3)
	SaveProfiles.reset()
	SaveProfiles.ensure_ready()
	assert_eq(SaveProfiles.active, 3, "profile 3 again after a restart")
	_done()


func test_tips_are_kept_per_profile() -> void:
	_fresh()
	TutorialProgress.mark_seen(&"some_lesson")
	assert_true(TutorialProgress.has_seen(&"some_lesson"), "profile 1 saw the tip")
	SaveProfiles.switch_to(2)
	assert_false(TutorialProgress.has_seen(&"some_lesson"), "profile 2 hasn't")
	SaveProfiles.switch_to(1)
	assert_true(TutorialProgress.has_seen(&"some_lesson"), "back on profile 1 it's still seen")
	_done()


func test_run_slots_fill_in_order_and_are_per_profile() -> void:
	_fresh()
	var config: ExpeditionConfig = load(CONFIG)
	assert_eq(SaveProfiles.free_slot(), 1, "slot 1 is free first")
	for slot in range(1, SaveProfiles.RUN_SLOTS + 1):
		SaveProfiles.active_slot = SaveProfiles.free_slot()
		assert_eq(SaveProfiles.active_slot, slot, "the next free slot is %d" % slot)
		assert_true(RunSave.save(_run(10 + slot), null), "run %d saves" % slot)
	assert_eq(SaveProfiles.free_slot(), -1, "every slot is full")
	assert_eq(SaveProfiles.used_slots().size(), SaveProfiles.RUN_SLOTS, "three runs saved")
	for slot in range(1, SaveProfiles.RUN_SLOTS + 1):
		var data := RunSave.load_run(config, null, slot)
		assert_eq(int(data.expedition.seed), 10 + slot, "slot %d holds its own run" % slot)
	SaveProfiles.switch_to(2)
	assert_true(SaveProfiles.used_slots().is_empty(), "profile 2 has no saved runs")
	assert_eq(SaveProfiles.free_slot(), 1, "and all its slots free")
	SaveProfiles.switch_to(1)
	SaveProfiles.delete_run(2)
	assert_eq(SaveProfiles.used_slots(), [1, 3] as Array[int], "deleting run 2 leaves runs 1 and 3")
	assert_eq(SaveProfiles.free_slot(), 2, "slot 2 is free again")
	_done()


func test_deleting_a_profile_clears_only_that_one() -> void:
	_fresh()
	var p1 := PlayerProfile.current()
	p1.unlocked.append("clear_act_1")
	p1.save()
	TutorialProgress.mark_seen(&"some_lesson")
	RunSave.save(_run(5), null)
	SaveProfiles.switch_to(2)
	var p2 := PlayerProfile.current()
	p2.summits = 4
	p2.save()
	RunSave.save(_run(6), null)
	assert_true(SaveProfiles.has_data(1) and SaveProfiles.has_data(2), "both profiles have data")
	assert_false(SaveProfiles.has_data(3), "profile 3 is empty")
	assert_true(SaveProfiles.delete_profile(1), "profile 1 is deleted")
	assert_false(SaveProfiles.has_data(1), "nothing of profile 1 is left")
	assert_eq(SaveProfiles.load_profile(1).unlocked.size(), 0, "profile 1 reads as new")
	assert_true(SaveProfiles.has_data(2), "profile 2 is untouched")
	assert_eq(SaveProfiles.load_profile(2).summits, 4, "with its totals")
	assert_eq(SaveProfiles.used_slots(2).size(), 1, "and its saved run")
	_done()


func test_deleting_the_active_profile_starts_it_fresh() -> void:
	_fresh()
	var p := PlayerProfile.current()
	p.highest_grade = 2
	p.opening_seen = true
	p.save()
	TutorialProgress.mark_seen(&"some_lesson")
	SaveProfiles.delete_profile(SaveProfiles.active)
	var fresh := PlayerProfile.current()
	assert_true(fresh != p, "a new profile is read")
	assert_eq(fresh.highest_grade, 0, "back to the standard grade")
	assert_false(fresh.opening_seen, "the opening plays again")
	assert_false(TutorialProgress.has_seen(&"some_lesson"), "the tips show again")
	_done()


func test_old_files_move_into_profile_1() -> void:
	_fresh()
	SaveProfiles.reset()
	# Files from before profiles: a run, a profile and tips.
	var config: ExpeditionConfig = load(CONFIG)
	RunSave.path = LEGACY + "run_save.json"
	RunSave.save(_run(42), null)
	RunSave.path = RunSave.PATH
	_write(LEGACY + "profile.json", JSON.stringify({"version": 1, "summits": 3, "highest_grade": 2, "unlocked": ["clear_act_1"], "opening_seen": true}))
	_write(LEGACY + "tutorial.cfg", "[tutorial]\n\nseen=PackedStringArray(\"some_lesson\")\ncore_done=false\ntips_off=false\nguided_seed=-1\n")
	SaveProfiles.ensure_ready()
	assert_eq(SaveProfiles.active, 1, "profile 1 is played")
	var p := PlayerProfile.current()
	assert_eq(p.summits, 3, "the summits came across")
	assert_true(p.has_unlocked(&"clear_act_1") and p.highest_grade == 2, "and the unlocks and grades")
	assert_true(TutorialProgress.has_seen(&"some_lesson"), "and the tips seen")
	var data := RunSave.load_run(config, null, 1)
	assert_false(data.is_empty(), "the saved run is in run slot 1")
	if not data.is_empty():
		assert_eq(int(data.expedition.seed), 42, "the same run")
	for f in SaveProfiles.LEGACY_FILES:
		assert_false(FileAccess.file_exists(LEGACY + f), "%s moved, not copied" % f)
	# It only happens once: a new old-style file later is left alone.
	_write(LEGACY + "profile.json", JSON.stringify({"version": 1, "summits": 99}))
	SaveProfiles.reset()
	SaveProfiles.ensure_ready()
	assert_eq(PlayerProfile.current().summits, 3, "a later file doesn't replace profile 1")
	_done()


func test_moving_keeps_what_profile_1_already_has() -> void:
	_fresh()
	SaveProfiles.reset()
	_write(ROOT + "/profile_1/profile.json", JSON.stringify({"version": 1, "summits": 5}))
	_write(LEGACY + "profile.json", JSON.stringify({"version": 1, "summits": 1}))
	SaveProfiles.ensure_ready()
	assert_eq(PlayerProfile.current().summits, 5, "profile 1's own file wins")
	_done()


func test_saved_when_reads_the_time() -> void:
	assert_eq(RunSave.saved_when("2026-12-22 18:40:05"), "22 Dec, 18:40", "a short date and time")
	assert_eq(RunSave.saved_when(""), "", "nothing for no time")


func test_a_profile_keeps_its_name_colour_and_picture() -> void:
	_fresh()
	var p := PlayerProfile.current()
	assert_eq(p.name_in_slot(1), "Profile 1", "no name means Profile 1")
	assert_eq(p.color_in_slot(1), ProfileLook.default_color(1), "the slot's own colour")
	assert_eq(p.avatar_in_slot(1), ProfileLook.default_avatar(1), "and picture")
	assert_true(ProfileLook.default_color(1) != ProfileLook.default_color(2), "profiles start on different colours")
	p.set_look("   A very long climbing name indeed   ", 5, 11)
	PlayerProfile.reset_cache()
	var back := PlayerProfile.current()
	assert_eq(back.display_name, "A very long climbi", "the name is trimmed to %d letters" % ProfileLook.NAME_MAX)
	assert_eq(back.color_in_slot(1), 5, "the colour is kept")
	assert_eq(back.avatar_in_slot(1), 11, "the picture is kept")
	back.set_look("", 0, 0)
	assert_eq(PlayerProfile.current().name_in_slot(1), "Profile 1", "an empty name goes back to Profile 1")
	_done()


## Stage 7: twelve pictures open from the start, six more on the chalk line.
func test_the_pictures_are_real_art() -> void:
	assert_eq(ProfileLook.AVATARS.size(), 18, "18 pictures")
	assert_eq(ProfileLook.OPEN_AVATARS, 12, "12 open from the start")
	var ids := {}
	for i in ProfileLook.AVATARS.size():
		var a: Dictionary = ProfileLook.AVATARS[i]
		assert_false(ids.has(a.id), "%s is listed once" % a.id)
		ids[a.id] = true
		var tex := ProfileLook.texture(i)
		assert_true(tex != null, "%s loads" % a.path)
		if tex != null:
			var r := ProfileLook.crop(i, tex)
			assert_true(is_equal_approx(r.size.x, r.size.y) and Rect2(Vector2.ZERO, tex.get_size()).encloses(r), "%s crops to a square inside the art" % a.id)


func test_renaming_a_run_keeps_the_run() -> void:
	_fresh()
	var config: ExpeditionConfig = load(CONFIG)
	SaveProfiles.active_slot = 2
	RunSave.save(_run(31), null)
	assert_true(RunSave.rename(2, "Night  push"), "the run is renamed")
	var data := RunSave.load_run(config, null, 2)
	assert_eq(String(data.expedition.run_name), "Night push", "the name is saved, tidied")
	assert_eq(int(data.expedition.seed), 31, "the run itself is the same")
	RunSave.save(data.expedition, null)
	assert_eq(String(RunSave.load_run(config, null, 2).expedition.run_name), "Night push", "saving the run again keeps the name")
	assert_false(RunSave.rename(1, "Nothing here"), "an empty slot can't be renamed")
	_done()
