extends SceneTree
## Writes the first version of the expedition content as resources:
##   resources/expedition/acts/*.tres            (three acts, their weather)
##   resources/expedition/expedition_config.tres (patterns + beat library)
##
##   godot --headless --script res://scripts/tools/build_expedition_content.gd
##
## Run once to create the files. After that, edit the .tres files in the
## Inspector: running this again OVERWRITES them with these defaults.
## All numbers are prototype placeholders for balancing.

const R := BeatPiece.Role
const K := SectionPattern.Kind


func _init() -> void:
	var cfg := ExpeditionConfig.new()
	cfg.pieces = _pieces()
	cfg.patterns = _patterns()
	var acts: Array[ActDefinition] = [_act_lower_slopes(), _act_glacier(), _act_summit_ridge()]
	var files := ["act_1_lower_slopes", "act_2_glacier", "act_3_summit_ridge"]
	for i in acts.size():
		var path := "res://resources/expedition/acts/%s.tres" % files[i]
		var err := ResourceSaver.save(acts[i], path)
		assert(err == OK, "could not save %s" % path)
		acts[i] = load(path)
	cfg.acts = acts
	var err := ResourceSaver.save(cfg, "res://resources/expedition/expedition_config.tres")
	print("saved expedition_config.tres: ", error_string(err))
	quit(0 if err == OK else 1)


# ---- Beats ---------------------------------------------------------------------

func _move(id: String, name: String, desc: String, stamina: int, grip: int, momentum: int, points: int, difficult := false, dangerous := false, perfect_at := 80) -> BeatDefinition:
	var b := BeatDefinition.new()
	b.id = StringName(id)
	b.display_name = name
	b.description = desc
	b.stamina_cost = stamina
	# Generated sections chain together with Grip carried over, so their
	# moves cost about two thirds of the Grip of the hand-made Broken Ridge; hazards
	# stay at full strength and decide most of a run.
	b.grip_cost = maxi(1, roundi(grip * 0.65))
	b.momentum_gain = momentum
	b.base_points = points
	b.is_difficult = difficult
	b.is_dangerous = dangerous
	b.perfect_grip_threshold = perfect_at
	return b


func _hazard(id: String, name: String, desc: String, hazard: String, severity: int, stamina: int, grip: int, points: int) -> BeatDefinition:
	var b := _move(id, name, desc, stamina, grip, 5, points)
	b.hazard_name = hazard
	b.hazard_severity = severity
	return b


func _rest(id: String, name: String, desc: String, stamina: int, grip: int) -> BeatDefinition:
	var b := BeatDefinition.new()
	b.id = StringName(id)
	b.display_name = name
	b.description = desc
	b.kind = BeatDefinition.Kind.REST
	b.base_points = 0
	b.can_be_perfect = false
	b.stamina_restore = stamina
	b.grip_restore = grip
	return b


func _piece(beat: BeatDefinition, roles: int, terrain: String, weight := 1.0, min_act := 0) -> BeatPiece:
	var p := BeatPiece.new()
	p.beat = beat
	p.roles = roles
	p.terrain = StringName(terrain)
	p.weight = weight
	p.min_act = min_act
	return p


func _pieces() -> Array[BeatPiece]:
	var out: Array[BeatPiece] = []
	# Rock (Act I: Lower Slopes)
	out.append(_piece(_move("easy_scramble", "Easy Scramble", "Broken blocks and good holds. A chance to build Momentum.", 7, 2, 5, 10), R.OPENER, "rock"))
	out.append(_piece(_move("easy_ascent", "Easy Ascent", "A straightforward sequence. A chance to build Momentum.", 8, 3, 5, 10), R.OPENER, "rock"))
	out.append(_piece(_move("low_slab", "Low-Angle Slab", "Smooth rock that rewards balance.", 8, 3, 5, 10), R.OPENER | R.BUILD, "rock"))
	out.append(_piece(_move("hand_crack", "Hand Crack", "A clean crack: jam, pull, repeat.", 12, 5, 6, 15), R.BUILD, "rock"))
	out.append(_piece(_move("long_reach", "Long Reach", "A difficult reach that tests technique and Grip.", 15, 8, 8, 25, true, false, 85), R.BUILD | R.CRUX, "rock"))
	out.append(_piece(_move("narrow_chimney", "Narrow Chimney", "Back on one wall, feet on the other. Hard work.", 14, 6, 7, 25, true), R.BUILD | R.CRUX, "rock"))
	out.append(_piece(_hazard("loose_rock", "Loose Rock", "Unstable holds. Poor preparation means a slip.", "Loose Rock", 18, 10, 5, 10), R.HAZARD, "rock"))
	out.append(_piece(_hazard("rockfall_gully", "Rockfall Gully", "Stones rattle down from above. Unprepared, one finds you.", "Rockfall", 16, 11, 4, 15), R.HAZARD, "rock"))
	out.append(_piece(_hazard("wet_slab", "Wet Slab", "Seeping water makes the rock slick.", "Wet Slab", 14, 9, 6, 15), R.HAZARD, "rock"))
	out.append(_piece(_rest("resting_ledge", "Resting Ledge", "A chance to recover Stamina and prepare.", 25, 10), R.REST, "rock"))
	out.append(_piece(_rest("pine_ledge", "Pine Ledge", "A tree-lined ledge: shade, roots to hold and a moment to breathe.", 22, 12), R.REST, "rock"))
	out.append(_piece(_move("overhang_pull", "Overhang Pull", "A powerful pull over a roof. Big points if you stay on.", 18, 10, 10, 60, true, true, 75), R.CRUX | R.FINISH, "rock"))
	out.append(_piece(_move("final_ascent", "Final Ascent", "A challenging finish and a strong score opportunity.", 20, 12, 12, 75, true, true, 75), R.FINISH, "rock"))
	out.append(_piece(_move("summit_block", "Summit Block", "One last awkward block to the top.", 14, 7, 8, 40, true), R.FINISH, "rock"))
	# Ice (Act II: The Glacier)
	out.append(_piece(_move("snow_slope", "Snow Slope", "Kick steps up firm snow.", 10, 2, 5, 10), R.OPENER, "ice"))
	out.append(_piece(_move("glacier_walk", "Glacier Walk", "Roped up, weaving between the cracks.", 9, 3, 5, 10), R.OPENER | R.BUILD, "ice"))
	out.append(_piece(_move("cut_steps", "Cut Steps", "Chop a ladder of steps into hard ice.", 13, 5, 6, 15), R.BUILD, "ice"))
	out.append(_piece(_move("front_pointing", "Front-Pointing", "Crampon tips and axe picks on steep ice.", 16, 7, 8, 25, true), R.BUILD | R.CRUX, "ice"))
	out.append(_piece(_move("ice_pillar", "Ice Pillar", "A frozen waterfall, steep and fragile.", 18, 9, 9, 30, true, false, 85), R.BUILD | R.CRUX, "ice"))
	out.append(_piece(_hazard("brittle_ice", "Brittle Ice", "The ice shatters in plates under each swing.", "Brittle Ice", 20, 12, 5, 15), R.HAZARD, "ice"))
	out.append(_piece(_hazard("snow_bridge", "Snow Bridge", "A thin bridge over a crevasse. Unprepared, it gives way.", "Hidden Crevasse", 22, 10, 4, 15), R.HAZARD, "ice"))
	out.append(_piece(_hazard("serac_shadow", "Serac Shadow", "Towers of ice lean overhead. Chunks break off without warning.", "Falling Ice", 18, 12, 5, 20), R.HAZARD, "ice", 1.0, 1))
	out.append(_piece(_rest("ice_cave", "Ice Cave", "A blue cave out of the wind. Rest and warm your hands.", 24, 8), R.REST, "ice"))
	out.append(_piece(_rest("sheltered_ledge", "Sheltered Ledge", "A snow shelf under an overhang.", 20, 12), R.REST, "ice"))
	out.append(_piece(_move("icicle_overhang", "Icicle Overhang", "Hook the icicles, swing out, pull over. Huge points if it holds.", 20, 11, 11, 70, true, true, 75), R.CRUX | R.FINISH, "ice"))
	out.append(_piece(_move("over_the_serac", "Over the Serac", "Top out over a wall of blue ice.", 18, 10, 10, 60, true, true, 75), R.FINISH, "ice"))
	# Ridge (Act III: Summit Ridge)
	out.append(_piece(_move("ridge_walk", "Ridge Walk", "Steady steps along the crest.", 9, 3, 5, 10), R.OPENER, "ridge"))
	out.append(_piece(_move("rock_step", "Rock Step", "A short wall of frozen rock.", 12, 5, 6, 15), R.OPENER | R.BUILD, "ridge"))
	out.append(_piece(_move("knife_edge", "Knife Edge", "A ridge as thin as a blade. One foot each side.", 15, 8, 8, 25, true), R.BUILD | R.CRUX, "ridge"))
	out.append(_piece(_move("exposed_traverse", "Exposed Traverse", "Sideways along a sheer face, a long way above the glacier.", 13, 6, 7, 20, false, true), R.BUILD, "ridge"))
	out.append(_piece(_move("gendarme", "Gendarme", "A rock tower blocks the ridge. Over it, not around.", 18, 9, 9, 30, true, false, 85), R.BUILD | R.CRUX, "ridge"))
	out.append(_piece(_hazard("cornice", "Cornice", "Overhanging snow. Step too far and it breaks away.", "Cornice", 22, 11, 5, 20), R.HAZARD, "ridge"))
	out.append(_piece(_hazard("gusting_wind", "Gusting Wind", "The wind arrives all at once and tries to peel you off.", "Gusting Wind", 18, 12, 4, 15), R.HAZARD, "ridge"))
	out.append(_piece(_hazard("rotten_snow", "Rotten Snow", "Sun-rotted snow that collapses under weight.", "Rotten Snow", 16, 10, 6, 15), R.HAZARD, "ridge"))
	out.append(_piece(_rest("bivouac_ledge", "Bivouac Ledge", "Just enough room to sit, eat and breathe.", 22, 10), R.REST, "ridge"))
	out.append(_piece(_rest("wind_notch", "Wind Notch", "A gap in the ridge, out of the wind for a moment.", 18, 12), R.REST, "ridge"))
	out.append(_piece(_move("summit_tower", "Summit Tower", "The last tower of rock and ice. Everything you have left.", 22, 12, 12, 80, true, true, 75), R.CRUX | R.FINISH, "ridge"))
	out.append(_piece(_move("final_crest", "Final Crest", "Up the last crest into the light.", 18, 10, 10, 60, true, true, 75), R.FINISH, "ridge"))
	# Draining, Rattling and Numbing hazards (22 Dec 2026).
	out.append_array(preload("res://scripts/tools/add_hazard_kinds.gd").pieces())
	return out


# ---- Section patterns -------------------------------------------------------------

func _pattern(id: String, name: String, slots: Array, kinds: int, weight := 1.0) -> SectionPattern:
	var p := SectionPattern.new()
	p.id = StringName(id)
	p.display_name = name
	p.slots = PackedInt32Array(slots)
	p.kinds = kinds
	p.weight = weight
	return p


func _patterns() -> Array[SectionPattern]:
	var out: Array[SectionPattern] = []
	out.append(_pattern("steady_line", "Steady line", [R.OPENER, R.BUILD, R.HAZARD, R.REST, R.FINISH], K.CLIMB, 2.0))
	out.append(_pattern("quick_dash", "Quick dash", [R.OPENER, R.HAZARD, R.BUILD, R.FINISH], K.CLIMB, 1.0))
	out.append(_pattern("long_haul", "Long haul", [R.OPENER, R.BUILD, R.REST, R.BUILD, R.HAZARD, R.FINISH], K.CLIMB, 1.5))
	out.append(_pattern("twin_hazards", "Twin hazards", [R.OPENER, R.HAZARD, R.BUILD, R.REST, R.HAZARD, R.FINISH], K.CLIMB | K.TECHNICAL, 1.0))
	out.append(_pattern("technical_wall", "Technical wall", [R.OPENER, R.BUILD, R.CRUX, R.HAZARD, R.REST, R.CRUX, R.FINISH], K.TECHNICAL, 1.5))
	out.append(_pattern("hard_start", "Hard start", [R.OPENER, R.CRUX, R.HAZARD, R.REST, R.BUILD, R.FINISH], K.TECHNICAL, 1.0))
	out.append(_pattern("crux_long", "The long climb", [R.OPENER, R.BUILD, R.HAZARD, R.REST, R.BUILD, R.CRUX, R.HAZARD, R.REST, R.CRUX, R.FINISH], K.CRUX, 1.0))
	out.append(_pattern("crux_gauntlet", "The gauntlet", [R.OPENER, R.BUILD, R.HAZARD, R.BUILD, R.REST, R.HAZARD, R.CRUX, R.BUILD, R.FINISH], K.CRUX, 1.0))
	return out


# ---- Acts --------------------------------------------------------------------------

func _weather(id: String, name: String, desc: String, hazard := 0, stamina := 0, grip := 0, rest := 0) -> WeatherDefinition:
	var w := WeatherDefinition.new()
	w.id = StringName(id)
	w.display_name = name
	w.description = desc
	w.hazard_severity_add = hazard
	w.stamina_cost_add = stamina
	w.grip_cost_add = grip
	w.rest_stamina_add = rest
	return w


func _act_lower_slopes() -> ActDefinition:
	var a := ActDefinition.new()
	a.id = &"lower_slopes"
	a.display_name = "Lower Slopes"
	a.subtitle = "Rock, pine forest and warm air"
	a.terrain = &"rock"
	a.terrain_label = "Rock and pine"
	a.cost_scale = 1.05
	a.hazard_add = 2
	a.points_scale = 1.0
	a.completion_points = 100
	a.test_start_grip = 55
	a.test_start_stamina = 55
	a.target_factor = 1.4
	a.slip_grip = 10
	a.weathers = [
		_weather("clear_skies", "Clear Skies", "Good conditions on the lower slopes."),
		_weather("warm_afternoon", "Warm Afternoon", "The sun loosens the rock: hazards hit harder.", 3),
		_weather("morning_drizzle", "Morning Drizzle", "Damp holds cost a little more Grip.", 2, 0, 1),
	]
	a.set_pieces = [load("res://resources/encounters/broken_ridge.tres")]
	a.set_piece_chance = 0.6
	a.name_adjectives = PackedStringArray(["Broken", "Crumbling", "Mossy", "Sunlit", "Split", "Red", "Pine", "Hollow", "Weathered", "Leaning"])
	a.name_features = PackedStringArray(["Ridge", "Slab", "Buttress", "Gully", "Chimney", "Wall", "Arete", "Spur"])
	a.crux_name = "The Old Buttress"
	a.crux_description = "A wall of old grey rock across the mountain, like a bouncer at a club door. There is no way round it, only up: the hardest climb of the act."
	a.crux_rules = _crux_rules(["pumped_forearms","one_way_up"])
	a.rock_color = Color("c98a55")
	a.rock_dark_color = Color("7a4a2c")
	a.cover_color = Color("4f6b38")
	a.sky_top_color = Color(0.36, 0.55, 0.82)
	a.sky_horizon_color = Color(0.74, 0.82, 0.92)
	a.ground_color = Color(0.55, 0.36, 0.24)
	a.snowfall = 0.0
	return a


func _act_glacier() -> ActDefinition:
	var a := ActDefinition.new()
	a.id = &"glacier"
	a.display_name = "The Glacier"
	a.subtitle = "Ice, crevasses and cold"
	a.terrain = &"ice"
	a.terrain_label = "Glacier ice"
	a.cost_scale = 1.2
	a.hazard_add = 6
	a.points_scale = 1.35
	a.completion_points = 140
	a.test_start_grip = 72  # balance pass 21 Dec 2026 (was 60)
	a.test_start_stamina = 72
	a.target_factor = 2.0
	a.slip_grip = 14
	a.weathers = [
		_weather("cold_snap", "Cold Snap", "Hazards bite harder and every move tires you more.", 4, 1),
		_weather("fresh_snow", "Fresh Snow", "Soft snow hides the ice: hazards hit harder.", 3),
		_weather("still_air", "Still Air", "Calm and clear: resting ledges restore more Stamina.", 0, 0, 0, 5),
	]
	a.name_adjectives = PackedStringArray(["Frozen", "Blue", "Glass", "Hollow", "Groaning", "Shattered", "Silent", "Pale"])
	a.name_features = PackedStringArray(["Serac", "Icefall", "Couloir", "Ice Wall", "Snow Bridge", "Crevasse", "Ice Step"])
	a.crux_name = "The Great Icefall"
	a.crux_description = "A frozen river of ice towers and crevasses, tipped on its end. Grandad Arthur said to answer every point it makes, as it comes, calmly."
	a.crux_rules = _crux_rules(["shifting_seracs","bitter_cold"])
	a.rock_color = Color("7f9fb5")
	a.rock_dark_color = Color("3f5a70")
	a.cover_color = Color("dce7ee")
	a.sky_top_color = Color(0.30, 0.45, 0.70)
	a.sky_horizon_color = Color(0.80, 0.86, 0.93)
	a.ground_color = Color(0.84, 0.89, 0.94)
	a.snowfall = 0.35
	return a


func _act_summit_ridge() -> ActDefinition:
	var a := ActDefinition.new()
	a.id = &"summit_ridge"
	a.display_name = "Summit Ridge"
	a.subtitle = "Exposed, thin air, severe"
	a.terrain = &"ridge"
	a.terrain_label = "Exposed ridge"
	a.cost_scale = 1.4
	a.hazard_add = 10
	a.points_scale = 1.75
	a.completion_points = 180
	a.test_start_grip = 82  # balance pass 21 Dec 2026 (was 65)
	a.test_start_stamina = 82
	a.target_factor = 2.5
	a.slip_grip = 18
	a.weathers = [
		_weather("high_winds", "High Winds", "Gusts tear at the ridge: hazards hit much harder.", 6),
		_weather("whiteout", "Whiteout", "You can barely see: moves cost more Stamina and hazards hit harder.", 3, 2),
		_weather("blue_sky", "Blue Sky", "A rare calm day on the ridge.", 1),
	]
	a.name_adjectives = PackedStringArray(["Knife", "Windswept", "Cloud", "Corniced", "Last", "Thin", "Storm", "Frost"])
	a.name_features = PackedStringArray(["Ridge", "Step", "Traverse", "Spine", "Notch", "Crest", "Tower"])
	a.crux_name = "The Summit"
	a.crux_description = "The final push along the ridge to the top of Old Tally, where the summit register waits. Complete it to win the expedition."
	a.crux_rules = _crux_rules(["thin_air","final_pitch"])
	a.rock_color = Color("8a8790")
	a.rock_dark_color = Color("4a4650")
	a.cover_color = Color("e9edf1")
	a.sky_top_color = Color(0.22, 0.33, 0.58)
	a.sky_horizon_color = Color(0.70, 0.76, 0.86)
	a.ground_color = Color(0.90, 0.92, 0.95)
	a.snowfall = 0.7
	return a


## The major challenge's rules (resources/expedition/crux_rules), made by hand.
func _crux_rules(ids: Array) -> Array[CruxRule]:
	var out: Array[CruxRule] = []
	for id in ids:
		out.append(load("res://resources/expedition/crux_rules/%s.tres" % id))
	return out
