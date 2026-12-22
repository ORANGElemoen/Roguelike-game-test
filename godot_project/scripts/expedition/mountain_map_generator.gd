class_name MountainMapGenerator
extends RefCounted
## Generates the mountain map for one expedition (decisions 36, 38, 39).
##
## Per act: [code]paths[/code] trails start on random columns of row 0 and climb
## one row at a time, each step moving at most one column left or right and
## never crossing a trail already drawn (so routes branch and rejoin like a
## real face). Points shared by trails merge. Every top-row point leads to
## the act's major challenge (crux), and a crux leads to every first-row
## point of the next act. Then kinds are assigned with a few rules, set
## pieces are placed, and every climb gets its generated section.
##
## Same config + same seed = the same mountain.


static func generate(config: ExpeditionConfig, seed: int) -> MountainMap:
	var map := MountainMap.new()
	map.seed = seed
	map.config = config
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var prev_crux := -1
	for a in config.acts.size():
		var act: ActDefinition = config.acts[a]
		if act.weathers.is_empty():
			map.weathers.append(WeatherDefinition.new())
		else:
			map.weathers.append(act.weathers[rng.randi() % act.weathers.size()])
		_draw_paths(map, a, act, rng)
		var crux := _add_node(map, a, act.rows, act.lanes / 2, 0.5)
		crux.kind = MapNode.Kind.CRUX
		map.crux_ids.append(crux.id)
		for n in map.row_nodes(a, act.rows - 1):
			_link(map, n.id, crux.id)
		if prev_crux >= 0:
			for n in map.row_nodes(a, 0):
				_link(map, prev_crux, n.id)
		prev_crux = crux.id
		_assign_kinds(map, a, act, rng)
		_ensure_trader(map, a, act, rng)
		_place_set_pieces(map, a, act, rng)
	_assign_events(map, seed)

	var gen := EncounterGenerator.new(config)
	var used_names := {}
	for n in map.nodes:
		if n.is_climb() and n.route == null:
			n.seed = hash([seed, n.id])
			n.route = gen.generate(n.act, n.row, n.kind, map.weathers[n.act], n.seed, used_names)
		elif n.route != null:
			used_names[n.route.display_name] = true
		if n.is_climb() and n.route != null:
			n.target_points = gen.target_for(n.route)
			n.target_points = roundi(n.target_points * config.acts[n.act].target_factor / 10.0) * 10
			n.slip_grip = config.acts[n.act].slip_grip
			if n.kind == MapNode.Kind.CRUX:
				n.slip_grip = roundi(n.slip_grip * 1.5)
	return map


static func _draw_paths(map: MountainMap, a: int, act: ActDefinition, rng: RandomNumberGenerator) -> void:
	var grid := {}  # Vector2i(row, lane) -> MapNode
	var edges: Array = []  # [row, from_lane, to_lane]
	var first_lane := -1
	for p in act.paths:
		var lane := rng.randi_range(0, act.lanes - 1)
		if p == 1:
			while lane == first_lane:  # at least two different starts
				lane = rng.randi_range(0, act.lanes - 1)
		if p == 0:
			first_lane = lane
		for r in act.rows:
			var here := _node_at(map, grid, a, r, lane, act, rng)
			if r == act.rows - 1:
				break
			var options: Array[int] = []
			for d in [-1, 0, 1]:
				if lane + d >= 0 and lane + d < act.lanes:
					options.append(lane + d)
			_shuffle(options, rng)
			var chosen := lane
			for nl in options:
				if not _crosses(edges, r, lane, nl):
					chosen = nl
					break
			edges.append([r, lane, chosen])
			var there := _node_at(map, grid, a, r + 1, chosen, act, rng)
			_link(map, here.id, there.id)
			lane = chosen


static func _node_at(map: MountainMap, grid: Dictionary, a: int, row: int, lane: int, act: ActDefinition, rng: RandomNumberGenerator) -> MapNode:
	var key := Vector2i(row, lane)
	if grid.has(key):
		return grid[key]
	var x := float(lane) / float(maxi(act.lanes - 1, 1)) + rng.randf_range(-0.045, 0.045)
	var n := _add_node(map, a, row, lane, clampf(x, 0.0, 1.0))
	grid[key] = n
	return n


static func _add_node(map: MountainMap, a: int, row: int, lane: int, x: float) -> MapNode:
	var n := MapNode.new()
	n.id = map.nodes.size()
	n.act = a
	n.row = row
	n.lane = lane
	n.x = x
	map.nodes.append(n)
	return n


static func _link(map: MountainMap, from: int, to: int) -> void:
	var a := map.node(from)
	var b := map.node(to)
	if not a.next.has(to):
		a.next.append(to)
	if not b.prev.has(from):
		b.prev.append(from)


## True if row r's step lane a -> b would cross a step already drawn.
static func _crosses(edges: Array, r: int, a: int, b: int) -> bool:
	for e in edges:
		if e[0] != r:
			continue
		if (e[1] < a and e[2] > b) or (e[1] > a and e[2] < b):
			return true
	return false


static func _shuffle(arr: Array[int], rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := arr[i]
		arr[i] = arr[j]
		arr[j] = t


## Kinds (decision 39): row 0 is always a climb, the row before the crux is
## all rest camps (a breather before the big one). The middle rows roll
## from the act's weights with three rules: no technical climb, rest camp
## or trader on the first two rows, no camp, cache, trader or event straight
## after the same kind, and points that share a parent offer different
## non-climb kinds.
static func _assign_kinds(map: MountainMap, a: int, act: ActDefinition, rng: RandomNumberGenerator) -> void:
	for r in act.rows:
		for n in map.row_nodes(a, r):
			if r == 0:
				n.kind = MapNode.Kind.CLIMB
				continue
			if r == act.rows - 1:
				n.kind = MapNode.Kind.REST_CAMP
				continue
			var banned := {}
			if r < 2:
				banned[MapNode.Kind.TECHNICAL] = true
				banned[MapNode.Kind.REST_CAMP] = true
				banned[MapNode.Kind.SHOP] = true
			if r == act.rows - 2:
				banned[MapNode.Kind.REST_CAMP] = true
			for pid in n.prev:
				var parent := map.node(pid)
				if parent.kind == MapNode.Kind.REST_CAMP or parent.kind == MapNode.Kind.SUPPLY_CACHE or parent.kind == MapNode.Kind.SHOP or parent.kind == MapNode.Kind.EVENT:
					banned[parent.kind] = true
				for sid in parent.next:
					var sib := map.node(sid)
					if sib != n and sib.row == r and sib.lane < n.lane and sib.kind != MapNode.Kind.CLIMB:
						banned[sib.kind] = true
			var options := [
				[MapNode.Kind.CLIMB, act.weight_climb],
				[MapNode.Kind.TECHNICAL, act.weight_technical],
				[MapNode.Kind.REST_CAMP, act.weight_rest_camp],
				[MapNode.Kind.SUPPLY_CACHE, act.weight_supply_cache],
				[MapNode.Kind.SHOP, act.weight_shop],
				[MapNode.Kind.EVENT, act.weight_event],
			]
			var total := 0.0
			for o in options:
				if not banned.has(o[0]):
					total += o[1]
			var roll := rng.randf() * total
			n.kind = MapNode.Kind.CLIMB
			for o in options:
				if banned.has(o[0]):
					continue
				roll -= o[1]
				if roll <= 0.0:
					n.kind = o[0]
					break


## Every act gets at least one trader (Orange, 21 Dec 2026: traders must be
## on the map). When the roll gave none, a supply cache on a middle row
## becomes one (so the act keeps its climbs), else a climb there.
static func _ensure_trader(map: MountainMap, a: int, act: ActDefinition, rng: RandomNumberGenerator) -> void:
	if act.weight_shop <= 0.0:
		return
	var caches: Array[MapNode] = []
	var climbs: Array[MapNode] = []
	for r in act.rows:
		for n in map.row_nodes(a, r):
			if n.kind == MapNode.Kind.SHOP:
				return
			if r >= 2 and r <= act.rows - 2:
				if n.kind == MapNode.Kind.SUPPLY_CACHE:
					caches.append(n)
				elif n.kind == MapNode.Kind.CLIMB:
					climbs.append(n)
	var pool := caches if not caches.is_empty() else climbs
	if pool.is_empty():
		return
	pool[rng.randi() % pool.size()].kind = MapNode.Kind.SHOP


## Gives every event point its event (MapEventLibrary), one the act allows
## and, while the library lasts, not one already on this mountain. Uses its
## own random numbers so it never changes the rest of the map.
static func _assign_events(map: MountainMap, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "events"])
	var used := {}
	for n in map.nodes:
		if n.kind != MapNode.Kind.EVENT:
			continue
		var options := MapEventLibrary.for_act(n.act)
		var fresh := options.filter(func(ev: MapEventDefinition) -> bool: return not used.has(ev.id))
		if not fresh.is_empty():
			options = fresh
		if options.is_empty():
			n.kind = MapNode.Kind.CLIMB  # no events for this act: a plain climb
			continue
		var pick: MapEventDefinition = options[rng.randi() % options.size()]
		n.event_id = pick.id
		used[pick.id] = true


static func _place_set_pieces(map: MountainMap, a: int, act: ActDefinition, rng: RandomNumberGenerator) -> void:
	for piece in act.set_pieces:
		if piece == null or rng.randf() >= act.set_piece_chance:
			continue
		var candidates: Array[MapNode] = []
		for n in map.nodes:
			if n.act == a and n.kind == MapNode.Kind.CLIMB and n.route == null and n.row >= 1 and n.row <= act.rows - 2:
				candidates.append(n)
		if candidates.is_empty():
			continue
		var pick := candidates[rng.randi() % candidates.size()]
		pick.route = piece
		pick.is_set_piece = true
