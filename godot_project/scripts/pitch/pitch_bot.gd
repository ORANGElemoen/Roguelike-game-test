class_name PitchBot
extends RefCounted
## Players for tests, the smoke run and balance studies.
##   SKILLED  tries every set of cards it can afford, in a sensible order,
##            and keeps the one that climbs most for the Grip it costs
##   NOVICE   plays its moves biggest first, blocks only with what's left
##   RANDOM   plays affordable cards at random
##   CAREFUL  a new player who reads the End turn warning: plays moves
##            biggest first, but plays Brace first while the warning says
##            they'd fall or lose more than a third of their Grip

enum Style { SKILLED, NOVICE, RANDOM, CAREFUL }

var style: Style = Style.SKILLED
var rng := RandomNumberGenerator.new()
## Close decisions seen (top two plans within 3 points of value) and all.
var close_decisions: int = 0
var decisions: int = 0
## Route hints a CAREFUL player follows on worried turns (the dashboard's
## --set=hints=N; -1 = every worried turn, 0 = never).
static var hint_budget: int = 0
var hints_left: int = -99


func _init(p_style: Style = Style.SKILLED, seed: int = 1) -> void:
	style = p_style
	rng.seed = seed


## Plays one whole turn on the runner (cards, then End turn).
func play_turn(r: PitchRunner) -> Dictionary:
	if r.is_over():
		return {}
	match style:
		Style.RANDOM:
			_play_random(r)
		Style.NOVICE:
			_play_novice(r)
		Style.CAREFUL:
			_play_careful(r)
		_:
			_play_skilled(r)
	if r.is_over():
		return {}
	return r.end_turn()


func play_pitch(r: PitchRunner) -> PitchResult:
	if r.turn == 0:
		r.start()
	while not r.is_over():
		play_turn(r)
	return r.result()


func _play_random(r: PitchRunner) -> void:
	var guard := 0
	while guard < 20:
		guard += 1
		var options: Array[int] = []
		for i in r.hand.size():
			if r.can_play(i):
				options.append(i)
		if options.is_empty() or rng.randf() < 0.1:
			return
		r.play(options[rng.randi() % options.size()])
		if r.is_over():
			return


func _play_novice(r: PitchRunner) -> void:
	var guard := 0
	while guard < 20:
		guard += 1
		var best := -1
		var best_key := -INF
		for i in r.hand.size():
			if not r.can_play(i):
				continue
			var c := r.hand[i]
			var k := float(c.fx.get("m", 0)) + float(c.fx.get("m_per_move", 0)) * 2.0
			if c.kind != PitchCard.Kind.MOVE:
				k = -1.0
			if k > best_key:
				best_key = k
				best = i
		if best < 0:
			return
		r.play(best)
		if r.is_over():
			return


func _play_careful(r: PitchRunner) -> void:
	var guard := 0
	while guard < 20 and not r.is_over():
		guard += 1
		var out := r.end_turn_outlook()
		var worried: bool = out.state in ["fall", "fingertips"] or int(out.damage) * 3 > r.grip
		if hints_left == -99:
			hints_left = hint_budget
		if worried and hints_left != 0:
			hints_left -= 1
			_play_skilled(r)
			return
		var best := -1
		var best_key := -INF
		for i in r.hand.size():
			if not r.can_play(i):
				continue
			var c := r.hand[i]
			var brace := float(c.fx.get("brace", 0)) + float(c.fx.get("brace_missing", 0)) * 10.0
			var k := float(c.fx.get("m", 0)) + float(c.fx.get("m_per_move", 0)) * 2.0
			if c.kind != PitchCard.Kind.MOVE:
				k = -1.0
			if worried and brace > 0.0:
				k = 100.0 + brace
			if k > best_key:
				best_key = k
				best = i
		if best < 0:
			return
		r.play(best)


func _play_skilled(r: PitchRunner) -> void:
	var guard := 0
	while guard < 6 and not r.is_over():
		guard += 1
		var plan := best_plan(r)
		if plan.is_empty():
			return
		# Play the plan; if a draw brings new cards, plan again with them.
		var drew := false
		for key in plan:
			var i := _index_of(r, key)
			if i < 0 or not r.can_play(i):
				continue
			var rec := r.play(i)
			if r.is_over():
				return
			if not (rec.get("drawn", []) as Array).is_empty():
				drew = true
				break
		if not drew:
			return


func _index_of(r: PitchRunner, key: String) -> int:
	for i in r.hand.size():
		if r.hand[i].key() == key:
			return i
	return -1


## The best set of hand cards (as keys, in play order) by value.
func best_plan(r: PitchRunner) -> Array[String]:
	var idx: Array[int] = []
	for i in r.hand.size():
		if r.hand[i].is_playable_kind():
			idx.append(i)
	var seen := {}
	var scored: Array = []
	var n := idx.size()
	for mask in range(1, 1 << n):
		var cards: Array[PitchCard] = []
		var cost := 0
		var gain := 0
		for b in n:
			if mask & (1 << b):
				var c: PitchCard = r.hand[idx[b]]
				cards.append(c)
				cost += c.cost
				gain += int(c.fx.get("stamina", 0))
		if cost - gain > r.stamina:
			continue
		var keys: Array[String] = []
		for c in cards:
			keys.append(c.key())
		keys.sort()
		var sig := ",".join(keys)
		if seen.has(sig):
			continue
		seen[sig] = true
		cards.sort_custom(_order)
		var order: Array[String] = []
		for c in cards:
			order.append(c.key())
		var v := evaluate(r, order)
		if v > -INF:
			scored.append([v, order])
	scored.append([evaluate(r, []), [] as Array[String]])
	scored.sort_custom(func(a, b) -> bool: return a[0] > b[0])
	decisions += 1
	if scored.size() > 1 and scored[0][0] - scored[1][0] < 3.0:
		close_decisions += 1
	var best: Array[String] = []
	best.assign(scored[0][1])
	return best


## Powers and skills first (they set up the moves), then moves with the
## biggest last so Flow multiplies them most; Brace per move played comes last.
static func _order(a: PitchCard, b: PitchCard) -> bool:
	var ka := _order_key(a)
	var kb := _order_key(b)
	return ka < kb


static func _order_key(c: PitchCard) -> float:
	if c.kind == PitchCard.Kind.POWER:
		return 0.0
	if c.kind == PitchCard.Kind.SKILL:
		# Brace that grows with the moves played goes after them; doubling
		# Brace goes after the other Brace.
		if c.fx.has("brace_per_move"):
			return 100.0
		if c.fx.has("brace_mult"):
			return 1.5
		return 1.0 if not c.fx.has("draw") else 0.5
	return 10.0 + float(c.fx.get("m", 0)) + float(c.fx.get("m_per_move", 0)) * 3.0 + float(c.fx.get("m_from_brace", 0)) * 8.0


func evaluate(r: PitchRunner, order: Array[String]) -> float:
	var f := r.fork()
	var g0 := r.grip
	var p0 := r.pace
	var pw0 := r.powers.size()
	for key in order:
		var i := _index_of(f, key)
		if i < 0 or not f.can_play(i):
			return -INF
		f.play(i)
	var prog := (f.height - r.height) / r.pitch.height
	var top := f.topped
	var grip_end := f.grip
	if not top:
		var pe := f.preview_end_turn()
		if pe.falls:
			return -1000.0
		grip_end -= int(pe.damage)
	var v := prog * 60.0 + (40.0 if top else 0.0) - float(g0 - grip_end) * 1.6
	v += float(f.pace - p0) * 2.5 + float(f.powers.size() - pw0) * 6.0
	# A power that adds Pace every turn pays from next turn on: count about
	# two more turns of it, so the planner sees what it is worth.
	for k in range(pw0, f.powers.size()):
		v += float(f.powers[k].fx.get("pace_per_turn", 0)) * 2.5 * 2.0
	if f._power_has("keep_brace") or f._gear_fx_any("keep_brace"):
		v += maxf(0.0, f.brace - int(f.intent().damage)) * 0.4
	return v
