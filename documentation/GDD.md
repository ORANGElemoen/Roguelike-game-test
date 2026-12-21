# Mountain Climbing Roguelike --- Game Design & Development README

> **Purpose:** This document is the current source of truth for the
> game's concept, design direction, systems, prototype scope, and
> implementation guidance. It is intended to be given to Claude as the
> main project context before coding begins.
>
> **Project status:** Early design / pre-production. The game does not
> yet have a confirmed title. "PROJECT SUMMIT" may be used as a
> temporary working label only; it is not an approved final title.
>
> **Important separation:** This is a new game concept. It is separate
> from the user's existing VERTEX project.

------------------------------------------------------------------------

# 1. Project vision

## 1.1 High-concept pitch

A stylised mountain-climbing roguelike deck-builder in which the player
acts as an expedition leader and build-crafter rather than directly
controlling a climber's hands and feet.

The climber automatically traverses carefully designed climbing routes.
The player's job is to prepare the expedition, build powerful
combinations of cards and equipment, choose routes, manage risk and
resources, and make important tactical decisions at critical moments.

The core appeal combines:

-   The strategic deck-building and branching progression of **Slay the
    Spire**.
-   The surprising synergies, multipliers and satisfying score
    explosions of **Balatro**.
-   The atmosphere and visual spectacle of watching a small climber
    tackle a huge mountain.
-   Roguelike tension: a failed expedition means losing the temporary
    build and expedition progress.

The game should be exciting to watch, but the player must remain
responsible for the outcome through preparation and meaningful
decisions.

## 1.2 Design pillars

1.  **Build-crafting first:** Cards, equipment, relics and synergies are
    the main source of player expression.
2.  **Automated climbing:** The character climbs automatically. Do not
    build a conventional handhold-by-handhold climbing simulator.
3.  **Meaningful decisions:** The player chooses routes, prepares for
    hazards, manages resources and decides when to push or play active
    cards.
4.  **Spectacular combos:** Successful builds create visible chains,
    multipliers and satisfying score moments.
5.  **Real risk:** A large score or combo does not guarantee safety.
    Grip, stamina, terrain and hazards still matter.
6.  **Achievable production scope:** Use a controlled 2.5D presentation
    with stylised 3D environments rather than a huge fully explorable 3D
    world.
7.  **Replayability:** Different starting specialities, card
    combinations, routes, events and changing mountain conditions should
    create varied expeditions.

------------------------------------------------------------------------

# 2. Confirmed design direction

The following are decisions established during brainstorming and should
be treated as the current direction unless deliberately revised.

  -----------------------------------------------------------------------
  Area                                Current decision
  ----------------------------------- -----------------------------------
  Genre                               Mountain-climbing roguelike
                                      deck-builder

  Main inspirations                   Slay the Spire and Balatro

  Player role                         Expedition leader / build-crafter

  Character control                   Automatic climbing; no direct
                                      climbing controls

  Visual presentation                 Combination of isometric 3D
                                      mountain overview and side-on 2.5D
                                      climbing encounters

  Art style                           Stylised, not hyperrealistic

  Camera                              Controlled camera; overview for
                                      route selection, closer side-on
                                      view for climbing

  Death                               Full expedition reset; lose
                                      temporary expedition progress and
                                      build

  Mountain structure                  Hybrid: handcrafted geography with
                                      changing routes, weather, hazards
                                      and resources

  Cards                               Hybrid of passive cards and active
                                      strategic cards

  Scoring                             Both score/multipliers and actual
                                      gameplay power

  Progression/builds                  Starting speciality, but flexible
                                      organic build development

  Multiplayer ambition                Both single-player and multiplayer
                                      eventually

  First prototype                     Single-player only

  Engine context                      Godot 4.8 is the user's current
                                      engine version
  -----------------------------------------------------------------------

The user explicitly does not want to manually control climbing
movements. The climber should move and execute the route automatically,
with the build and player decisions influencing the outcome.

## 2.1 Visual presentation: combination of A and B

Combine:

-   **A --- Living miniature world:** A stylised 3D mountain environment
    viewed like a miniature diorama. It has cliffs, valleys, glaciers,
    snowfields, camps, landmarks and a visible climber.
-   **B --- Side-on 2.5D climbing view:** During an encounter, move the
    camera closer to a side-on angle so the player can clearly read the
    climbing route, hazards and character progress.

### Camera modes

**Mountain overview / route map** - Isometric or three-quarter view. -
Shows the mountain as a physical place. - Displays branching routes,
camps, shops, hazards and the summit. - Player selects the next route or
encounter.

**Climbing encounter** - Camera transitions to a closer side-on or
side-three-quarter view. - The climber automatically traverses a
predefined route. - The environment remains 3D, but gameplay is staged
and controlled. - Camera framing should make the climber, route and
upcoming obstacles easy to read.

This approach should deliver atmosphere without requiring advanced
free-climbing physics, a large open world or complex player-controlled
movement.

------------------------------------------------------------------------

# 3. Core gameplay loop

A typical expedition should follow this structure:

1.  **Base camp**
    -   Choose a starting speciality.
    -   Select starting equipment and starting deck.
    -   Review the mountain and available route options.
2.  **Choose a route**
    -   Select a climbing section, event, supply location, camp or other
        node.
    -   Compare risk, potential rewards and terrain.
3.  **Prepare for the encounter**
    -   Review the upcoming section and its climbing beats.
    -   Consider terrain, hazards and difficulty.
    -   Play or prepare active cards when appropriate.
    -   Decide whether to spend supplies or preserve them.
4.  **Automated climbing**
    -   The character traverses the route automatically.
    -   Climbing beats generate events.
    -   Cards, equipment and relics trigger from those events.
    -   Momentum and score can build into combos.
5.  **Critical decisions**
    -   At selected moments, the player may choose to push, rest, use an
        active card, take a safer route or accept a risk.
    -   Avoid constant interruptions; decisions should occur at
        meaningful windows.
6.  **Encounter result**
    -   Resolve the section.
    -   Calculate score, rewards, resource changes and condition.
    -   Show a concise explanation of important card triggers.
7.  **Reward**
    -   Choose a card, upgrade, equipment item, relic or other reward.
    -   Continue along the branching mountain route.
8.  **Milestone / summit / failure**
    -   Reach checkpoints and major challenges.
    -   Attempt the summit or extraction-style final objective as the
        run's climax (exact victory structure remains to be designed).
    -   If the climber dies, the expedition ends and temporary
        progress/build is lost.

------------------------------------------------------------------------

# 4. Climbing encounter design

## 4.1 Encounter philosophy

Climbing should not become a passive cutscene and should not become a
traditional action-climbing simulator.

The player is playing the build, not controlling the climber.

The game should feel like a tactical automated simulation: - The player
prepares. - The climber executes. - The build responds to events. - The
player makes occasional high-impact decisions. - The result reflects
preparation, synergy, terrain and risk.

## 4.2 Climbing beats

Each climbing section is composed of a sequence of meaningful **climbing
beats**. A beat is one significant movement or challenge, not an
individual hand or foot placement.

Example section: **The Broken Ridge** 1. Easy ascent --- a
straightforward sequence; opportunity to build Momentum. 2. Long reach
--- difficult movement that tests technique and Grip. 3. Loose rock ---
hazard; poor preparation may cause a slip. 4. Resting ledge ---
opportunity to recover Stamina or prepare. 5. Final ascent ---
challenging sequence and strong score opportunity.

A section should communicate its: - Terrain type. - Difficulty. -
Hazards. - Expected length / number of beats. - Potential score. -
Potential rewards. - Special conditions, if any.

These should be visible before the player commits.

## 4.3 Encounter stages

1.  **Assess route:** Preview the section, difficulty, terrain, hazards
    and possible rewards.
2.  **Prepare:** Choose active cards, equipment, supplies or other
    preparations.
3.  **Climb:** The character automatically traverses the route; event
    triggers resolve.
4.  **React:** At selected decision windows, the player may make a
    tactical choice.
5.  **Resolve:** Show performance, score, resource changes and rewards.

## 4.4 Decision windows

Do not make the player constantly pause the climbing animation to play
cards.

Recommended active-card windows: - Before starting a section. - At a
resting ledge. - When a major hazard is encountered. - Before a final
push. - At other deliberately designed tactical moments.

Some active cards may only be usable at specific windows. This makes
timing matter without turning every movement into a menu interaction.

## 4.5 Example hazard decision

**The Crumbling Ledge** The climber reaches an unstable ledge. The route
ahead is difficult.

Possible choices: - **Push through:** Large score opportunity if
successful, but risk losing Grip. - **Use an active card:** For example,
play Calculated Risk to reduce the danger of the next movement. - **Take
the safer route:** Lose some potential score or Momentum, but preserve
Grip.

The player should feel responsible for the outcome. Avoid relying on
arbitrary random rolls as the main determinant. Preparation, build,
decisions and terrain should heavily influence success.

------------------------------------------------------------------------

# 5. Core resources and metrics

The current proposed core values are:

## 5.1 Grip

-   Represents the climber's immediate safety buffer / ability to
    maintain contact.
-   Losing Grip increases fall risk.
-   Hazards and difficult movements can threaten Grip.
-   Equipment and technique can improve Grip or reduce its loss.
-   A high score does not automatically restore or protect Grip.

## 5.2 Stamina

-   Represents available energy.
-   Difficult movements and some active abilities consume Stamina.
-   Resting ledges, supplies and cards may restore or conserve it.
-   Low Stamina can make later sections more dangerous.

## 5.3 Momentum

-   Generated by successful movements and card effects.
-   Fuels abilities and combo triggers.
-   Can be spent, consumed, retained or multiplied depending on cards.
-   Should create exciting build interactions.

## 5.4 Climbing Score

-   Represents performance points.
-   Used for score-based effects, multipliers and reward calculations.
-   Score should be distinct from safety and survival.
-   A high score should not make a dangerous climb automatically safe.

These four values are the initial core system. Other values such as
fatigue, supplies, weather exposure or temperature may be added later if
they improve the game rather than cluttering it.

------------------------------------------------------------------------

# 6. Scoring and combo system

## 6.1 Initial illustrative scoring values

These are placeholders for prototyping and balancing, not final values.

  Movement / event         Example base points
  ---------------------- ---------------------
  Normal movement                           10
  Difficult reach                           25
  Perfect movement                          50
  Dangerous manoeuvre                       75
  Completing a section                     100

A simple initial score model:

**Awarded score = base points × current score multiplier**

Card and relic effects can add bonus points, increase multipliers,
repeat triggers or modify the formula.

## 6.2 Combo events

Possible events that cards can listen for: - Successful movement. -
Difficult movement. - Perfect movement. - Consecutive successful
movements. - Third consecutive success. - Hazard avoided. - Dangerous
manoeuvre completed. - Rest taken. - Section completed. - Stamina
threshold reached. - Grip threshold reached. - Momentum threshold
reached.

The card system should be event-driven. A movement resolves and emits a
structured event; relevant cards and relics listen for that event and
apply their effects.

## 6.3 Example combo chain

A Momentum-focused build might work like this:

1.  Dynamic Climber triggers on a successful difficult movement and
    generates extra Momentum.
2.  Flow State checks the consecutive-success count; every third
    consecutive success doubles Momentum gained.
3.  Summiteer's Watch increases the score multiplier for consecutive
    successful movements.
4.  Unstoppable retains some Momentum between encounters.

This should produce visible and understandable chains, not opaque random
bonuses.

## 6.4 Combo presentation

When a chain occurs: - Show the triggering card or effect briefly. -
Show the gained Momentum and score. - Increase the visible multiplier. -
Use satisfying animation, sound and visual feedback. - Allow the player
to inspect a short trigger history.

Example trigger log:

`Dynamic Climber → Flow State → Summiteer's Watch → Score Multiplier`

The log is important because complex synergies must remain
understandable.

------------------------------------------------------------------------

# 7. Cards, equipment and relics

The card system is a hybrid of passive effects and active strategic
choices.

## 7.1 Passive cards

-   Remain active in the build.
-   Trigger automatically when conditions are met.
-   Provide the foundation for synergies.
-   Should not require constant player input.

Example:

**Precision Footwork** Successful technical movements generate
additional Momentum.

## 7.2 Active cards

-   Played at selected decision windows.
-   Create tactical choices.
-   May have a cost, cooldown, limited use or other restriction.
-   Should not interrupt the climbing animation constantly.

Examples: - **Adrenaline Rush:** Gain a burst of Momentum at a Stamina
cost. - **Calculated Risk:** Reduce the danger of the next hazard or
movement. - **Last Push:** Boost the final ascent, potentially at a
resource cost. - **Emergency Supplies:** Recover or protect a
resource. - **Weather Window:** Improve performance under a suitable
weather condition.

## 7.3 Special cards

Rare cards that change rules or create unusual synergies.

Examples: - **Second Nature:** Every third successful movement triggers
the effect of the last technique card again. - **Unstoppable:** Retain
some Momentum between encounters. - **Perfect Rhythm:** Consecutive
successful movements improve a bonus. - **Overclocker:** Push a resource
or multiplier beyond normal limits with a drawback. - **The
Mountaineer's Curse:** A powerful upside paired with a dangerous
drawback.

## 7.4 Equipment cards / passive equipment

Equipment provides persistent modifiers and build identity.

Examples: - Sticky Gloves. - Bottomless Chalk Bag. - Precision
Crampons. - Summiteer's Watch.

The exact distinction between equipment cards, passive cards and relics
can be refined during implementation. The key design goal is that
equipment and relics create persistent effects and interesting
interactions.

## 7.5 Relics

Relics are passive items that behave somewhat like Balatro Jokers: -
They modify card effects. - They trigger on specific events. - They
stack or interact with other effects. - They can change the way a build
works.

Avoid making all relics simple flat-stat upgrades. Prioritise
interesting rules and synergies.

## 7.6 Starting deck and card rewards

Provisional ideas: - Start with a small deck, approximately 12 cards. -
Example composition: 6 basic techniques, 3 equipment/passive cards and 3
strategy cards. - After an encounter, offer a choice of one of three
card rewards. - Allow card upgrades and removal at camps or other
suitable nodes. - Avoid uncontrolled deck bloat.

The exact deck structure, hand size, draw rules and whether cards are
drawn during an encounter are not yet final. Do not assume a traditional
turn-based card hand. The active/passive timing model is more important
than copying another deck-builder's exact rules.

------------------------------------------------------------------------

# 8. Build identities and starting specialities

The player selects a starting speciality, but it should not lock them
into a rigid class. Builds should develop organically through rewards
and synergies.

Possible starting specialities: - **Speed Climber:** Movement speed,
Momentum and consecutive successful movements. - **Technical Climber:**
Precision, difficult movement bonuses and Grip efficiency. -
**Expedition Specialist:** Supplies, recovery, preparation and resource
efficiency.

Possible organically developed builds: - **Momentum Machine:** Chains
successful movements into Momentum and score multipliers. - **Ice
Specialist:** Ice equipment, Grip on ice and cold-weather resistance. -
**Risk Taker:** Benefits from dangerous routes, near-falls and
low-Stamina situations. - **Survivalist:** Supplies, camps, recovery and
efficient resource use.

These are build directions, not final class restrictions.

------------------------------------------------------------------------

# 9. Mountain structure and roguelike progression

## 9.1 Hybrid mountain generation

Use a hybrid approach: - Handcrafted mountain geography and landmarks. -
Changing routes, weather, hazards, resource positions, camps and
conditions.

The mountain should feel coherent and authored, while expeditions vary.

Do not attempt a huge open world for the first version. Start with one
mountain and a small number of carefully designed sections.

## 9.2 Branching route map

Inspired by Slay the Spire's node-based route choices, but represented
as a physical mountain.

Possible node types: - Climbing challenge. - Technical section. -
Weather event. - Shop / supply station. - Abandoned camp. - Resource
cache. - Resting camp. - Major milestone. - Boss-like major challenge. -
Summit route.

Each route should present a risk/reward trade-off.

## 9.3 Death and persistence

Confirmed: death causes a full expedition reset.

On death: - Lose temporary expedition progress. - Lose the temporary
build / cards / expedition items according to the run-reset rules. -
Return to the beginning of a new expedition.

Long-term meta-progression is not yet fully designed. It may include
player knowledge, achievements, cosmetic unlocks or new starting
options, but should not undermine the full-reset tension.

------------------------------------------------------------------------

# 10. Multiplayer direction

Long-term ambition includes both single-player and multiplayer.

Potential cooperative card ideas: - Belay Partner. - Shared Momentum. -
Team Rhythm. - Emergency Catch. - Combined Effort.

However: - Build and prove the single-player game first. - Do not
implement multiplayer in the initial prototype. - Architect core systems
cleanly so multiplayer can be considered later. - Avoid making early
design decisions that unnecessarily prevent future co-op.

The precise multiplayer format, shared resources, turn structure and
competitive/cooperative modes remain undecided.

------------------------------------------------------------------------

# 11. User interface and screen design

## 11.1 Main climbing screen

The climbing view is the main gameplay screen. The environment and
climber should occupy most of the screen.

Proposed layout:

**Top area** - Current section name and encounter information. - Grip
bar. - Stamina bar. - Momentum display. - Difficulty / danger indicator.

**Main centre** - Large view of the climber automatically traversing the
3D route. - Clearly visible climbing beats and hazards. - Camera framing
that communicates progress and scale.

**Score / combo area** - Current climbing score. - Current multiplier. -
Combo chain and recent trigger feedback. - Short-lived visual effects
when cards activate.

**Bottom area** - Active cards available at the current decision
window. - Card descriptions and costs. - Clear indication of cards that
cannot currently be played.

**Upcoming movement preview** - Name/type of upcoming beat. - Hazard
warning. - Relevant terrain information.

Avoid excessive HUD clutter. The mountain and climber must remain
visually dominant.

## 11.2 Mountain overview / route map

-   Isometric or three-quarter view of a stylised 3D mountain.
-   Physical-looking branching routes winding around mountain faces.
-   Camps, shops, hazards, caches and landmarks represented in the
    environment.
-   Clear route selection and risk/reward information.
-   This is the main between-encounter progression screen.

## 11.3 Deck / build screen

Show: - Current deck. - Passive cards and equipment. - Relics. - Card
upgrades. - Starting speciality. - Current resources. - Card synergies
and trigger descriptions.

A player should be able to understand why a card triggered and how it
interacts with other effects.

## 11.4 Encounter result / reward screen

Show: - Section completion. - Score earned. - Highest multiplier /
combo. - Grip and Stamina changes. - Cards and relics triggered. -
Reward choices. - Clear indication of any injuries, hazards or lasting
effects if those systems are added.

## 11.5 Visual identity

Current visual preference: - Stylised 3D, not hyperrealistic. - Warm
sandstone and orange-brown rock. - Snow, ice and cool mountain blues for
contrast. - Orange expedition equipment and tents as a recurring
accent. - Soft atmospheric lighting and readable silhouettes. -
Detailed, charming miniature environments rather than empty low-poly
geometry.

The art direction should be cohesive across the mountain, character,
cards, icons and interface.

------------------------------------------------------------------------

# 12. First playable prototype

The first prototype should prove that the climbing encounter and build
synergies are fun.

## 12.1 Prototype scope

-   One small handcrafted mountain environment.
-   One animated mountaineer.
-   Isometric/side-on controlled camera presentation.
-   One route with approximately five climbing beats.
-   Automated movement along predefined paths.
-   Three active cards.
-   Ten passive cards.
-   Three special cards.
-   Grip, Stamina, Momentum and Score systems.
-   At least five meaningful card synergies.
-   One hazard decision.
-   One reward screen after the climb.
-   Single-player only.

This is a proposed vertical slice, not a requirement to build the entire
game at once.

## 12.2 Explicitly out of scope for the first prototype

Do not start with: - A huge open world. - Advanced physics-based
climbing. - Player-controlled handholds or foot placement. -
Multiplayer. - Hundreds of cards. - Complex procedural mountain
generation. - Large meta-progression systems. - Extensive shops and
event content. - Final-quality art and animation for every possible
situation.

Get one short climb working and enjoyable first.

------------------------------------------------------------------------

# 13. Godot implementation guidance

The user's current engine is **Godot 4.8**.

Claude should use Godot 4.8-compatible GDScript and node/API patterns.
If uncertain about an API, verify against Godot 4.8 documentation rather
than assuming a newer or older version.

## 13.1 Architecture principle

Separate the **climbing simulation** from the **visual character
animation**.

The simulation decides: - What movement beat occurs. - Whether it
succeeds. - Resource changes. - Score and Momentum changes. - Which
events are emitted. - Which cards and relics trigger.

The character controller then animates the climber along the route based
on the resolved result.

This means: - Animation changes should not break card logic. - New cards
should not require rewriting movement code. - The simulation can be
tested without the full 3D environment. - The game can later support
different climbing animations and terrain.

## 13.2 Suggested systems

  -----------------------------------------------------------------------
  System                              Responsibility
  ----------------------------------- -----------------------------------
  Encounter Manager                   Starts, advances and ends an
                                      encounter

  Route / Beat Data                   Defines the sequence of climbing
                                      beats and their properties

  Climb Resolver                      Calculates outcomes and resource
                                      changes

  Card Manager                        Tracks cards and evaluates trigger
                                      conditions

  Effect Resolver                     Applies card, equipment and relic
                                      effects

  Combo Manager                       Tracks chains, multipliers and
                                      score

  Resource Manager / Run State        Tracks Grip, Stamina, Momentum and
                                      expedition state

  Character Presentation              Animates the climber along
                                      predefined paths

  Decision UI                         Displays active-card and hazard
                                      decision windows

  Reward Manager                      Offers and applies post-encounter
                                      rewards

  Mountain Map Manager                Handles route nodes and progression
  -----------------------------------------------------------------------

## 13.3 Event-driven card architecture

Use structured gameplay events rather than hard-coding card logic into
the character controller.

Possible event types: - `movement_started` - `movement_succeeded` -
`movement_failed` - `difficult_movement_succeeded` -
`perfect_movement` - `consecutive_success_threshold_reached` -
`hazard_encountered` - `hazard_avoided` - `rest_started` -
`section_completed` - `grip_changed` - `stamina_changed` -
`momentum_changed` - `score_awarded`

The exact implementation can use typed resources, enums, signals or
another robust Godot-friendly approach. Choose a maintainable structure
and document it.

Cards should define: - Unique ID. - Display name. - Description. -
Category/type. - Rarity, if applicable. - Trigger condition. - Effect. -
Cost or restriction for active cards. - Upgrade information, if
applicable.

Avoid a giant `match` statement that becomes difficult to maintain as
card count grows. Prefer data-driven card definitions and reusable
effect types where practical.

## 13.4 Automated route movement

For the prototype: - Define a sequence of route points or segments. -
Move the climber automatically along the route. - Use simple animation
states for climbing, reaching, slipping, resting and completing a
section. - Use a controlled camera. - Do not implement full climbing
physics. - Keep the simulation outcome separate from the movement
animation.

The route may be represented by Path3D/PathFollow3D or another suitable
Godot 4.8 method. Choose the simplest reliable solution for the
prototype.

## 13.5 Testing and debugging

Claude should build small testable milestones: 1. Character follows a
predefined climbing path. 2. A five-beat encounter resolves without
cards. 3. Grip, Stamina, Momentum and Score update correctly. 4. One
passive card triggers from an event. 5. Multiple cards trigger in the
intended order. 6. Active-card decision windows work. 7. A hazard
decision changes the outcome. 8. The reward screen works.

Add debug output or a development panel to inspect: - Current beat. -
Event emitted. - Resource changes. - Cards triggered. - Trigger order. -
Score calculation. - Failure / success reason.

Do not build the entire game in one enormous script. Use small, clear
scenes and scripts with documented responsibilities.

------------------------------------------------------------------------

# 14. Example build: Momentum Machine

This example demonstrates the intended feel of the card system. The
values are illustrative.

  -----------------------------------------------------------------------
  Card / item                         Example effect
  ----------------------------------- -----------------------------------
  Dynamic Climber                     Successful difficult movement
                                      generates 10 Momentum

  Flow State                          Every third consecutive success
                                      doubles Momentum gained

  Summiteer's Watch                   Consecutive successful movements
                                      increase score multiplier

  Unstoppable                         Retain some Momentum between
                                      encounters
  -----------------------------------------------------------------------

Example sequence: 1. Difficult movement succeeds. 2. Dynamic Climber
adds Momentum. 3. A second successful movement continues the chain. 4.
The third success activates Flow State. 5. Summiteer's Watch increases
the multiplier. 6. A later movement can extend the chain and trigger
more effects.

The player should see and understand this chain as it happens.

------------------------------------------------------------------------

# 15. Important design rules for Claude

When helping develop this project, follow these principles:

1.  **Do not turn this into a conventional climbing simulator.** The
    character climbs automatically.
2.  **Do not turn every movement into a turn-based card battle.** The
    climb should feel continuous, with occasional tactical decision
    windows.
3.  **Do not prioritise a huge 3D world.** The first goal is one
    excellent climbing encounter.
4.  **Do not make score equal safety.** A high score does not guarantee
    survival.
5.  **Do not make card effects opaque.** Show the player why an effect
    triggered.
6.  **Keep the simulation independent from animation.**
7.  **Build data-driven and extensible card systems.**
8.  **Make the player's decisions matter.** Preparation, route selection
    and tactical choices should influence outcomes.
9.  **Prioritise satisfying feedback.** Movement, card triggers, score,
    multipliers and combos should feel rewarding.
10. **Use Godot 4.8-compatible code.**
11. **Deliver complete, runnable files/scripts when asked to implement
    something.** Explain where each file belongs and how to test it.
12. **Do not silently invent final design decisions.** Clearly label
    proposals, assumptions and open questions.

------------------------------------------------------------------------

# 16. Open design questions

These are not settled yet. Claude should help explore them at the
appropriate stage, rather than treating one answer as already approved.

-   Final game title and setting/lore.
-   Exact victory condition: summit, extraction, return to base camp or
    a combination.
-   Exact deck rules: draw system, hand size, active-card availability
    and whether cards are consumed.
-   How many active cards can be used at each decision window.
-   Exact resource recovery and persistence between sections.
-   Whether Grip and Stamina recover automatically, through cards, at
    camps or by other means.
-   Detailed failure model and how falls are resolved.
-   Long-term meta-progression after an expedition ends.
-   Exact multiplayer/co-op structure.
-   Final mountain generation method and content variety.
-   Final UI layout, art assets and animation requirements.
-   Whether injuries or lasting debuffs persist across sections.

------------------------------------------------------------------------

# 17. Recommended development roadmap

## Phase 1 --- Core climbing simulation

-   Create a new Godot 4.8 project.
-   Implement run state and the four core values.
-   Define climbing beat data.
-   Implement a five-beat encounter resolver.
-   Test success, failure, resource changes and score without final art.

## Phase 2 --- Visual climbing prototype

-   Create a simple stylised 3D mountain section.
-   Add a climber model or placeholder.
-   Implement automatic route traversal.
-   Add camera framing and simple climbing animations.
-   Connect resolved simulation beats to the character presentation.

## Phase 3 --- Cards and combos

-   Implement data-driven card definitions.
-   Add passive trigger effects.
-   Add active-card decision windows.
-   Implement Momentum, score multipliers and combo tracking.
-   Add trigger history and clear visual feedback.
-   Build the Momentum Machine example.

## Phase 4 --- Encounter decisions and rewards

-   Add a hazard decision.
-   Add a resting ledge.
-   Add a reward choice screen.
-   Add basic card upgrades or removal if appropriate.

## Phase 5 --- Mountain route progression

-   Create a small isometric mountain overview.
-   Add branching route nodes.
-   Connect encounters, camps and rewards.
-   Make one short expedition playable from start to finish.

## Phase 6 --- Polish and expand

-   Improve animation, sound and visual effects.
-   Tune risk and reward.
-   Add more cards and relics.
-   Add more terrain and encounter types.
-   Explore meta-progression.
-   Consider multiplayer only after the single-player loop is proven.

------------------------------------------------------------------------

# 18. Definition of a successful first prototype

The first prototype is successful if a player can:

1.  Start an expedition.
2.  Enter a climbing section.
3.  Understand the upcoming route and its risks.
4.  Watch the climber automatically traverse the route.
5.  See passive card effects trigger.
6.  Make at least one meaningful active decision.
7.  Experience a satisfying combo or multiplier chain.
8.  Complete or fail the section based on the build and decisions.
9.  Receive a reward and understand why they earned it.

The prototype does not need a full mountain, finished art, multiplayer
or a large card library.

The central test is:

**Is it fun to build a climbing strategy, watch it execute, and make
decisions that can turn a dangerous route into an incredible combo ---
or cause the expedition to fall apart?**

If that is fun with one mountain section and a small collection of
cards, the project has a strong foundation.

------------------------------------------------------------------------

# 19. Initial instruction for Claude

You are the primary development assistant for this game project. Read
this README carefully and use it as the current design reference.

Before writing substantial code: 1. Summarise the game's core concept
and the confirmed design decisions. 2. Propose a practical Godot 4.8
project structure and scene architecture. 3. Identify the smallest first
milestone that proves the automated climbing encounter. 4. Explain which
scripts, scenes and data resources you intend to create. 5. Identify any
technical risks or design ambiguities before they become expensive.

Then work iteratively. Build and test the core simulation first,
followed by the visual climbing presentation, card effects, combos and
encounter decisions.

Do not start by building a huge world. Do not implement manual climbing
controls. Do not add multiplayer to the first prototype.

The goal is to create a polished, expandable foundation for a
distinctive mountain-climbing roguelike deck-builder.
