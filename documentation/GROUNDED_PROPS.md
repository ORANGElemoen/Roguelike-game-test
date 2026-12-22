# Grounded props (22 Dec 2026)

Orange's playtest: the tents and the starting cliffs looked off, and some
things floated that shouldn't. This pass makes every prop that should stand
on something stand on it, in the climbs and on the route map, and adds a
check so generated scenes stay that way.

## What was wrong

Measured with `scripts/debug/ground_capture.gd` on seed 7, before the fix:

- **Base camp on the start ledge:** the tent, stove, rope coil, foot lantern
  and the Act I ferns sat about 0.5 m inside the ledge.
  `SceneryStage._ground_y` returned the first ledge triangle it found under a
  point, which was often the ledge's underside, not its top.
- **The tent** also hung off the front of the ledge over the drop, because
  it was placed at a fixed offset from the foot lantern.
- **The climber** started about 0.4 m above the ledge. The bivouac ledge was
  lined up by its highest bump, and most of its rough top is well below that.
- **Trees, shrubs and boulders** beside and behind the wall: about 40 per
  climb had part of their base hanging off the shoulder's edges.
- **Route map:** the base camp tent hovered 0.4 m above the plain, and the
  climber and the flags hung in the air beside the face.

## How props stay grounded now

- `GroundProbe` (`scripts/presentation/ground_probe.gd`) holds the upward
  triangles of the surfaces things stand on and answers "how high is the
  surface under (x, z)?" like a ray cast straight down. No colliders needed.
- `Grounding` (`scripts/presentation/grounding.gd`):
  - `mark(node, sink, base_radius)` flags a prop as standing. Trees pass a
    trunk radius, so only the trunk needs ground and the crown can spread past
    an edge.
  - `spot()` gives the height to stand a model at, or NAN when part of its
    footprint is over the drop or the ground under it is too uneven.
  - `settle()` and `settle_all()` set every marked prop on the surface under
    it. A prop that doesn't fit moves to the nearest spot within 1.6 m that
    does.
  - `tilt_to_ground()` leans the tent with a gentle slope (10 degrees at most).
  - `report()` measures gaps for the check below.
- Surfaces to stand on are the ledges (`ledge_rest`, `ledge_small`, so the
  bivouac ledge too), the shoulder slab (meta `ground_surface`) and a visible
  flat `Ground`. The cliff faces don't count, because their carved relief is
  full of small upward facets.
- **Scenery and foliage** (`SceneryStage`, `FoliageKit`) only place a prop
  where its footprint fits.
- **The base camp** (`ClimbLights.base_camp`) looks for a spot where the
  tent's whole floor is on the ledge, clear of the climber's start and of the
  wall's rock (`Grounding.wall_front`). The stove, rope and lanterns settle on
  the ledge.
- **The start ledge** (`MountainBackdrop._bivouac_ledge`): each piece is
  lifted so its real surface meets the climber's feet. The second piece is
  wider and deeper, so the tent fits. A rock buttress (the overhang model)
  sits under each piece, so the ledge grows out of the face and doesn't read
  as a thin shelf.
- **Route map** (`MountainView`):
  - The base camp tent stands on the plain, clear of the mountain's foot.
  - The climber and the flags stand on small rock perches that stick out of
    the face, at base camp the climber stands on the plain.
  - The pines, ice and rocks on the face are pushed in by the radius of their
    base, so none of their base is in the air.

## Check

- Flow test `every_prop_stands_on_the_ground` (`tests/run_flow_tests.gd`)
  checks a climb in each act and the Broken Ridge. Every marked prop must
  have ground under its middle, no gap over 6 cm, no more than 35 cm sunk, and
  no more than 12% of its footprint off the ground. The climber must start on
  the ledge and the tent must stand in front of the wall. On the map, the tent,
  the climber and the flags must stand on the ground.
- `godot --path godot_project -s res://scripts/debug/ground_capture.gd -- --report-only`
  prints the same measurements for every prop. Without `--report-only` (under
  xvfb) it also takes the pictures in `documentation/previews/grounded_props`:
  - the game's view of the start ledge
  - a close look from the front and right
  - a low look from the left
  - a wide look
  - the map in each act
  - two close looks at the map's base camp

## Left as is

- Map pines on the steepest parts of the face still stick out sideways from
  the rock, as trees on a cliff do. Their bases are in the rock now. At the
  map's normal zoom they read as forest.
