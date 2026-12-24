extends "res://tests/test_case.gd"
## Painted art (assets/ui/cards, hazards, panels): every original card has
## its painting, the panel pictures load, hazards share paintings through
## aliases, and a missing picture falls back to code art.

const CARD_DIRS := ["res://resources/cards", "res://resources/cards/active", "res://resources/cards/equipment"]
## Cards added in batch 3 (22 Dec 2026): their pictures arrive separately.
const NEW_CARDS := ["mirror_move", "ice_in_the_veins", "pitch_by_pitch", "grit", "patient_line", "climbing_helmet", "down_mittens",
	"insulated_boots", "locking_carabiner", "dig_deep", "send_it", "warm_hands", "pace_yourself",
	# Batch 4, the four builds (24 Dec 2026): prompts in NEW_CARD_ART_PROMPTS.md.
	"iron_grip", "white_knuckles", "death_grip", "shake_out", "long_haul", "second_lungs", "grind",
	"big_push", "ride_it_out", "hanging_on", "let_go"]


func test_every_original_card_has_a_painting() -> void:
	var missing: PackedStringArray = []
	var count := 0
	for d in CARD_DIRS:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".tres"):
				var id := f.get_basename()
				count += 1
				if id not in NEW_CARDS and CardArt.image_for(StringName(id)) == null:
					missing.append(id)
	assert_true(count >= 35, "found the card files (%d)" % count)
	assert_eq(", ".join(missing), "", "cards with no painting in assets/ui/cards")


func test_hazard_reader_card_is_not_mistaken_for_a_hazard() -> void:
	assert_true(CardArt.image_for(&"hazard_reader") != null)


func test_panel_pictures_load() -> void:
	for id in [&"map_climb", &"map_rest", &"map_supply", &"map_trader", &"map_summit", &"end_summit", &"end_fall", &"trader_stall"]:
		assert_true(CardArt.image_for(id) != null, "painting for %s" % id)


func test_every_hazard_shows_its_own_painting() -> void:
	# The five hazards that once borrowed a painting (rockfall, wet slab,
	# brittle ice, cornice, gusting wind) each load their own file now.
	for h in ["rockfall", "wet_slab", "brittle_ice", "cornice", "gusting_wind", "loose_rock", "crumbling_ledge", "falling_ice", "storm_squall"]:
		var t := CardArt.image_for(StringName("hazard_" + h))
		assert_true(t != null, "painting for %s" % h)
		if t != null:
			assert_eq(t.resource_path.get_file().get_basename(), h, "hazard_%s uses its own file" % h)


func test_pick_falls_back_when_there_is_no_painting() -> void:
	assert_eq(CardArt.pick(&"hazard_no_such_hazard", &"hazard"), &"hazard")
	assert_eq(CardArt.pick(&"map_rest", &"rest"), &"map_rest")
	assert_eq(CardArt.pick(&"", &"hazard"), &"hazard")


func test_whats_ahead_picture_follows_the_act() -> void:
	# Act I keeps the canyon climb painting.
	assert_eq(CardArt.act_art(&"map_climb", 0), &"map_climb")
	# Acts II and III show their own act: a painting saved as
	# panels/map_climb_act2 / _act3, else that act's backdrop.
	assert_eq(CardArt.act_art(&"map_climb", 1), &"map_climb_act2")
	assert_eq(CardArt.act_art(&"map_climb", 2), &"map_climb_act3")
	assert_true(CardArt.image_for(&"map_climb_act2") == ScreenArt.act_backdrop(1) or ArtSlots.texture("panels", ["map_climb_act2"]) != null, "glacier picture in Act II")
	assert_true(CardArt.image_for(&"map_climb_act3") != CardArt.image_for(&"map_climb"), "not the canyon in Act III")
	# A rest with no painting of its own for the act keeps the plain rest picture.
	if ArtSlots.texture("panels", ["map_rest_act2"]) == null:
		assert_eq(CardArt.act_art(&"map_rest", 1), &"map_rest")
	var panel := HazardPanel.new()
	panel.act_index = 1
	assert_eq(panel.act_index, 1)
	panel.free()
