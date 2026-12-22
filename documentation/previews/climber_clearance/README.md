# Climber clearance (22 Dec 2026)

Whole climbs from seed 2, one per act, made with
`scripts/debug/climb_tour.gd` (close-ups every half second, left to right,
top to bottom). `before_*` is main before this change, `after_*` is with it.
`after_act1_climb.mp4` is the Act I climb as it plays.

Checked with `scripts/debug/climb_clearance.gd -- --seeds=1,2,3 --ridge --limbs`
over 104 climbs: the body inside rock went from 32.5% of samples to 0.1%,
and hands, knees or feet inside rock to under 0.1% of posed frames.
