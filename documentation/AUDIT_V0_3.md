# Project audit summary (24 Dec 2026)

Full audit: Claude Doc "Summit Tally project audit, December 2026". This is the short version for the repo.

- v0.2 (update/v0.2 at 1e027f8) is the playable game: automatic climb, 3D route map, 17 events, Prue, story, voices, adaptive act music, kits and Grade ladders, Daily Climb and challenge routes (Stages 8 and 9 landed after the audit was written).
- v0.3 starts here: the turn-based pitch rules, 37 cards, 13 gear and a first climbing screen (documentation/V0_3_PITCH.md).
- Balance findings (150 simulated runs per build): Iron Grip blocks about 70% of the mountain's damage, the others 25 to 45%; Long Haul's Pace pays too late because pitches last about 2.2 turns; new players block 23% and stall in Act II.

First five tasks: 1 branch and checkpoint (this PR); 2 put the pitch into the run; 3 make every turn clear (outcome on End turn, two-turn serac warning, guided first pitch); 4 balance dashboard and tested fixes; 5 style guide and art/music samples (branch claude/v03-style-samples).
