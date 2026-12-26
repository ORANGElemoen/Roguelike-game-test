class_name PitchRunSim
extends RefCounted
## A whole run played by a PitchBot, without the map screens, for balance
## studies: three acts of pitches, a camp, a trader and storm pitches in
## each act, then the act's crux. Mirrors the run's real rules (rewards,
## gear, healing) closely enough to compare builds and grades.

## Plain pitch heights by row in Act I (doubling each act). Set so a
## plain pitch takes 4 to 5 turns (documentation/BALANCE_V0_3.md, step 14;
## they were 38 to 58 m and 3 turns, step 5).
const ACT_HEIGHTS := [53, 57, 63, 70, 76, 81]
## The crux is CRUX_FACTOR times this in Act I (doubling each act).
const CRUX_BASE := 46.0
const ACT_FACTOR := 2.0
const CRUX_FACTOR := 2.08
const STORM_HEIGHT := 1.2
## How much taller a storm pitch is (a balance knob, --set=storm=...).
static var storm_height: float = STORM_HEIGHT
## Scales plain and storm pitch heights, not cruxes (a balance knob, --set=height=...).
static var height_scale: float = 1.0
## Scales crux heights (a balance knob, --set=crux=...).
static var crux_scale: float = 1.0

var bot: PitchBot
var focus: StringName = &""
var seed: int = 1
var grade: int = 0
var deck: Array[String] = []
var gear: Array[StringName] = []
var grip: int = 60
var max_grip: int = 60
var supplies: int = 0
var topped: int = 0
var tally: float = 0.0
var fingertips_ready: bool = true
var act_reached: int = 0
var won: bool = false
var turns: Array[int] = []
var metres_per_turn := [[], [], []]
var rng := RandomNumberGenerator.new()
## One row per pitch climbed: act, turns, damage, hits, blocked, pace, topped.
var pitch_log: Array[Dictionary] = []


func _init(p_style: PitchBot.Style, p_seed: int, p_focus: StringName = &"", p_grade: int = 0) -> void:
	seed = p_seed
	focus = p_focus
	grade = p_grade
	bot = PitchBot.new(p_style, p_seed)
	rng.seed = hash([p_seed, "run"])
	deck = PitchCardLibrary.starter_deck(focus)


static func pitch_height(act: int, row: int, storm: bool = false) -> float:
	var h := float(ACT_HEIGHTS[clampi(row, 0, ACT_HEIGHTS.size() - 1)]) * pow(ACT_FACTOR, act) * height_scale
	return h * (storm_height if storm else 1.0)


static func crux_height(act: int) -> float:
	return CRUX_BASE * pow(ACT_FACTOR, act) * CRUX_FACTOR * crux_scale


func _climb(p: PitchDefinition, act: int) -> bool:
	var r := PitchRunner.new()
	r.setup(p, deck, gear, grip, max_grip, fingertips_ready, topped)
	r.start()
	var row := {"act": act, "crux": p.is_crux, "dmg": 0, "hits": 0, "blocked": 0, "pace": 0, "grip_in": grip}
	while not r.is_over():
		var h0 := r.height
		var t := bot.play_turn(r)
		metres_per_turn[act].append(r.height - h0)
		row.dmg += int(t.get("damage", 0))
		row.blocked += int(t.get("blocked", 0))
		row.hits += int((t.get("intent", {}) as Dictionary).get("damage", 0))
		row.pace = maxi(row.pace, r.pace)
	row.turns = r.turn
	row.topped = r.topped
	pitch_log.append(row)
	grip = r.grip
	if r.fingertips_used:
		fingertips_ready = false
	tally += r.height
	if r.fell:
		return false
	turns.append(r.turn)
	topped += 1
	supplies += r.result().supplies()
	return true


func run() -> bool:
	for act in 3:
		act_reached = act
		for row in ACT_HEIGHTS.size():
			var storm := row in [2, 4] and bot.style == PitchBot.Style.SKILLED and grip > max_grip * 0.6
			var p := PitchDefinition.make(pitch_height(act, row, storm), act, hash([seed, act, row]), false, storm)
			p.grade_dmg = 1.0 + 0.06 * grade
			if not _climb(p, act):
				return false
			_reward(20 if storm else 0)
			if storm:
				_gear_pick()
			if row == 1:
				_camp()
			if row == 3:
				_trader()
		_camp()
		var c := PitchDefinition.make(crux_height(act), act, hash([seed, act, "crux"]), true)
		c.grade_dmg = 1.0 + 0.06 * grade
		if not _climb(c, act):
			return false
		_gear_pick()
		_reward(30)
		grip = mini(max_grip, grip + 10)
	act_reached = 3
	won = true
	return true


func _camp() -> void:
	if grip < max_grip * 0.7:
		grip = mini(max_grip, grip + int(max_grip * 0.3))
	else:
		_upgrade_one()


func _upgrade_one() -> void:
	for i in deck.size():
		var k := deck[i]
		if not k.ends_with("+") and PitchCardLibrary.rows()[StringName(k)].rarity != &"basic":
			deck[i] = k + "+"
			return
	for i in deck.size():
		if not deck[i].ends_with("+"):
			deck[i] = deck[i] + "+"
			return


func _trader() -> void:
	if bot.style == PitchBot.Style.RANDOM:
		return
	if supplies >= 100 and gear.size() < PitchGear.RACK_SIZE:
		supplies -= 100
		_gear_pick()
	elif supplies >= 50 and bot.style == PitchBot.Style.SKILLED:
		supplies -= 50
		for bad in ["chalk_up", "reach", "pull_up"]:
			if bad in deck and (bad != "chalk_up" or focus in [&"hum", &"haul", &"edge"]):
				deck.erase(bad)
				return


func _offer(rare_bias: int) -> Array[StringName]:
	var pool := PitchCardLibrary.reward_pool()
	var w := {&"common": 60, &"uncommon": 30, &"rare": 10 + rare_bias}
	var out: Array[StringName] = []
	var guard := 0
	while out.size() < 3 and guard < 100:
		guard += 1
		var total := 0
		for id in pool:
			total += w[PitchCardLibrary.rows()[id].rarity]
		var roll := rng.randi_range(0, total - 1)
		for id in pool:
			roll -= w[PitchCardLibrary.rows()[id].rarity]
			if roll < 0:
				if id not in out:
					out.append(id)
				break
	return out


func _reward(rare_bias: int) -> void:
	var offer := _offer(rare_bias)
	if offer.is_empty():
		return
	match bot.style:
		PitchBot.Style.RANDOM:
			if rng.randf() < 0.8:
				deck.append(String(offer[rng.randi() % offer.size()]))
		PitchBot.Style.NOVICE:
			var best: StringName = offer[0]
			for id in offer:
				var fx: Dictionary = PitchCardLibrary.rows()[id].fx
				if float(fx.get("m", 0)) > float(PitchCardLibrary.rows()[best].fx.get("m", 0)):
					best = id
			deck.append(String(best))
		_:
			var best: StringName = &""
			var best_v := -99
			for id in offer:
				var row: Dictionary = PitchCardLibrary.rows()[id]
				var v: int = {&"common": 1, &"uncommon": 2, &"rare": 3}[row.rarity]
				if focus != &"" and row.build == focus:
					v += 4
				elif focus != &"" and row.build != &"any":
					v -= 2
				if v > best_v:
					best_v = v
					best = id
			if best_v >= 2 or deck.size() < 14:
				deck.append(String(best))


func _gear_pick() -> void:
	if gear.size() >= PitchGear.RACK_SIZE:
		return
	var ids: Array = PitchGear.all().keys().filter(func(g) -> bool: return g not in gear)
	var offer: Array = []
	for i in 3:
		if ids.is_empty():
			break
		offer.append(ids.pop_at(rng.randi() % ids.size()))
	if offer.is_empty():
		return
	var pick: StringName = offer[0]
	if bot.style == PitchBot.Style.SKILLED:
		var pref := {&"tally_stick": 5, &"ice_axe": 4, &"chalk_bag": 4, &"prusik_knot": 4 if focus == &"hum" else 2, &"belay_plate": 4 if focus == &"grip" else 1, &"nanas_rope": 4 if focus == &"edge" else 1, &"summit_flag": 0}
		for g in offer:
			if int(pref.get(g, 2)) > int(pref.get(pick, 2)):
				pick = g
	# Multipliers after adds: the bot keeps the rack in the usual best order.
	gear.append(pick)
	gear.sort_custom(func(a, b) -> bool: return int(PitchGear.get_gear(a).is_multiplier()) < int(PitchGear.get_gear(b).is_multiplier()))
