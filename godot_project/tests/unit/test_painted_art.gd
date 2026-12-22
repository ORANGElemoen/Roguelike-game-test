extends "res://tests/test_case.gd"
## Painted art (assets/ui/cards, hazards, panels): every original card has
## its painting, the panel pictures load, hazards share paintings through
## aliases, and a missing picture falls back to code art.

const CARD_DIRS := ["res://resources/cards", "res://resources/cards/active", "res://resources/cards/equipment"]
## Cards added in batch 3 (22 Dec 2026): their pictures arrive separately.
const NEW_CARDS := ["mirror_move", "ice_in_the_veins", "pitch_by_pitch", "grit", "patient_line", "climbing_helmet", "down_mittens",
	"insulated_boots", "locking_carabiner", "dig_deep", "send_it", "warm_hands", "pace_yourself"]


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


func test_hazards_share_paintings_through_aliases() -> void:
	assert_true(CardArt.image_for(&"hazard_loose_rock") != null)
	assert_eq(CardArt.image_for(&"hazard_rockfall"), CardArt.image_for(&"hazard_loose_rock"))
	assert_eq(CardArt.image_for(&"hazard_wet_slab"), CardArt.image_for(&"hazard_crumbling_ledge"))


func test_pick_falls_back_when_there_is_no_painting() -> void:
	assert_eq(CardArt.pick(&"hazard_no_such_hazard", &"hazard"), &"hazard")
	assert_eq(CardArt.pick(&"map_rest", &"rest"), &"map_rest")
	assert_eq(CardArt.pick(&"", &"hazard"), &"hazard")
