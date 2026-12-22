extends "res://tests/test_case.gd"
## Painted art (assets/ui/art): every card has its painting, the panel
## pictures load, and a hazard without a painting falls back to code art.

const CARD_DIRS := ["res://resources/cards", "res://resources/cards/active", "res://resources/cards/equipment"]


func test_every_card_has_a_painting() -> void:
	var missing: PackedStringArray = []
	var count := 0
	for d in CARD_DIRS:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".tres"):
				count += 1
				if CardArt.painted(StringName(f.get_basename())) == null:
					missing.append(f.get_basename())
	assert_true(count >= 35, "found the card files (%d)" % count)
	assert_eq(", ".join(missing), "", "cards with no painting in assets/ui/art")


func test_panel_pictures_load() -> void:
	for id in [&"map_climb", &"map_rest", &"map_supply", &"map_trader", &"map_summit", &"end_summit", &"end_fall", &"trader_stall"]:
		assert_true(CardArt.painted(id) != null, "painting for %s" % id)


func test_hazards_share_paintings_through_aliases() -> void:
	assert_eq(CardArt.painted(&"hazard_rockfall"), CardArt.painted(&"hazard_loose_rock"))
	assert_true(CardArt.painted(&"hazard_loose_rock") != null)


func test_pick_falls_back_when_there_is_no_painting() -> void:
	assert_eq(CardArt.pick(&"hazard_no_such_hazard", &"hazard"), &"hazard")
	assert_eq(CardArt.pick(&"map_rest", &"rest"), &"map_rest")
	assert_eq(CardArt.pick(&"", &"hazard"), &"hazard")
