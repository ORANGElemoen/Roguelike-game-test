extends "res://tests/test_case.gd"
## Things that must not pile up over a long session (perf playtest,
## 24 Dec 2026): nodes left behind when a run ends early, and the game
## speed after a hit freeze.


## Quitting to the menu mid-climb frees the game while the map is out of the
## tree (the climb took its place). The map has to go with it.
func test_freeing_the_game_mid_climb_frees_the_map() -> void:
	var game := ExpeditionGame.new()
	game.map_screen = MapScreen.new()  # unparented, as during a climb
	var map_id := game.map_screen.get_instance_id()
	game.free()
	assert_false(is_instance_id_valid(map_id), "the map left out of the tree is freed with the game")


## On the map the map is the game's child: freeing the game frees it once,
## the usual way, with no double free.
func test_freeing_the_game_on_the_map_frees_the_map_once() -> void:
	var game := ExpeditionGame.new()
	game.map_screen = MapScreen.new()
	game.add_child(game.map_screen)
	var map_id := game.map_screen.get_instance_id()
	game.free()
	assert_false(is_instance_id_valid(map_id), "the map is freed with the game")


## A freeze followed by a reset (leaving the climb) is back at full speed,
## and the older freeze's timer can't slow the game again later.
func test_hit_stop_reset_leaves_full_speed() -> void:
	var token := HitStop._begin(0.2)
	assert_true(token >= 0, "the freeze starts")
	assert_true(Engine.time_scale < 1.0, "the game slows")
	HitStop.reset()
	assert_eq(Engine.time_scale, 1.0, "reset puts the speed back")
	HitStop._end(token)
	assert_eq(Engine.time_scale, 1.0, "the old freeze's end changes nothing")


## The wall-depth cache (RouteStage._grids) keeps one grid per mesh. Climbs
## make new meshes each time, so grids of meshes that are gone are dropped
## when a new one is added, instead of growing with every climb.
func test_wall_grid_cache_drops_freed_meshes() -> void:
	var gone := ArrayMesh.new()
	_add_quad(gone)
	RouteStage._grid(gone)
	var gone_id := gone.get_instance_id()
	assert_true(RouteStage._grids.has(gone_id), "the grid is cached")
	gone = null  # the mesh is freed
	var live := ArrayMesh.new()
	_add_quad(live)
	RouteStage._grid(live)
	assert_false(RouteStage._grids.has(gone_id), "the freed mesh's grid is dropped")
	assert_true(RouteStage._grids.has(live.get_instance_id()), "the live mesh's grid stays")
	RouteStage._grids.erase(live.get_instance_id())


func _add_quad(mesh: ArrayMesh) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0.2), Vector3(0, 1, 0.1), Vector3(1, 1, 0.3)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 2, 1, 3])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
