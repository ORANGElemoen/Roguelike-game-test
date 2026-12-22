# Polish: display, controller, card tooltips

Added 22 Dec 2026 (Orange's "do all five", item 5).

## Display settings

Settings has two new rows under Graphics, saved in `user://settings.cfg`
with the others (`GameSettings`):

- **Display:** Windowed, Borderless (fills the screen) or Fullscreen
  (exclusive). F11 switches between a window and fullscreen anywhere.
- **Resolution:** the window size in windowed mode (1280×720 up to
  3840×2160, only sizes that fit the screen). Greyed out while the game
  fills the screen, where it uses the screen's own size.

Nothing changes the window in headless runs or when the game runs inside
the editor.

## Controller

`PadBridge` (autoload, `scripts/input/pad_bridge.gd`) turns the controller
into the keys every screen already understands, so anything a key does the
pad does too. The table is in `InputMode.BUTTON_KEYS`:

| Controller | Key | Does |
|---|---|---|
| D-pad, left stick | arrows | move; ← → walk the hand, rewards, trader and map points |
| A | Enter | select, play, confirm |
| B | Esc | back, clear |
| Start | Esc | pause |
| X | Space | climb speed |
| Y | D | deck |
| LB / RB | Shift+Tab / Tab | previous / next card (deck editor, passive row after a climb) |
| LT | S | safer route |
| RT | F | skip to the next choice |
| View | Home | map: back to your climber |

Held directions repeat like a held key. The mouse pointer hides while the
pad is in use, and hints on the map, climb, rewards and trader switch to pad
buttons (PlayStation names for Sony pads).

New for keyboard too: ← → step through the hand in a pause (Continue
included), through the reward choices and through the trader's stall. At
the trader, Enter after ← → buys what you stepped to; a pick made by
number or click keeps Enter as "leave", as before.

In a pause the pad starts on Continue, so A does what Enter did before.

## Card keyword tooltips

`CardTips` (autoload) shows a panel beside a card explaining the terms it
uses: after a moment under the mouse, or at once when the keyboard or pad
moves onto it. `CardKeywords` finds the terms in the card's text, cost and
type line.

**Adding a keyword:** make a new `KeywordDefinition` .tres in
`godot_project/resources/keywords/` (copy one): `title`, `words` to look
for (whole words, case ignored, a trailing s/es also counts), `text`, and a
`color`. No code change. `{max_plays}` and `{hand_size}` in the text are
filled in from the game's numbers.

## Tests

- `tests/unit/test_polish.gd`: settings round trip, the pad table, keywords
  (every card in the pool gets a tooltip).
- `tests/run_controller_flow_tests.gd`: the real game played with pushed
  controller events: menu, settings, a climb to the rewards, the trader,
  deck and pause, tooltip timing.

Not tested here: a physical controller (driver, stick deadzones, button
layout on a real pad), and real fullscreen and window resizing on a desktop.

## Interactive HUD (Orange's follow-up, 22 Dec 2026)

- **Side panels in a pause** (What's ahead on the left, the outcome preview
  on the right): click a panel's title bar or its − to minimise it to the
  title; + opens it again. H (LS on a controller) minimises or opens both.
  The choice is remembered (GameSettings.collapsed_panels) for later pauses
  and runs. The confirm plaque hides while the preview is minimised; Enter,
  A or a second click on the card still play it.
- **Card tooltips**: the mouse can move onto a tooltip (it waits a moment);
  × closes it until you leave the card and come back, and "Don't show tips"
  turns them off. Settings has a Card tooltips On/Off row.
- **Points target**: click the TARGET chip under the score (P, or RS on a
  controller) for what it takes: points so far, the target to meet (Strong
  rewards), the score to beat by a quarter (Outstanding) and the Grip a miss
  costs at the top. Click the panel, the chip, P or Esc/B to close.
- **Supplies** show in the climb's top band with a crate icon, between
  Momentum and the score (expedition climbs only).

Pictures: documentation/previews/interactive_hud.
