class_name RunSetup
extends RefCounted
## Makes a new expedition from the run setup's picks: the mountain from the
## seed, the grade's rules on the config (DifficultyGrades), and the
## starting kit's deck (Unlocks.KITS). Grade 0 with the starter kit is
## exactly ExpeditionState.create(config, seed).


static func make(base: ExpeditionConfig, seed: int, grade: int = 0, kit: StringName = Unlocks.STARTER_KIT) -> ExpeditionState:
	grade = DifficultyGrades.clamp_grade(grade)
	if not Unlocks.KITS.has(kit):
		kit = Unlocks.STARTER_KIT
	var deck := PlayerDeck.from_preset(Unlocks.kit_preset(kit))
	var e := ExpeditionState.create(DifficultyGrades.apply(base, grade), seed, deck)
	e.grade = grade
	e.kit = kit
	e.base_config = base
	return e
