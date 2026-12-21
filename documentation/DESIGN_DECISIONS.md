# Design decisions

Agreed by Orange on 21 December 2026, from the review of the 50 open design questions. These sit alongside [GDD.md](GDD.md) and win where they are more specific. Numbers are prototype placeholders for balancing.

**Status** says what the code on `main` does today: **Built**, **Partly** or **Not yet**.

## Principles

| Decision | Status |
| --- | --- |
| Rules are data-driven where practical: card effects, beats, hazards, equipment and relics live in reusable resources. | Partly: beats, routes, cards, effects and conditions are resources. Hazards are fields on a beat. Equipment and relics don't exist yet. |
| The prototype goal is one fun climbing encounter, not a full 30 to 40 minute run. | Built: one five-beat section. |
| Isometric 3D for the mountain overview, side-on 2.5D for climbing; same character, camera changes to suit. | Partly: side-on climbing view in PR #3. No mountain overview yet. |
| Keep the simulation free of single-player assumptions so co-op can come later. No networking now. | Partly: nothing blocks it, but `RunState` is one climber. |
| Internal name PROJECT SUMMIT. Title, mountain range and lore stay open. | Open |

## 1. Climbing encounter rules

| # | Decision | Status |
| --- | --- | --- |
| 1 | An unprepared hazard always deals its Grip damage. No dice. | Built |
| 2 | A hazard hit that doesn't kill is a slip: no points, no Momentum, combo broken, climb continues. | Built |
| 3 | A slip resets both the combo chain and the multiplier. | Built |
| 4 | Missing Stamina is paid in Grip, point for point. | Built |
| 5 | Perfect: no hazard hit, Stamina before the move at least twice its cost, Grip after above the beat's threshold. +50 points. | Built |
| 6 | A fall ends the expedition, unless a genuinely rare rescue item turns it into a heavy Grip and Stamina loss. | Partly: a fall fails the section. No expedition layer or rescue item yet. |
| 7 | A near-fall event fires when Grip drops below 20. | Not yet |
| 8 | Decision windows: before the climb, at each hazard and at each resting ledge. | Not yet: the runner can pause between beats, but there are no windows. |
| 9 | Safer route at a hazard: no hazard damage, half points, no Momentum, chain kept. | Not yet |
| 10 | No randomness inside a beat. | Built |

## 2. Resources

| # | Decision | Status |
| --- | --- | --- |
| 11 | Grip and Stamina carry over between sections. | Not yet: only one section exists. |
| 12 | Grip and Stamina cap at their maximum unless a card says otherwise. | Built |
| 13 | Active cards cost Momentum or Stamina. Momentum above 50 gives a small bonus to dangerous moves. | Not yet |
| 14 | Momentum resets to 0 between sections unless a card keeps some. | Not yet |
| 15 | No Momentum decay during a section. | Built |
| 16 | Supplies are the run currency for camps and shops, kept simple. No temperature, fatigue or injuries in the prototype. | Not yet |

## 3. Scoring and combos

| # | Decision | Status |
| --- | --- | --- |
| 17 | Score decides reward quality and is the run's final result. | Not yet: there are no rewards. |
| 18 | Section completion points use the multiplier. | Built |
| 19 | The multiplier resets to x1 at the start of each section. | Partly: each encounter starts a fresh state, so it resets by accident. Needs an explicit reset once state carries over. |
| 20 | No multiplier cap for now; watch it in balancing. | Built |
| 21 | Card order is a build mechanic. Cards fire left to right, players can rearrange them, and the same cards in a different order can play differently. Event ordering is predictable, and cards can react to effects earlier in the same chain without infinite loops. | Partly: build order decides who goes first within one event. There's no way to rearrange cards, effects can't set off further events, and there's no loop guard yet. |

### Card resolution: strict left to right (decided 21 December 2026)

Card order works like Balatro's Jokers. Same cards, different order, different result.

1. All card effects resolve strictly left to right in the build.
2. Each card reads the current values produced by the cards before it in the same chain.
3. Cards can change values that later cards use: Momentum, points, the score multiplier, Grip, Stamina, and relic effects later.
4. Players can rearrange their passive cards between encounters.
5. Trigger chains have safeguards against infinite or very long chains.
6. The game shows the exact order effects fired in, so players understand their combos.
7. The system stays data-driven and open to new cards and relics.

Example, from a base of 5 Momentum on a difficult third success in a row:

| Arrangement | Steps | Momentum |
| --- | --- | --- |
| Flow State → Dynamic Climber | 5 × 2 = 10, then + 10 | 20 |
| Dynamic Climber → Flow State | 5 + 10 = 15, then × 2 | 30 |

Status: Not yet on `main`; being built next.

## 4. Cards, deck, equipment and relics

| # | Decision | Status |
| --- | --- | --- |
| 22 | Take up to three active cards into each section; each can be used once. | Not yet |
| 23 | One active card per decision window. | Not yet |
| 24 | Active cards cost Momentum or Stamina; no separate energy. | Not yet |
| 25 | Every passive card in the build is always active; no draw. | Built |
| 26 | Eight passive slots and three active slots. | Not yet |
| 27 | Passive cards are techniques; equipment fills three fixed slots; relics have no limit. | Partly: the categories exist, with no slot rules. |
| 28 | Summiteer's Watch is equipment. | Built |
| 29 | Calculated Risk cancels the next hazard completely. | Partly: a hazard-ward stand-in does this; there's no card yet. |
| 30 | Each card has one numeric upgrade (prototype). | Not yet |
| 31 | After a section, pick one of three cards or take Supplies. | Not yet |
| 32 | Start with four passive cards, one equipment item and two active cards, set by the speciality. | Not yet |
| — | Equipment slots: Hands (gloves, chalk, ice axes), Feet (shoes, crampons, traction), Pack (supplies, rope, emergency gear). | Not yet |
| — | Relics can change the rules: e.g. carry Momentum between sections, turn a near-fall into Momentum, better rewards for a slip-free section, a fourth active card. | Not yet: effects today can only change numbers, not rules. |

## 5. Starting specialities

| # | Decision | Status |
| --- | --- | --- |
| 33 | Speed Climber (Dynamic Climber, Flow State), Technical Climber (Precision Footwork, better Grip), Expedition Specialist (extra Supplies, better resting ledges). | Not yet: the cards exist, the specialities don't. |
| 34 | All three available from the start; starting advantages, not locked classes. | Not yet |

## 6. Mountain and progression

| # | Decision | Status |
| --- | --- | --- |
| 35 | Reaching the summit wins. | Not yet |
| 36 | Three acts of about six nodes, 30 to 40 minutes a run (later target). | Not yet |
| 37 | 4 to 7 beats per section; about 10 for a major challenge. | Partly: The Broken Ridge has 5. |
| 38 | Handcrafted mountain shape with changing routes, hazards, weather and camps. | Not yet |
| 39 | First node types: climbing section, rest camp, supply cache, shop. | Not yet |
| 40 | Each act has weather that changes hazards. | Not yet |
| 41 | No lasting injuries in the first version. | Built (none exist) |
| 42 | No power carries between runs; unlock cards, relics and cosmetics. | Not yet |
| — | Acts look distinct: Lower Slopes (rock, forest, warmer), The Glacier (ice, crevasses, cold), Summit Ridge (exposed, severe). The mountain is a 3D place, not a flat node map. | Not yet |

## 7. Multiplayer

| # | Decision | Status |
| --- | --- | --- |
| 43 | Co-op first, later: two climbers on one rope with shared Momentum. | Not yet (on purpose) |

## 8. Art, camera and presentation

| # | Decision | Status |
| --- | --- | --- |
| 44 | About one second per beat, with speed-up and skip-to-decision. | Partly: 1.2 s per beat and x1/x2/x4 speed in PR #3; no skip yet. |
| 45 | Side-on camera follows the climber; short zoom on big combos. | Partly: following camera, no zoom. |
| 46 | Card pop-ups next to the score in trigger order, plus a trigger log you can open. | Partly: pop-ups in PR #3; the full log is only in the debug panel. |
| 47 | One main climber; outfit colour changes by speciality. | Partly: one placeholder climber. |
| 48 | Code animation until the concept art is final, then a Blender rig and animations. | Built |
| 49 | Orange leads card illustration; Claude builds the card frame and layout in Godot. | Not yet: placeholder card panels. |

## 9. Naming

| # | Decision | Status |
| --- | --- | --- |
| 50 | Title, mountain range and lore still open. PROJECT SUMMIT is internal only. | Open |
