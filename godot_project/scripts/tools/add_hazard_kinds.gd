extends SceneTree
## Adds the hazards of the new kinds (Draining, Rattling, Numbing; 22 Dec
## 2026) to resources/expedition/expedition_config.tres as beat pieces:
##
##   godot --headless --script res://scripts/tools/add_hazard_kinds.gd
##
## Safe to run again: a piece whose beat id is already in the config is
## left alone, so it never undoes Inspector edits. Numbers are prototype
## placeholders for balancing (see "Hazard kinds" in DESIGN_DECISIONS.md).

const CONFIG := "res://resources/expedition/expedition_config.tres"
const HK := BeatDefinition.HazardKind


static func pieces() -> Array[BeatPiece]:
	var out: Array[BeatPiece] = []
	# Act I: Lower Slopes (rock)
	out.append(_piece(_hazard("baking_wall", "Baking Wall", "South-facing rock in the full sun. The heat cooks the strength out of you.", "Midday Heat", HK.DRAINING, 20, 10, 5, 15), "rock"))
	out.append(_piece(_hazard("rope_drag", "Rope Drag", "The rope snags in a crack and yanks you off balance.", "Snagged Rope", HK.RATTLING, 16, 9, 5, 15), "rock"))
	# Act II: The Glacier (ice)
	out.append(_piece(_hazard("verglas_slab", "Verglas Slab", "A thin glaze of ice over the rock. Your hands freeze on it.", "Verglas", HK.NUMBING, 18, 11, 5, 15), "ice"))
	out.append(_piece(_hazard("spindrift_gully", "Spindrift Gully", "Powder snow pours down the gully and knocks you off your rhythm.", "Spindrift", HK.RATTLING, 18, 12, 4, 20), "ice"))
	# Act III: Summit Ridge (ridge)
	out.append(_piece(_hazard("breathless_step", "Breathless Step", "So high the air runs out. Every step takes twice the effort.", "Altitude", HK.DRAINING, 18, 12, 5, 20), "ridge"))
	out.append(_piece(_hazard("rime_holds", "Rime-Coated Holds", "Feathers of rime ice on every hold. Grab them and your fingers go numb.", "Rime Ice", HK.NUMBING, 16, 12, 5, 20), "ridge"))
	return out


func _init() -> void:
	var cfg: ExpeditionConfig = load(CONFIG)
	var have := {}
	for p in cfg.pieces:
		if p != null and p.beat != null:
			have[p.beat.id] = true
	var added := 0
	var list: Array[BeatPiece] = cfg.pieces.duplicate()
	for p in pieces():
		if have.has(p.beat.id):
			continue
		list.append(p)
		added += 1
	cfg.pieces = list
	var err := OK
	if added > 0:
		err = ResourceSaver.save(cfg, CONFIG)
	print("added %d hazard pieces: %s" % [added, error_string(err)])
	quit(0 if err == OK else 1)


## Same shape as build_expedition_content.gd's _hazard(): Grip costs at two
## thirds, 5 Momentum.
static func _hazard(id: String, name: String, desc: String, hazard: String, kind: int, severity: int, stamina: int, grip: int, points: int) -> BeatDefinition:
	var b := BeatDefinition.new()
	b.id = StringName(id)
	b.display_name = name
	b.description = desc
	b.stamina_cost = stamina
	b.grip_cost = maxi(1, roundi(grip * 0.65))
	b.momentum_gain = 5
	b.base_points = points
	b.hazard_name = hazard
	b.hazard_severity = severity
	b.hazard_kind = kind
	return b


static func _piece(beat: BeatDefinition, terrain: String, weight := 1.0) -> BeatPiece:
	var p := BeatPiece.new()
	p.beat = beat
	p.roles = BeatPiece.Role.HAZARD
	p.terrain = StringName(terrain)
	p.weight = weight
	return p
