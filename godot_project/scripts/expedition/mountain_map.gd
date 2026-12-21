class_name MountainMap
extends RefCounted
## The generated mountain: route points for every act, linked bottom to top.
## Each act's rows lead to its major challenge (crux); a crux leads to the
## next act's first row. The last act's crux is the summit.

var seed: int = 0
var config: ExpeditionConfig
var nodes: Array[MapNode] = []
## One weather per act, rolled from the act's list.
var weathers: Array[WeatherDefinition] = []
## The act's crux node id, per act.
var crux_ids: Array[int] = []


func node(id: int) -> MapNode:
	return nodes[id] if id >= 0 and id < nodes.size() else null


func act(index: int) -> ActDefinition:
	return config.acts[index]


func act_count() -> int:
	return config.acts.size()


## Route points on [param row] of [param act_index], left to right.
func row_nodes(act_index: int, row: int) -> Array[MapNode]:
	var out: Array[MapNode] = []
	for n in nodes:
		if n.act == act_index and n.row == row:
			out.append(n)
	out.sort_custom(func(a: MapNode, b: MapNode) -> bool: return a.lane < b.lane)
	return out


## Where an expedition starts: Act I's first row.
func start_nodes() -> Array[MapNode]:
	return row_nodes(0, 0)


func summit() -> MapNode:
	return node(crux_ids[crux_ids.size() - 1])


## Rows from the bottom of the mountain (for layout): act a, row r.
func global_row(n: MapNode) -> int:
	var g := 0
	for a in n.act:
		g += config.acts[a].rows + 1
	return g + n.row


func total_rows() -> int:
	var g := 0
	for a in config.acts:
		g += a.rows + 1
	return g


func count_kind(kind: MapNode.Kind) -> int:
	var c := 0
	for n in nodes:
		if n.kind == kind:
			c += 1
	return c


## Plain-text dump for the debug output and tests.
func describe() -> String:
	var lines: PackedStringArray = ["Mountain seed %d: %d route points" % [seed, nodes.size()]]
	for a in act_count():
		var ad := act(a)
		lines.append("%s (%s): weather %s" % [ad.display_name, ad.terrain, weathers[a].display_name])
		for r in range(ad.rows, -1, -1):
			var parts: PackedStringArray = []
			for n in row_nodes(a, r):
				var label := n.kind_name()
				if n.route != null:
					label += " \"%s\" (%d beats)" % [n.route.display_name, n.route.beat_count()]
				parts.append("[%d] %s -> %s" % [n.lane, label, str(n.next)])
			lines.append("  row %d: %s" % [r, "  |  ".join(parts)])
	return "\n".join(lines)
