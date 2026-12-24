class_name DifficultyGrades
extends RefCounted
## Grades: harder ways to climb the same mountains, opened one at a time by
## reaching the summit (like Slay the Spire's Ascension). Grade 0 is the
## game as it is. Each grade keeps every rule of the grades below it and
## adds one more (see documentation/PROGRESSION.md).
##
## A grade only changes numbers in a copy of the ExpeditionConfig (apply),
## so the map generator, the sections' test climbs, the points targets and
## the camps all follow it with no other code. The seed still makes the
## mountain; the grade makes it harsher.
##
## Reaching the summit at grade N with a starting kit opens grade N + 1 for
## that kit (Stage 8: each kit climbs its own ladder; PlayerProfile).

## The highest grade.
const MAX := 8

## One rule per grade, from grade 1 up: [name, what it changes].
## The numbers in the text come from rule_text(), so they stay true when
## the config is tuned.
const NAMES := [
	"Standard",
	"Thin air",
	"Cold hands",
	"Short trails",
	"Hard slips",
	"Cold camps",
	"Scarce caches",
	"Storm season",
	"Heavy packs",
]

## Grade 1: points targets ×1.1.
const TARGET_SCALE := 1.1
## Grade 2: start (and top out) with this much less Grip.
const GRIP_LOSS := 10
## Grade 3: the walk between route points restores this share of its Stamina.
## Balance pass, 24 Dec 2026 (after Stage 4): grades 3 to 6 were softened
## (trail 0.5, slips x1.5, camps 0.67, caches 0.5 before) so each grade is a
## step, not a cliff: a skilled bot summits about 62/54/52/46/36/25/22/19/12%
## at grades 0 to 8.
const TRAIL_SCALE := 0.65
## Grade 4: a missed target's slip costs this much more Grip.
const SLIP_SCALE := 1.1
## Grade 5: rest camps restore this share.
const CAMP_SCALE := 0.6
## Grade 6: supply caches give this share.
const CACHE_SCALE := 0.35
## Grade 7: every hazard hits for this much more Grip.
const HAZARD_ADD := 4
## Grade 7: the test climb's starting Grip goes up by this (see apply()).
const STORM_TEST_GRIP := 15
## Grade 8: every movement's Stamina and Grip costs ×1.1.
const COST_SCALE := 1.1
## Grade 8: the Old Buttress's test climb gets no extra Grip and Stamina
## (ActDefinition.crux_test_bonus), so the generator builds a gentler
## Buttress. With the full bonus it ended about one careful run in five, more
## than the Summit did per attempt; with this the Summit stays the hardest
## climb (Orange, full playtest, 23 Dec 2026).
const BUTTRESS_TEST_BONUS := 0


static func clamp_grade(grade: int) -> int:
	return clampi(grade, 0, MAX)


## "Grade 3 · Short trails" ("Grade 0 · Standard").
static func label(grade: int) -> String:
	grade = clamp_grade(grade)
	return "Grade %d · %s" % [grade, NAMES[grade]]


## What grade [param grade]'s own rule changes, in plain words, with the
## numbers from [param base] (the untouched config).
static func rule_text(grade: int, base: ExpeditionConfig) -> String:
	match grade:
		0:
			return "The mountain as it is."
		1:
			return "Points targets are %d%% higher." % roundi((TARGET_SCALE - 1.0) * 100.0)
		2:
			return "You start with %d Grip, not %d." % [base.start_grip - GRIP_LOSS, base.start_grip]
		3:
			return "Walks between route points restore %d Stamina, not %d." % [roundi(base.trail_stamina * TRAIL_SCALE), base.trail_stamina]
		4:
			return "Missing a points target costs %d%% more Grip." % roundi((SLIP_SCALE - 1.0) * 100.0)
		5:
			return "Rest camps restore %d Grip and %d Stamina, not %d and %d." % [roundi(base.rest_camp_grip * CAMP_SCALE), roundi(base.rest_camp_stamina * CAMP_SCALE), base.rest_camp_grip, base.rest_camp_stamina]
		6:
			return "Supply caches give %d Supplies, %d Grip and %d Stamina, not %d, %d and %d." % [roundi(base.supply_cache_supplies * CACHE_SCALE), roundi(base.supply_cache_grip * CACHE_SCALE), roundi(base.supply_cache_stamina * CACHE_SCALE), base.supply_cache_supplies, base.supply_cache_grip, base.supply_cache_stamina]
		7:
			return "Every hazard hits for %d more Grip." % HAZARD_ADD
		8:
			return "Every move costs %d%% more Stamina and Grip." % roundi((COST_SCALE - 1.0) * 100.0)
	return ""


## Every rule in force at [param grade], lowest first (empty at grade 0).
static func rules_at(grade: int, base: ExpeditionConfig) -> PackedStringArray:
	var out: PackedStringArray = []
	for g in range(1, clamp_grade(grade) + 1):
		out.append("%s: %s" % [NAMES[g], rule_text(g, base)])
	return out


## A copy of [param base] with every rule up to [param grade]. Grade 0
## returns [param base] itself, so a normal run is exactly as before.
## The acts are copied too; patterns and pieces are shared (unchanged).
static func apply(base: ExpeditionConfig, grade: int) -> ExpeditionConfig:
	grade = clamp_grade(grade)
	if grade == 0 or base == null:
		return base
	var c: ExpeditionConfig = base.duplicate()
	var acts: Array[ActDefinition] = []
	for a in base.acts:
		acts.append(a.duplicate() if a != null else null)
	c.acts = acts
	for act in c.acts:
		if act == null:
			continue
		if grade >= 1:
			act.target_factor *= TARGET_SCALE
		if grade >= 4:
			act.slip_grip = roundi(act.slip_grip * SLIP_SCALE)
		if grade >= 7:
			act.hazard_add += HAZARD_ADD
			# Each section's test climb (no cards, no choices) must survive
			# from this much Grip; without more of it the generator would
			# rebuild the stormy sections into gentler ones and undo the rule.
			act.test_start_grip += STORM_TEST_GRIP
		if grade >= 8:
			act.cost_scale *= COST_SCALE
			if act == c.acts[0]:
				act.crux_test_bonus = BUTTRESS_TEST_BONUS
	if grade >= 2:
		c.start_grip = base.start_grip - GRIP_LOSS
	if grade >= 3:
		c.trail_stamina = roundi(base.trail_stamina * TRAIL_SCALE)
	if grade >= 5:
		c.rest_camp_grip = roundi(base.rest_camp_grip * CAMP_SCALE)
		c.rest_camp_stamina = roundi(base.rest_camp_stamina * CAMP_SCALE)
	if grade >= 6:
		c.supply_cache_supplies = roundi(base.supply_cache_supplies * CACHE_SCALE)
		c.supply_cache_grip = roundi(base.supply_cache_grip * CACHE_SCALE)
		c.supply_cache_stamina = roundi(base.supply_cache_stamina * CACHE_SCALE)
	return c
