# Cloud playtest of main, 23 Dec 2026

Played main (70938fc, then 8d309b1 after PR #61) in the cloud while Orange's PC was off.
Godot 4.8 stable; pictures rendered with Forward+ on Mesa's lavapipe under xvfb at 1280x720
(a few screens also checked at 1280x800 for 16:10 laptops).

What was checked
- All five test suites: 285 unit, 18 flow, 20 menu flow, 5 tutorial flow, 11 controller flow.
- Three whole expeditions headless (`--smoke-expedition`, seeds 3, 11, 21): no script errors.
- Grounded props report (`ground_capture.gd --report-only`): 0 problems. Lore props
  (`lore_capture.gd`): Gerald, the summit register, the Sent-Down Inn and the Apex tents all stand
  on the ground and clear of Jeff.
- Balance report at grades 0, 4 and 8: runs end cleanly.
- Every screen in `tour/`: menu, settings, profiles, saved runs, Summit Log, run setup, opening
  story, route map in each act, crux panels, climbs in each act and each act's crux, rewards,
  deck editor, trader, events, pause on the map and mid-climb, summit register story, June's
  page, Juniper House, sent down, end screens, June's pages book.

Fixed
- PR #61: on the big card view, long equipment kinds ("EQUIPMENT · HANDS") pushed the kind ribbon
  past the card's right edge. Before and after in `card_label/`.

Left for Orange (not changed)
- The "What's ahead" panel shows the warm canyon painting for every move, also on the glacier and
  the summit ridge.
- The summit story's last two panels (Juniper House and Nana's reply) share one painting.
- The menu flow test "Enter on Start run starts a run" failed once while three renders were running
  at the same time, then passed twice on its own: it looks timing sensitive under heavy load.
