class_name GameShell
extends Node
## The whole game around an expedition (main scene, scenes/main/main_menu.tscn):
## main menu → a run (scenes/main/expedition.tscn) → Success or Failed with
## stats → back to the main menu. Also owns the settings, the saved run,
## and the brightness layer. Music and sounds come from the Audio autoload
## (AudioDirector plays the menu theme while this scene shows the menu).
##
## Profiles (SaveProfiles): four, each with its own progress and saved runs.
## Profile on the main menu picks one or deletes one; Load save lists the
## profile's run slots (continue, start one in an empty slot, or delete).
## Start run takes the first free slot, or asks which run to replace when
## every slot is full.
##
## Between runs: PlayerProfile (the profile's profile.json) keeps the totals,
## milestones and grades. A finished run is recorded there and the end
## screen lists what it unlocked. Start run opens the run setup (grade and
## starting kit) once there is a choice; Progress on the menu shows it all.
## Rewards and traders offer only the cards unlocked so far.
##
## Saving: after every stop on the map (and when a run starts), the run is
## written to RunSave, in the slot it was started or loaded from
## (SaveProfiles.active_slot); Load save picks it up there. A finished run
## deletes its save. Esc anywhere in a run (or the Menu plaque on the map) pauses the
## game and opens the pause menu. Esc first clears what it already clears
## there (a picked point, option or card; the deck editor closes).
##
## The developer flags (--smoke, --capture=..., --smoke-expedition,
## --capture-map=...) skip the menu and open the expedition scene, so the
## checks in the README work as before.

const EXPEDITION_SCENE := "res://scenes/main/expedition.tscn"
## The guided climb's mountain: a gentle first climb with a hazard and a
## resting ledge, so the first lessons come early (TutorialCoach).
const GUIDED_SEED := 28
const DEV_FLAGS := ["--smoke", "--smoke-expedition", "--capture=", "--capture-deck=", "--capture-hand=", "--capture-map=", "--seed="]

## The run being played (null on the main menu).
var game: ExpeditionGame = null
var stats: RunStats = null
var config: ExpeditionConfig

var brightness: BrightnessLayer
var menu_layer: CanvasLayer
var menu: MainMenu
var overlay: CanvasLayer
var settings: SettingsPanel
var pause_menu: PauseMenu
var confirm: ConfirmPanel
var end_screen: RunEndScreen
var menu_plaque: PlaqueButton
## How to play (main menu and pause menu) and the guided climb's coach.
var how_to: HowToPlayPanel
var coach: TutorialCoach
## Mags's first-time tips (a hazard, a slip, a trader, a major challenge).
var mags_tips: MagsTipToast
## Unlocks and grades between runs, the run setup and the Progress screen.
var profile: PlayerProfile
var run_setup: RunSetupPanel
var progress: ProgressPanel
## Load save's run slots and the Profile screen (one SlotsScreen each).
var runs_screen: SlotsScreen
var profiles_screen: SlotsScreen
## Edit a profile (name, colour, picture) or rename a saved run.
var edit_panel: ProfileEditPanel
## What the edit panel is editing: profile number, or run slot.
var _editing_profile: int = 0
var _editing_run: int = 0
## The run slots were opened to pick one for the guided climb.
var _slot_for_guided: bool = false
## The story: panels for the opening, the summit register and being sent
## down, and June's pages from the Progress screen.
var story: StoryScene
var register_book: RegisterBook
## How to play was opened from the pause menu (go back there on close).
var _how_to_from_pause: bool = false
## Settings was opened from the pause menu (go back there on close).
var _settings_from_pause: bool = false
var _loading: bool = false
## The loading screen between screens (LoadingScreen): Start run, Load save,
## the guided climb, and (through the game) climbs and back to the map.
var loading: LoadingScreen
## A run is being started (the loading screen is up): a second press waits.
var _starting: bool = false
## Runs started this session, to take the loading pictures in turn.
var _runs_started: int = 0
## The beat when the game launches (LaunchBeat), while it shows.
var launch_beat: LaunchBeat
## Mags's guidebook from the pause menu (Stage 7); Progress has its own.
var guidebook: GuidebookPanel
## The Daily Climb and the challenge routes (Stage 9), from the main menu.
var daily_screen: DailyScreen
## A Daily Climb or challenge route waiting for a run slot (every slot was
## full, so the run slots opened to pick one to replace).
var _pending_special: StringName = &""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		for flag in DEV_FLAGS:
			if a == flag or (flag.ends_with("=") and a.begins_with(flag)):
				get_tree().change_scene_to_file.call_deferred(EXPEDITION_SCENE)
				return
	config = load("res://resources/expedition/expedition_config.tres")
	GameSettings.load_settings()
	SaveProfiles.ensure_ready()
	profile = PlayerProfile.current()
	brightness = BrightnessLayer.new()
	add_child(brightness)
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 50
	add_child(menu_layer)
	menu = MainMenu.new()
	menu.start_requested.connect(_on_start)
	menu.load_requested.connect(open_runs)
	menu.profile_requested.connect(open_profiles)
	menu.settings_requested.connect(func() -> void: open_settings(false))
	menu.how_to_play_requested.connect(func() -> void: open_how_to(false))
	menu.progress_requested.connect(open_progress)
	menu.daily_requested.connect(open_daily)
	menu.quit_requested.connect(func() -> void: get_tree().quit())
	menu_layer.add_child(menu)
	overlay = CanvasLayer.new()
	overlay.layer = 60
	# The pause menu, settings and confirm keep working while the run is paused.
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(overlay)
	menu_plaque = PlaqueButton.new()
	menu_plaque.text = "MENU"
	menu_plaque.key_text = "Esc"
	menu_plaque.color = UIStyle.EARTH
	menu_plaque.pressed.connect(open_pause)
	menu_plaque.visible = false
	overlay.add_child(menu_plaque)
	pause_menu = PauseMenu.new()
	pause_menu.resume_requested.connect(close_pause)
	pause_menu.settings_requested.connect(func() -> void: open_settings(true))
	pause_menu.how_to_play_requested.connect(func() -> void: open_how_to(true))
	pause_menu.quit_to_menu_requested.connect(save_and_quit_to_menu)
	pause_menu.guidebook_requested.connect(open_guidebook)
	overlay.add_child(pause_menu)
	guidebook = GuidebookPanel.new()
	guidebook.closed.connect(_on_guidebook_closed)
	overlay.add_child(guidebook)
	end_screen = RunEndScreen.new()
	end_screen.done.connect(back_to_menu)
	end_screen.again.connect(climb_again)
	overlay.add_child(end_screen)
	how_to = HowToPlayPanel.new()
	how_to.guided_requested.connect(_on_guided)
	how_to.closed.connect(_on_how_to_closed)
	overlay.add_child(how_to)
	run_setup = RunSetupPanel.new()
	run_setup.closed.connect(_on_menu_panel_closed)
	run_setup.start_confirmed.connect(_on_run_setup_confirmed)
	overlay.add_child(run_setup)
	daily_screen = DailyScreen.new()
	daily_screen.closed.connect(_on_menu_panel_closed)
	daily_screen.start_requested.connect(_on_special_chosen)
	overlay.add_child(daily_screen)
	progress = ProgressPanel.new()
	progress.closed.connect(_on_menu_panel_closed)
	progress.register_requested.connect(open_register)
	overlay.add_child(progress)
	runs_screen = SlotsScreen.new()
	runs_screen.mode = SlotsScreen.Mode.RUNS
	runs_screen.closed.connect(_on_runs_closed)
	runs_screen.chosen.connect(_on_run_slot_chosen)
	runs_screen.delete_requested.connect(_on_run_slot_delete)
	runs_screen.edit_requested.connect(_on_run_rename)
	overlay.add_child(runs_screen)
	profiles_screen = SlotsScreen.new()
	profiles_screen.mode = SlotsScreen.Mode.PROFILES
	profiles_screen.closed.connect(_on_menu_panel_closed)
	profiles_screen.chosen.connect(_on_profile_chosen)
	profiles_screen.delete_requested.connect(_on_profile_delete)
	profiles_screen.edit_requested.connect(_on_profile_edit)
	overlay.add_child(profiles_screen)
	edit_panel = ProfileEditPanel.new()
	edit_panel.saved.connect(_on_edit_saved)
	edit_panel.closed.connect(_on_edit_closed)
	overlay.add_child(edit_panel)
	register_book = RegisterBook.new()
	register_book.page_requested.connect(func(g: int) -> void:
		story.play([LoreText.page_panel(g), LoreText.reply_panel(g)]))
	register_book.opening_requested.connect(func() -> void: story.play(LoreText.opening_panels()))
	overlay.add_child(register_book)
	confirm = ConfirmPanel.new()
	overlay.add_child(confirm)
	settings = SettingsPanel.new()
	settings.closed.connect(_on_settings_closed)
	overlay.add_child(settings)
	coach = TutorialCoach.new()
	coach.shell = self
	overlay.add_child(coach)
	mags_tips = MagsTipToast.new()
	mags_tips.shell = self
	overlay.add_child(mags_tips)
	story = StoryScene.new()
	overlay.add_child(story)
	loading = LoadingScreen.new()
	add_child(loading)
	get_viewport().size_changed.connect(_place_plaque)
	show_menu()
	# When the game launches: the watch ticks and the title chalks itself in.
	if LaunchBeat.wanted():
		launch_beat = LaunchBeat.new()
		overlay.add_child(launch_beat)
		menu.accepting_input = false
		await launch_beat.play()
		menu.accepting_input = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-menu="):
			var cap: Node = load("res://scripts/debug/menu_capture.gd").new()
			cap.set("out_dir", a.trim_prefix("--capture-menu="))
			add_child(cap)
		elif a.begins_with("--capture-tutorial="):
			var tcap: Node = load("res://scripts/debug/tutorial_capture.gd").new()
			tcap.set("out_dir", a.trim_prefix("--capture-tutorial="))
			add_child(tcap)
		elif a.begins_with("--capture-guide="):
			var gcap: Node = load("res://scripts/debug/guide_capture.gd").new()
			gcap.set("out_dir", a.trim_prefix("--capture-guide="))
			add_child(gcap)
		elif a.begins_with("--capture-polishfix="):
			var pfcap: Node = load("res://scripts/debug/polish_fixes_capture.gd").new()
			pfcap.set("out_dir", a.trim_prefix("--capture-polishfix="))
			for b in OS.get_cmdline_user_args():
				if b.begins_with("--polishfix-part="):
					pfcap.set("part", b.trim_prefix("--polishfix-part="))
				if b.begins_with("--polishfix-prefix="):
					pfcap.set("prefix", b.trim_prefix("--polishfix-prefix="))
			add_child(pfcap)
		elif a.begins_with("--capture-progress="):
			var prcap: Node = load("res://scripts/debug/progress_capture.gd").new()
			prcap.set("out_dir", a.trim_prefix("--capture-progress="))
			add_child(prcap)
		elif a.begins_with("--capture-stage7="):
			var s7cap: Node = load("res://scripts/debug/stage7_capture.gd").new()
			s7cap.set("out_dir", a.trim_prefix("--capture-stage7="))
			add_child(s7cap)
		elif a.begins_with("--capture-stage8="):
			var s8cap: Node = load("res://scripts/debug/stage8_capture.gd").new()
			s8cap.set("out_dir", a.trim_prefix("--capture-stage8="))
			for b in OS.get_cmdline_user_args():
				if b.begins_with("--stage8-prefix="):
					s8cap.set("prefix", b.trim_prefix("--stage8-prefix="))
			add_child(s8cap)
		elif a.begins_with("--capture-daily="):
			var dcap: Node = load("res://scripts/debug/daily_capture.gd").new()
			dcap.set("out_dir", a.trim_prefix("--capture-daily="))
			add_child(dcap)
		elif a.begins_with("--capture-stakes="):
			var scap: Node = load("res://scripts/debug/stakes_capture.gd").new()
			scap.set("out_dir", a.trim_prefix("--capture-stakes="))
			add_child(scap)
		elif a.begins_with("--capture-opening="):
			var ocap: Node = load("res://scripts/debug/opening_capture.gd").new()
			ocap.set("out_dir", a.trim_prefix("--capture-opening="))
			add_child(ocap)
		elif a.begins_with("--capture-film="):
			var fcap: Node = load("res://scripts/debug/film_capture.gd").new()
			fcap.set("out_dir", a.trim_prefix("--capture-film="))
			add_child(fcap)
		elif a.begins_with("--capture-story="):
			var scap: Node = load("res://scripts/debug/story_capture.gd").new()
			scap.set("out_dir", a.trim_prefix("--capture-story="))
			add_child(scap)
		elif a.begins_with("--capture-loading="):
			var lcap: Node = load("res://scripts/debug/loading_capture.gd").new()
			lcap.set("out_dir", a.trim_prefix("--capture-loading="))
			add_child(lcap)
		elif a.begins_with("--capture-profiles="):
			var pfcap: Node = load("res://scripts/debug/profiles_capture.gd").new()
			pfcap.set("out_dir", a.trim_prefix("--capture-profiles="))
			add_child(pfcap)
		elif a.begins_with("--capture-guide-pictures="):
			var pcap: Node = load("res://scripts/debug/guide_picture_capture.gd").new()
			pcap.set("out_dir", a.trim_prefix("--capture-guide-pictures="))
			add_child(pcap)


func _process(delta: float) -> void:
	if game != null and stats != null and not pause_menu.is_open() and not end_screen.is_open():
		stats.play_seconds += delta
	if menu_plaque == null:
		return  # a developer flag is opening another scene instead
	var on_map := _map_idle()
	menu_plaque.visible = on_map
	if on_map:
		_place_plaque()


# ---- Main menu ---------------------------------------------------------------------------

func show_menu() -> void:
	menu_layer.visible = true
	menu.process_mode = Node.PROCESS_MODE_INHERIT
	menu.accepting_input = true
	refresh_menu()
	menu.focus_default()


func refresh_menu() -> void:
	var summary := ""
	var used := SaveProfiles.used_slots()
	var newest := SaveProfiles.newest_slot()
	if newest > 0:
		var data := RunSave.load_run(config, null, newest)
		summary = RunSave.describe(data.expedition) if not data.is_empty() else "Saved run can't be read"
		if used.size() > 1:
			summary = "%d saved runs · newest: %s" % [used.size(), summary]
	menu.set_save_summary(summary)
	menu.set_profile_summary(profile_line(SaveProfiles.active, profile))
	menu.set_daily_summary(daily_line(profile, config), DailyScreen.daily_open(profile))


## "Profile 2 · Grade 3 open · 4 summits" (its own name if it has one), or
## "Profile 2 · new" before anything is saved.
static func profile_line(n: int, p: PlayerProfile) -> String:
	var head := p.name_in_slot(n) if p != null else "Profile %d" % n
	if p == null or (p.runs_finished == 0 and p.unlocked.is_empty() and not p.opening_seen and SaveProfiles.used_slots(n).is_empty()):
		return head + " · new"
	var bits := [head]
	if p.highest_grade > 0:
		bits.append("Grade %d open" % p.highest_grade)
	bits.append("%d summit%s" % [p.summits, "" if p.summits == 1 else "s"])
	bits.append("%d run%s" % [p.runs_finished, "" if p.runs_finished == 1 else "s"])
	return " · ".join(bits)


## The Daily Climb plaque's line: today's twists and today's best, or what
## opens it.
static func daily_line(p: PlayerProfile, base: ExpeditionConfig) -> String:
	if not DailyScreen.daily_open(p):
		return DailyScreen.LOCKED_LINE
	var today := DailyClimb.today()
	var best := p.best_daily(today)
	var line := "Today: %s" % DailyClimb.twist_names(today)
	if best >= 0:
		line += " · best %s" % UIStyle.thousands(best)
	return line


func _hide_menu() -> void:
	menu_layer.visible = false
	menu.accepting_input = false
	menu.process_mode = Node.PROCESS_MODE_DISABLED  # the art stops animating


## Start run: into the first free run slot, or, with every slot full, the
## run slots open so the player picks one to replace.
func _on_start() -> void:
	var slot := SaveProfiles.free_slot()
	if slot < 0:
		open_runs(true)
		return
	SaveProfiles.active_slot = slot
	await _start_in_active_slot()


## The opening (once), the run setup when there is a choice, then the run,
## saved in SaveProfiles.active_slot.
func _start_in_active_slot() -> void:
	if not profile.opening_seen:
		menu.accepting_input = false
		await story.play(LoreText.opening_panels())
		profile.see_opening()
		menu.accepting_input = true
	# A brand-new profile's first run is the guided climb (Stage 1 of the
	# builds plan: a new player shouldn't have to find How to play).
	if is_first_run():
		start_guided_run(true)
		return
	if profile.has_choices():
		open_run_setup()
		return
	start_new_run()


## True before a profile's first run, while it has never had the guided
## climb: Start run then begins the guided climb.
func is_first_run() -> bool:
	return profile.runs_started == 0 and profile.runs_finished == 0 and not profile.has_choices() and not TutorialProgress.has_started_guided()


## Starts a run on a new mountain (seed -1 = random), at [param grade]
## with starting kit [param kit]. Await it: the loading screen comes first.
func start_new_run(seed: int = -1, grade: int = 0, kit: StringName = Unlocks.STARTER_KIT) -> void:
	await _begin_game(null, null, seed, grade, kit, true)


## The run setup: pick a grade and a starting kit, then the run starts.
func open_run_setup() -> void:
	menu.accepting_input = false
	run_setup.open_for(profile, config)


func _on_run_setup_confirmed(grade: int, kit: StringName) -> void:
	profile.remember_setup(grade, kit)
	start_new_run(-1, grade, kit)


## The Daily Climb and the challenge routes (Stage 9).
func open_daily() -> void:
	MenuSounds.play(&"click")
	menu.accepting_input = false
	daily_screen.open_for(profile, config)


## Today's climb or a challenge route was picked: it starts in the first
## free run slot, or, with every slot full, the run slots open so the
## player picks one to replace (like Start run).
func _on_special_chosen(special: StringName) -> void:
	var slot := SaveProfiles.free_slot()
	if slot < 0:
		_pending_special = special
		open_runs(true)
		return
	SaveProfiles.active_slot = slot
	await start_special_run(special)


## Starts today's Daily Climb (&"daily") or challenge route [param special]
## in SaveProfiles.active_slot. Only ever on the player's choice. Await it.
func start_special_run(special: StringName) -> void:
	var date := DailyClimb.today() if SpecialRuns.is_daily(special) else ""
	await _begin_game(null, null, -1, 0, Unlocks.STARTER_KIT, true, special, date)


## The end screen's line for a Daily Climb or a challenge route ("" for a
## normal run): which it was, and for a Daily Climb whether it beat the
## day's best.
func special_end_note(e: ExpeditionState) -> String:
	var above := above_note(e)
	var special := _special_note(e)
	if above != "" and special != "":
		return above + " " + special
	return above + special


## "Above the summit: 4 pitches, 212 m (a new best)." ("" if none were tried).
func above_note(e: ExpeditionState) -> String:
	if e == null or e.status != ExpeditionState.Status.WON or (e.above == 0 and not e.above_fell):
		return ""
	var best := " (a new best)" if profile.last_above_best else " (your best is %d)" % profile.best_above
	return "Above the summit: %d pitch%s, %s m%s." % [e.above, "" if e.above == 1 else "es", PitchFormat.metres(e.above_metres), best]


func _special_note(e: ExpeditionState) -> String:
	if e == null or e.special == &"":
		return ""
	if SpecialRuns.is_daily(e.special):
		var day := DailyClimb.pretty(e.daily_date)
		var head := "Today's Daily Climb" if e.daily_date == DailyClimb.today() else "The Daily Climb for %s" % day
		var d := profile.last_daily
		if d.is_empty() or String(d.get("date", "")) != e.daily_date:
			return head + "."
		var before := int(d.get("before", -1))
		if before < 0:
			return "%s: your first score for %s, %s." % [head, day, UIStyle.thousands(e.score)]
		if bool(d.get("best", false)):
			return "%s: a new best for %s, %s (was %s)." % [head, day, UIStyle.thousands(e.score), UIStyle.thousands(before)]
		return "%s: your best for %s stands at %s." % [head, day, UIStyle.thousands(before)]
	var r := ChallengeRoutes.route(e.special)
	if r.is_empty():
		return ""
	if e.status == ExpeditionState.Status.WON:
		return "Challenge route: %s, summited. %s ticks it on the board." % [String(r.name), String(r.who)]
	return "Challenge route: %s. It's on the board whenever you want another go." % String(r.name)


## June's register pages, from the Progress screen.
func open_register() -> void:
	register_book.open_for(profile)


func open_progress() -> void:
	MenuSounds.play(&"click")
	menu.accepting_input = false
	progress.open_for(profile)


# ---- Run slots and profiles ------------------------------------------------------------

## Load save: the profile's run slots. [param replacing]: Start run (or the
## guided climb) with every slot full, so the player picks one to replace.
func open_runs(replacing: bool = false) -> void:
	MenuSounds.play(&"click")
	menu.accepting_input = false
	runs_screen.replacing = replacing
	var focus := SaveProfiles.newest_slot() - 1
	runs_screen.open_with(_run_rows(), maxi(focus, 0))


func _fill_runs() -> void:
	if runs_screen.replacing and SaveProfiles.free_slot() > 0:
		runs_screen.replacing = false  # a slot came free: no need to replace
	runs_screen.set_rows(_run_rows())


func _run_rows() -> Array:
	var replacing := runs_screen.replacing
	runs_screen.kicker_text = ("NEW RUN  ·  PROFILE %d" if replacing else "PROFILE %d") % SaveProfiles.active
	runs_screen.title_text = "SAVED RUNS"
	runs_screen.note_text = "Every run slot is full. Pick a run to replace." if replacing else "Each profile keeps up to %d runs. A run saves at every stop on the map." % SaveProfiles.RUN_SLOTS
	var out := []
	for slot in range(1, SaveProfiles.RUN_SLOTS + 1):
		var row := {"title": "RUN %d" % slot, "filled": false, "active": false, "name": ""}
		if RunSave.exists(slot):
			row.filled = true
			var data := RunSave.load_run(config, null, slot)
			if data.is_empty():
				row.line = "This save can't be read"
			else:
				var e: ExpeditionState = data.expedition
				var when := RunSave.saved_when(data.saved_at)
				row.line = RunSave.describe(e) + ((" · saved " + when) if when != "" else "")
				row.name = e.run_name
				if e.run_name != "":
					row.title = e.run_name.to_upper()
					row.line = "Run %d · %s" % [slot, row.line]
		else:
			row.line = "Empty · Enter starts a new run here"
		out.append(row)
	return out


func _on_run_slot_chosen(i: int) -> void:
	var slot := i + 1
	if runs_screen.replacing:
		runs_screen.accepting_input = false
		confirm.ask("RUN %d" % slot, "REPLACE THIS RUN?", "Run %d will be replaced by the new one. Your unlocks and progress stay." % slot, "REPLACE IT", "KEEP IT")
		var yes: bool = await confirm.answered
		runs_screen.accepting_input = true
		if not yes:
			return
		SaveProfiles.active_slot = slot
		var guided := _slot_for_guided
		var special := _pending_special
		_leave_runs()
		if guided:
			start_guided_run()
		elif special != &"":
			start_special_run(special)
		else:
			_start_in_active_slot()
		return
	_leave_runs()
	if RunSave.exists(slot):
		load_saved_run(slot)
	else:
		SaveProfiles.active_slot = slot
		_start_in_active_slot()


func _on_run_slot_delete(i: int) -> void:
	var slot := i + 1
	if not RunSave.exists(slot):
		return
	runs_screen.accepting_input = false
	confirm.ask("RUN %d" % slot, "DELETE THIS RUN?", "Run %d is deleted for good. Your unlocks and progress stay." % slot, "DELETE RUN", "KEEP IT")
	var yes: bool = await confirm.answered
	runs_screen.accepting_input = true
	if not yes:
		return
	SaveProfiles.delete_run(slot)
	_fill_runs()
	refresh_menu()


## Closes the run slots to start or load a run (the menu stays waiting).
func _leave_runs() -> void:
	_slot_for_guided = false
	_pending_special = &""
	runs_screen.closed.disconnect(_on_runs_closed)
	runs_screen.close()
	runs_screen.closed.connect(_on_runs_closed)


func _on_runs_closed() -> void:
	_pending_special = &""
	if _slot_for_guided:
		_slot_for_guided = false
		how_to.visible = true
		return
	_on_menu_panel_closed()
	menu.focus_default()


## Profile on the main menu: the four profiles.
func open_profiles() -> void:
	MenuSounds.play(&"click")
	menu.accepting_input = false
	profiles_screen.open_with(_profile_rows(), SaveProfiles.active - 1)


func _profile_rows() -> Array:
	profiles_screen.kicker_text = "WHO IS CLIMBING"
	profiles_screen.title_text = "PROFILES"
	profiles_screen.note_text = "Each profile keeps its own unlocks, grades, June's pages and saved runs. Settings are shared."
	var out := []
	for n in range(1, SaveProfiles.COUNT + 1):
		var active := n == SaveProfiles.active
		var p := SaveProfiles.load_profile(n)
		var named := p.display_name != ""
		var row := {"title": p.name_in_slot(n).to_upper() + ("  ·  PLAYING" if active else ""), "active": active, "filled": SaveProfiles.has_data(n), "avatar": p.avatar_in_slot(n), "color": p.color_in_slot(n)}
		if not row.filled or (p.runs_finished == 0 and p.unlocked.is_empty() and SaveProfiles.used_slots(n).is_empty() and not p.opening_seen):
			row.line = ("Profile %d · " % n if named else "") + "New · starts fresh, with no unlocks yet"
		else:
			var bits := []
			if named:
				bits.append("Profile %d" % n)
			bits.append("Grade %d open" % p.highest_grade if p.highest_grade > 0 else "Standard grade")
			bits.append("%d summit%s" % [p.summits, "" if p.summits == 1 else "s"])
			bits.append("%d run%s" % [p.runs_finished, "" if p.runs_finished == 1 else "s"])
			bits.append("%d unlock%s" % [p.unlocked.size(), "" if p.unlocked.size() == 1 else "s"])
			var saved := SaveProfiles.used_slots(n).size()
			bits.append("%d saved run%s" % [saved, "" if saved == 1 else "s"])
			row.line = " · ".join(bits)
		out.append(row)
	return out


## Edit beside a profile: its name, colour and picture.
func _on_profile_edit(i: int) -> void:
	var n := i + 1
	var p := SaveProfiles.load_profile(n)
	_editing_profile = n
	_editing_run = 0
	profiles_screen.accepting_input = false
	edit_panel.profile = p
	edit_panel.open_profile("PROFILE %d" % n, p.display_name, "Profile %d" % n, p.color_in_slot(n), p.avatar_in_slot(n))


## Rename beside a saved run.
func _on_run_rename(i: int) -> void:
	var slot := i + 1
	if not RunSave.exists(slot):
		return
	_editing_profile = 0
	_editing_run = slot
	runs_screen.accepting_input = false
	edit_panel.open_run("RUN %d" % slot, String(runs_screen.rows[i].get("name", "")), "Run %d" % slot)


func _on_edit_saved(new_name: String, color_index: int, avatar_index: int) -> void:
	if _editing_profile > 0:
		var n := _editing_profile
		var p := SaveProfiles.load_profile(n)
		p.set_look(new_name, color_index, avatar_index)
		if n == SaveProfiles.active:
			profile = PlayerProfile.current()
		profiles_screen.set_rows(_profile_rows())
	elif _editing_run > 0:
		RunSave.rename(_editing_run, new_name)
		runs_screen.set_rows(_run_rows())
	refresh_menu()


func _on_edit_closed() -> void:
	if _editing_profile > 0:
		profiles_screen.accepting_input = true
	elif _editing_run > 0:
		runs_screen.accepting_input = true
	_editing_profile = 0
	_editing_run = 0


func _on_profile_chosen(i: int) -> void:
	var n := i + 1
	if n != SaveProfiles.active:
		switch_profile(n)
	profiles_screen.close()


## Plays profile [param n] from now on: its unlocks, grades and runs.
func switch_profile(n: int) -> void:
	SaveProfiles.switch_to(n)
	profile = PlayerProfile.current()
	refresh_menu()


func _on_profile_delete(i: int) -> void:
	var n := i + 1
	if not SaveProfiles.has_data(n):
		return
	var saved := SaveProfiles.used_slots(n).size()
	profiles_screen.accepting_input = false
	var what := "Its unlocks, grades, June's pages and Summit Log" if saved == 0 else "Its unlocks, grades, June's pages, Summit Log and %d saved run%s" % [saved, "" if saved == 1 else "s"]
	confirm.ask("PROFILE %d" % n, "DELETE PROFILE %d?" % n, what + " are deleted for good. This can't be undone.", "DELETE PROFILE", "KEEP IT")
	var yes: bool = await confirm.answered
	profiles_screen.accepting_input = true
	if not yes:
		return
	SaveProfiles.delete_profile(n)
	if n == SaveProfiles.active:
		profile = PlayerProfile.current()
	profiles_screen.set_rows(_profile_rows())
	refresh_menu()


func _on_menu_panel_closed() -> void:
	if game == null:
		refresh_menu()
		menu.accepting_input = true


## How to play → Play the guided climb: a new run on the guided mountain
## with the coach's tips, in a free run slot. With every slot full the
## run slots open so the player picks one to replace, like Start run.
func _on_guided() -> void:
	var slot := SaveProfiles.free_slot()
	if slot < 0:
		how_to.visible = false
		_slot_for_guided = true
		open_runs(true)
		return
	SaveProfiles.active_slot = slot
	start_guided_run()


## A new run on [constant GUIDED_SEED] with tips from the first stop.
## [param morning]: from Start run on a new profile, so the morning at the
## inn plays first and the run counts on the tally like any other.
func start_guided_run(morning: bool = false) -> void:
	if how_to.is_open():
		how_to.close()
	TutorialProgress.start_guided(GUIDED_SEED)
	await _begin_game(null, null, GUIDED_SEED, 0, Unlocks.STARTER_KIT, morning)
	# The guided climb always teaches the first pitch's turn, even on a
	# profile that has had that lesson before.
	if game != null:
		game.guided_pitch = true
	coach.begin()


## Loads the run saved in [param slot] (0 = the active slot). Returns false
## if there is none (or it is broken). Await it: the loading screen comes first.
func load_saved_run(slot: int = 0) -> bool:
	if slot > 0:
		SaveProfiles.active_slot = slot
	var data := RunSave.load_run(config)
	if data.is_empty():
		refresh_menu()
		return false
	await _begin_game(data.expedition, data.stats)
	# A run saved above the summit carries on up there.
	var le: ExpeditionState = data.expedition
	if game != null and le.climbing_above and le.status == ExpeditionState.Status.WON and not le.above_fell:
		game.resume_above()
		return true
	# A saved guided climb keeps its tips.
	if TutorialProgress.is_guided(data.expedition.seed):
		coach.begin()
	return true


## [param morning]: a new run from Start run, so the morning at the inn
## plays (RunOpening) as the loading screen fades, then the map camera glides
## from the inn to base camp.
## [param special] and [param date]: a Daily Climb or challenge route
## (Stage 9, SpecialRuns) in place of [param grade] and [param kit].
func _begin_game(state: ExpeditionState, p_stats: RunStats, seed: int = -1, grade: int = 0, kit: StringName = Unlocks.STARTER_KIT, morning: bool = false, special: StringName = &"", date: String = "") -> void:
	if _starting:
		return
	_starting = true
	if game != null:
		_end_game()
	coach.stop()
	MenuSounds.play(&"click")
	menu.accepting_input = false
	_begin_loading(state, grade, special, date)
	var files := await loading.load_files()
	var packed: PackedScene = files.get(EXPEDITION_SCENE)
	if packed == null:
		packed = load(EXPEDITION_SCENE)
	_hide_menu()
	await loading.run_step("Building the mountain", _make_game.bind(packed, state, p_stats, seed, grade, kit, special, date))
	await loading.frame_step("Drawing the mountain")
	var panels: Array = []
	if morning and game != null:
		panels = _morning_panels(grade, kit if special == &"" else game.expedition.kit)
		if not panels.is_empty():
			# Under the loading screen, so it fades straight into the inn.
			game.map_screen.accepting_input = false
			story.play(panels)
	await loading.finish()
	_starting = false
	if morning:
		await _after_morning(panels)


## The morning's panels for a new run, and the run counted on the board.
func _morning_panels(grade: int, kit: StringName) -> Array:
	var where := ""
	var e := game.expedition
	if e != null and e.map != null and not e.map.weathers.is_empty() and not config.acts.is_empty():
		var w: WeatherDefinition = e.map.weathers[0]
		where = LoreText.MORNING_WEATHER % [config.acts[0].display_name, w.display_name if w != null else "fair"]
	var grade_line := ""
	if grade > 0:
		grade_line = "%s: %s" % [DifficultyGrades.label(grade), DifficultyGrades.rule_text(grade, config)]
	# A Daily Climb or a challenge route: its rules where a grade's go.
	var special_line := _special_morning_line(e)
	if special_line != "":
		grade_line = special_line
	var panels := RunOpening.panels(profile, grade, kit, GameSettings.run_opening, where, grade_line)
	# The walk out of the inn shows the mountain this run climbs.
	for p: Dictionary in panels:
		if String(p.get("kind", "")) == "film":
			p["mountain"] = game.map_screen.view.mountain_mesh()
	if panels.is_empty():
		profile.start_run()
	else:
		profile.start_run(String(panels[0].get("line_id", "")), bool(panels[0].get("once", false)))
	return panels


## The rules of a Daily Climb or challenge route, for the morning ("" for
## a normal run).
func _special_morning_line(e: ExpeditionState) -> String:
	if e == null or e.special == &"":
		return ""
	if SpecialRuns.is_daily(e.special):
		return "Today's Daily Climb. " + " ".join(DailyClimb.rules_text(config, e.daily_date))
	var r := ChallengeRoutes.route(e.special)
	return "Challenge route, %s: %s" % [String(r.name), ChallengeRoutes.rule_text(r)] if not r.is_empty() else ""


## After the morning: the camera glides from the inn to base camp, then the
## map takes input.
func _after_morning(panels: Array) -> void:
	if story.is_open():
		await story.finished
	if game == null:
		return
	if not panels.is_empty() and not StoryScene.auto_skip:
		await game.map_screen.view.glide_from_inn()
		if game == null:
			return
		game.map_screen.toast(LoreText.NEW_MOUNTAIN % game.expedition.seed, UIStyle.SANDSTONE_LIGHT, 2.4)
	game.map_screen.accepting_input = true


## The loading screen for a run: a loading picture (or the key art), where
## the run starts, and a line of story or a tip.
func _begin_loading(state: ExpeditionState, grade: int, special: StringName = &"", date: String = "") -> void:
	# The loading pictures and the key art take turns.
	var pictures := ScreenArt.loading_pictures()
	var key := ScreenArt.key_art()
	if key != null:
		pictures.append(key)
	var picture: Texture2D = pictures[_runs_started % pictures.size()] if not pictures.is_empty() else null
	_runs_started += 1
	var kicker := "SETTING OUT"
	var title := "Base camp"
	if state != null:
		kicker = "PICKING UP YOUR SAVE"
		var act := state.current_act()
		if state.current() != null and act < config.acts.size():
			title = "%s · %s" % [state.act_label(act), config.acts[act].display_name]
	elif SpecialRuns.is_daily(special):
		kicker = "SETTING OUT  ·  DAILY CLIMB"
		title = "%s · %s" % [DailyClimb.pretty(date), DailyClimb.twist_names(date)]
	elif ChallengeRoutes.is_route(special):
		kicker = "SETTING OUT  ·  CHALLENGE ROUTE"
		title = String(ChallengeRoutes.route(special).name)
	elif grade > 0:
		kicker = "SETTING OUT  ·  GRADE %d" % grade
	loading.begin(&"run", kicker, title, LoadingScreen.next_line(), picture, [EXPEDITION_SCENE], 2)
	# Behind a tall picture: the backdrop of the act the run starts in.
	loading.backdrop = ScreenArt.act_backdrop(state.current_act() if state != null else 0)


func _make_game(packed: PackedScene, state: ExpeditionState, p_stats: RunStats, seed: int, grade: int, kit: StringName, special: StringName = &"", date: String = "") -> void:
	game = packed.instantiate()
	game.menu_mode = true
	game.loading = loading
	game.start_state = state
	# N on the map starts the next mountain with the same grade and kit.
	game.run_grade = state.grade if state != null else grade
	game.run_kit = state.kit if state != null else kit
	# A Daily Climb or challenge route: N on the map climbs it again.
	game.run_special = state.special if state != null else special
	game.run_daily_date = state.daily_date if state != null else date
	game.card_pool = SpecialRuns.card_pool(CardPool.load_all(), profile, game.run_special)
	# v0.3: gear and cards this profile hasn't opened stay out of rewards and Prue.
	ExpeditionState.locked_gear = Unlocks.locked_gear(profile)
	ExpeditionState.locked_cards = Unlocks.pitch_locked_cards(profile)
	stats = p_stats
	_loading = state != null
	game.expedition_started.connect(_on_expedition_started)
	game.map_ready.connect(save_run)
	game.above_checkpoint.connect(func() -> void:
		if game != null and game.expedition != null and game.expedition.climbing_above and not game.expedition.above_fell:
			RunSave.save(game.expedition, stats))
	game.section_finished.connect(_on_section_finished)
	game.pitch_finished.connect(func(node: MapNode, result: PitchResult) -> void:
		if stats != null and game != null:
			stats.record_pitch(node, result))
	game.expedition_ended.connect(_on_expedition_ended)
	game.guided_pitch = not profile.pitch_lesson_done
	game.pitch_lesson_done.connect(func() -> void:
		profile.pitch_lesson_done = true
		profile.save())
	add_child(game)
	# The Menu plaque sits over the map: points under it can't be picked.
	game.map_screen.markers.blockers.append(menu_plaque)
	if state == null and seed >= 0:
		game.new_expedition(seed)
	_loading = false


func _end_game() -> void:
	if game == null:
		return
	game.queue_free()
	remove_child(game)
	game = null


func _on_expedition_started(e: ExpeditionState) -> void:
	# A loaded run keeps its stats; a new mountain (also N on the map) starts fresh ones.
	if not _loading or stats == null:
		stats = RunStats.begin(e)


func _on_section_finished(node: MapNode, result: EncounterResult) -> void:
	if stats != null and game != null:
		stats.record_section(game.expedition, node, result)


func _on_expedition_ended(e: ExpeditionState) -> void:
	coach.stop()
	RunSave.delete()
	RunLog.write(e)
	# Past runs: before record_run, which adds the run to the profile's recent list.
	RunHistory.record(e, stats, profile)
	var unlocked := profile.record_run(e)
	game.map_screen.accepting_input = false
	game.map_screen.end_panel.visible = false
	var run_stats := stats if stats != null else RunStats.begin(e)
	if e.status == ExpeditionState.Status.WON:
		var first := profile.pages_read.is_empty()
		# A Daily Climb or challenge route counts as Grade 0 for June's pages.
		var page_grade := PlayerProfile.ladder_grade_of(e)
		var new_page := profile.read_page(page_grade)
		if new_page:
			profile.mark_last_run_new_page()
		await story.play(LoreText.summit_panels(page_grade, new_page, first))
	else:
		await story.play([LoreText.SENT_DOWN])
	if game == null or game.expedition != e:
		return
	end_screen.show_run(e, run_stats, unlocked, profile.last_chalk_before, profile.chalk_total(), special_end_note(e))


## Writes the run (on every stop on the map).
func save_run() -> void:
	if game != null and game.expedition != null and game.expedition.status == ExpeditionState.Status.CLIMBING:
		RunSave.save(game.expedition, stats)


func back_to_menu() -> void:
	coach.stop()
	get_tree().paused = false
	_end_game()
	stats = null
	show_menu()


## Climb again, from the end screen (Stage 7): straight on to the next
## run, past the main menu: the run setup when there is a grade or a kit
## to pick (Esc there goes back to the menu), otherwise a new run at once.
## Only ever on the player's press.
func climb_again() -> void:
	# After a Daily Climb or challenge route: the same climb again (today's
	# Daily Climb if the day has turned), still only on the player's press.
	var special: StringName = game.expedition.special if game != null and game.expedition != null else &""
	back_to_menu()
	if special != &"":
		await _on_special_chosen(special)
		return
	await _on_start()


## Quits to the main menu from the pause menu. On the map the run saves as it
## is; mid-climb or at a trader the save from the stop before stands.
func save_and_quit_to_menu() -> void:
	if at_map_stop():
		save_run()
	pause_menu.close()
	back_to_menu()


## True on the map between stops: the moment the run can be saved as it is.
func at_map_stop() -> bool:
	return game != null and game.expedition != null and not game.in_section


# ---- Pause and settings ----------------------------------------------------------------

## True on the map with nothing else open: the moment the pause menu may open.
func _map_idle() -> bool:
	if game == null or game.encounter != null or game.expedition == null:
		return false
	if loading != null and loading.is_showing():
		return false
	if game.expedition.status != ExpeditionState.Status.CLIMBING:
		return false
	if game.reward_screen.is_open() or game.deck_editor.is_open() or game.trader_screen.is_open() or game.event_screen.is_open():
		return false
	if pause_menu.is_open() or settings.is_open() or end_screen.is_open() or confirm.is_open():
		return false
	if how_to.is_open() or coach.is_showing():
		return false
	if story != null and story.is_open():
		return false
	return game.map_screen.is_inside_tree() and game.map_screen.accepting_input


## True when the pause menu may open: a run is under way and nothing else
## of the shell (or the deck editor) is open. Esc also needs the screen
## below to have nothing to clear with Esc itself (_escape_pauses): a picked
## map point, option or card. The reward and trader screens let Esc through
## when nothing is picked.
func can_pause() -> bool:
	if game == null or game.expedition == null:
		return false
	if loading != null and loading.is_showing():
		return false
	if game.expedition.status != ExpeditionState.Status.CLIMBING:
		return false
	if pause_menu.is_open() or settings.is_open() or end_screen.is_open() or confirm.is_open():
		return false
	if how_to.is_open() or coach.is_showing():
		return false
	if game.deck_editor.is_open():
		return false
	return true


## Esc pauses only when the screen below has nothing to clear with it.
func _escape_pauses() -> bool:
	if not can_pause():
		return false
	# Esc closes the look at the map or the deck first.
	if game.peeking or (game.pitch_deck_view != null and game.pitch_deck_view.is_open()):
		return false
	if game.encounter != null and game.encounter.wants_escape():
		return false
	if not game.in_section and game.map_screen.markers.selected_id != -2:
		return false
	return true


func open_pause() -> void:
	if not can_pause():
		return
	MenuSounds.play(&"click")
	var e := game.expedition
	var cur := e.current()
	var where := "Base camp" if cur == null else "%s · %s" % [e.act_label(cur.act), e.section_label(cur)]
	if e.special != &"":
		where = "%s · %s" % [SpecialRuns.label(e), where]
	elif e.grade > 0:
		where = "Grade %d · %s" % [e.grade, where]
	var info := "%s · Grip %d · Stamina %d · Supplies %d · Score %s" % [where, e.grip, e.stamina, e.deck.supplies, UIStyle.thousands(e.score)]
	if e.pitch_mode:
		# v0.3 has no trail Stamina, and its score is the metres climbed.
		info = "%s · Grip %d of %d · Supplies %d · %s m climbed" % [where, e.grip, e.max_grip, e.deck.supplies, UIStyle.thousands(e.score)]
	pause_menu.set_context(info, _quit_note(), at_map_stop())
	menu_plaque.visible = false  # _process stops while paused
	get_tree().paused = true
	pause_menu.open()


## What quitting from the pause menu keeps, in plain words.
func _quit_note() -> String:
	if at_map_stop():
		return PauseMenu.MAP_NOTE
	var before := game.expedition.map.node(game.expedition.visited[game.expedition.visited.size() - 2]) if game.expedition.visited.size() >= 2 else null
	var where := "base camp" if before == null else before.title()
	if game.section_kind == MapNode.Kind.SHOP:
		return "Quitting now undoes this visit to Prue. Your save is from %s, just before it." % where
	if game.section_kind == MapNode.Kind.EVENT:
		return "Quitting now undoes this event. Your save is from %s, just before it, and the event will play out the same way." % where
	return "Quitting now loses this climb. Your save is from %s, just before it." % where


func close_pause() -> void:
	pause_menu.close()
	get_tree().paused = false


func open_settings(from_pause: bool) -> void:
	_settings_from_pause = from_pause
	if from_pause:
		pause_menu.visible = false
	else:
		menu.accepting_input = false
	settings.open()


## How to play, from the main menu (with the guided climb) or the pause menu.
func open_how_to(from_pause: bool) -> void:
	_how_to_from_pause = from_pause
	if from_pause:
		pause_menu.visible = false
	else:
		menu.accepting_input = false
	how_to.open_guide(not from_pause)


## Mags's guidebook, from the pause menu: the goals, with this run's counts.
func open_guidebook() -> void:
	MenuSounds.play(&"click")
	pause_menu.visible = false
	guidebook.open_for(profile, game.expedition if game != null else null)


func _on_guidebook_closed() -> void:
	if pause_menu.is_open():
		pause_menu.visible = true


func _on_how_to_closed() -> void:
	if _how_to_from_pause and pause_menu.is_open():
		pause_menu.visible = true
	elif game == null:
		menu.accepting_input = true


func _on_settings_closed() -> void:
	if _settings_from_pause and pause_menu.is_open():
		pause_menu.visible = true
	elif game == null:
		menu.accepting_input = true


func _input(event: InputEvent) -> void:
	# Esc anywhere in a run: the screen below clears its own selection
	# first (see _escape_pauses), otherwise the pause menu opens.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _escape_pauses():
			open_pause()
			get_viewport().set_input_as_handled()


func _place_plaque() -> void:
	var vs := get_viewport().get_visible_rect().size
	menu_plaque.position = Vector2(vs.x - menu_plaque.size.x - 16, vs.y - menu_plaque.size.y - 12)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		# Mid-climb the save from the stop before stands.
		if at_map_stop():
			save_run()
