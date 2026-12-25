class_name PlaceholderSynth
extends RefCounted
## Makes the stand-in sounds that play until a real file is dropped into
## res://assets/audio/ (see documentation/AUDIO_PROMPTS.md). Everything is
## built in code at 22 kHz mono, so the repo carries no placeholder files and
## a real file with the same name simply wins.
##
## Music placeholders are short bar-aligned chord loops in D, so crossfades
## and per-act changes can be heard; sounds are little beeps, thumps and
## noise bursts with roughly the right shape and length.

const RATE := 22050

## Placeholder variants per sound (real files are counted by AudioManager).
const VARIANTS := {
	"sfx/card_draw": 3, "sfx/card_hover": 2, "sfx/card_reorder": 2,
	"sfx/grab_rock": 3, "sfx/ice_axe": 3, "sfx/crampon_step": 3, "sfx/rope_clip": 2,
	"sfx/pullup_grunt": 3, "sfx/rockfall": 2, "sfx/ice_crack": 2, "sfx/slip_scrape": 2,
	"sfx/wind_gust": 2, "sfx/coins": 2,
	"sfx/page_turn": 2, "sfx/gerald_squeak": 2,
	"sfx/card_ching": 2, "sfx/gear_clink": 2, "sfx/grab_crimp": 2,
}

## key -> [root midi note, mode, bpm, style]. Modes: maj, dor, min.
const MUSIC := {
	"music/menu_theme": [50, "maj", 72, "pad"],
	"music/map_act1_lower_slopes": [50, "maj", 84, "pad"],
	"music/map_act2_glacier": [50, "dor", 76, "pad"],
	"music/map_act3_summit_ridge": [50, "min", 70, "pad"],
	"music/climb_act1": [50, "maj", 96, "pulse"],
	"music/climb_act2": [50, "dor", 100, "pulse"],
	"music/climb_act3": [50, "min", 104, "pulse"],
	"music/challenge_act1": [50, "min", 112, "tense"],
	"music/challenge_act2": [50, "min", 116, "tense"],
	"music/challenge_act3": [50, "min", 120, "tense"],
	"music/rest_camp": [50, "maj", 66, "pad"],
	# Polish item 10 (23 Dec 2026): slots for Orange's soundtrack.
	"music/story_juniper_house": [50, "maj", 60, "pad"],
	"music/sent_down_inn": [50, "dor", 68, "pad"],
	"music/trader_prue": [50, "maj", 92, "pulse"],
}


## Returns null when there is no placeholder for [param key].
static func make(key: String, variant: int = 0) -> AudioStream:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) + variant * 7919
	var p := 1.0 + 0.07 * variant  # each variant a little higher
	if MUSIC.has(key):
		return _music(key, rng)
	match key:
		"music/summit_reached":
			return _sting([62, 66, 69, 74], 0.22, 3.0, false)
		"music/run_failed":
			return _sting([62, 60, 57, 53], 0.35, 3.0, true)
	if key.begins_with("ambience/"):
		return _ambience(key, rng)
	var b := PackedFloat32Array()
	var loop := false
	match key:
		"sfx/card_draw":
			_noise(b, rng, 0.0, 0.18, 0.45, 0.35 * p, "decay")
		"sfx/card_hover":
			_noise(b, rng, 0.0, 0.06, 0.15, 0.5 * p, "decay")
		"sfx/card_pickup":
			_noise(b, rng, 0.0, 0.1, 0.35, 0.4, "decay")
			_tone(b, 0.0, 0.05, 900.0, 0.12)
		"sfx/card_drop_play":
			_tone(b, 0.0, 0.18, 120.0, 0.7, 55.0)
			_noise(b, rng, 0.0, 0.12, 0.4, 0.15, "decay")
		"sfx/card_reorder":
			_noise(b, rng, 0.0, 0.12, 0.3, 0.25 * p, "decay")
			_tone(b, 0.1, 0.04, 1400.0 * p, 0.2)
		"sfx/card_shuffle":
			for i in 7:
				_noise(b, rng, i * 0.1, 0.12, 0.3, 0.35, "decay")
		"sfx/trigger_tick":
			_tone(b, 0.0, 0.12, 587.0, 0.55)
			_tone(b, 0.0, 0.08, 1174.0, 0.2)
		"sfx/score_tick":
			_tone(b, 0.0, 0.05, 1600.0, 0.25)
		"sfx/score_mult_hit":
			_tone(b, 0.0, 0.4, 880.0, 0.45)
			_tone(b, 0.0, 0.4, 1320.0, 0.25)
			_tone(b, 0.0, 0.15, 90.0, 0.7, 50.0)
		"sfx/momentum_gain":
			_noise(b, rng, 0.0, 0.55, 0.25, 0.1, "swell")
			for i in 4:
				_tone(b, 0.08 + i * 0.08, 0.2, [440.0, 554.0, 659.0, 880.0][i], 0.3)
		"sfx/combo_big":
			for i in 5:
				_tone(b, i * 0.07, 0.9, [587.0, 740.0, 880.0, 1175.0, 1480.0][i], 0.28)
			_tone(b, 0.0, 0.3, 80.0, 0.7, 45.0)
		"sfx/target_reached":
			_tone(b, 0.0, 0.35, 587.0, 0.45)
			_tone(b, 0.25, 0.7, 880.0, 0.45)
		"sfx/target_missed":
			_tone(b, 0.0, 0.35, 440.0, 0.4)
			_tone(b, 0.3, 0.6, 330.0, 0.4)
		"sfx/grab_rock":
			_noise(b, rng, 0.0, 0.15, 0.55, 0.3 * p, "decay")
			_tone(b, 0.0, 0.1, 150.0 * p, 0.45, 90.0)
		"sfx/ice_axe":
			_tone(b, 0.0, 0.14, 2200.0 * p, 0.3)
			_noise(b, rng, 0.0, 0.2, 0.4, 0.8, "decay")
			_tone(b, 0.0, 0.08, 180.0, 0.4, 100.0)
		"sfx/crampon_step":
			_noise(b, rng, 0.0, 0.22, 0.5, 0.65 * p, "decay")
		"sfx/rope_clip":
			_tone(b, 0.0, 0.05, 3000.0 * p, 0.3)
			_tone(b, 0.05, 0.06, 2400.0 * p, 0.3)
			_noise(b, rng, 0.05, 0.25, 0.15, 0.2, "decay")
		"sfx/pullup_grunt":
			_tone(b, 0.0, 0.35, 170.0 * p, 0.35, 120.0 * p)
			_noise(b, rng, 0.0, 0.3, 0.2, 0.1, "decay")
		"sfx/rockfall":
			for i in 12:
				_noise(b, rng, rng.randf() * 1.6, 0.15, 0.5 * (1.0 - i / 14.0), 0.2, "decay")
				_tone(b, rng.randf() * 1.6, 0.1, rng.randf_range(90.0, 200.0), 0.3, 60.0)
		"sfx/ice_crack":
			_tone(b, 0.0, 0.25, 1500.0 * p, 0.35, 400.0)
			_noise(b, rng, 0.0, 0.5, 0.5, 0.6, "decay")
			_tone(b, 0.05, 0.6, 70.0, 0.4, 50.0)
		"sfx/slip_scrape":
			_noise(b, rng, 0.0, 0.7, 0.5, 0.45 * p, "swell")
		"sfx/wind_gust":
			_noise(b, rng, 0.0, 2.2, 0.45, 0.04 * p, "swell")
		"sfx/fall_rope_whip":
			_noise(b, rng, 0.0, 1.5, 0.35, 0.08, "rise")
			_tone(b, 1.5, 0.5, 300.0, 0.6, 70.0)
			_noise(b, rng, 1.5, 0.6, 0.4, 0.3, "decay")
		"sfx/grip_lost":
			_tone(b, 0.0, 0.45, 400.0, 0.4, 200.0)
			_noise(b, rng, 0.0, 0.25, 0.3, 0.3, "decay")
		"sfx/stamina_low_breath":
			loop = true
			_noise(b, rng, 0.0, 0.9, 0.18, 0.12, "swell")
			_noise(b, rng, 1.1, 1.2, 0.14, 0.09, "swell")
			_pad_to(b, 2.8)
		"sfx/grip_restored":
			_noise(b, rng, 0.0, 0.2, 0.3, 0.3, "decay")
			_tone(b, 0.15, 0.3, 659.0, 0.3)
			_tone(b, 0.25, 0.4, 988.0, 0.3)
		"sfx/stamina_restored":
			_noise(b, rng, 0.0, 0.4, 0.2, 0.1, "decay")
			for f in [294.0, 370.0, 440.0]:
				_tone(b, 0.2, 0.6, f, 0.22)
		"sfx/map_hover":
			_noise(b, rng, 0.0, 0.04, 0.12, 0.5, "decay")
		"sfx/route_chosen":
			_noise(b, rng, 0.0, 0.4, 0.3, 0.6, "flat")
			_tone(b, 0.4, 0.08, 500.0, 0.35)
		"sfx/trail_footsteps":
			for i in 5:
				_noise(b, rng, i * 0.45, 0.2, 0.35 * (1.0 - i * 0.12), 0.35, "decay")
		"sfx/act_change":
			_noise(b, rng, 0.0, 2.6, 0.2, 0.05, "swell")
			_tone(b, 0.2, 2.4, 147.0, 0.35, -1.0, "swell")
			_tone(b, 0.2, 2.4, 294.0, 0.15, -1.0, "swell")
		"sfx/reward_popup":
			_noise(b, rng, 0.0, 0.1, 0.25, 0.2, "decay")
			for i in 3:
				_tone(b, 0.08 + i * 0.1, 0.4, [784.0, 988.0, 1175.0][i], 0.3)
		"sfx/card_picked":
			_noise(b, rng, 0.0, 0.15, 0.3, 0.35, "decay")
			_tone(b, 0.12, 0.3, 1046.0, 0.25)
		"sfx/coins":
			for i in 5:
				_tone(b, i * 0.07 + rng.randf() * 0.03, 0.15, rng.randf_range(2500.0, 4000.0) * p, 0.18)
		"sfx/buy":
			for i in 3:
				_tone(b, i * 0.06, 0.12, rng.randf_range(2600.0, 3800.0), 0.18)
			_tone(b, 0.25, 0.45, 1318.0, 0.3)
		"sfx/ui_hover":
			_tone(b, 0.0, 0.03, 1200.0, 0.08)
		"sfx/ui_click":
			_tone(b, 0.0, 0.06, 700.0, 0.3)
			_noise(b, rng, 0.0, 0.03, 0.2, 0.5, "decay")
		"sfx/ui_back":
			_tone(b, 0.0, 0.1, 450.0, 0.3, 350.0)
		"sfx/ui_slider_tick":
			_tone(b, 0.0, 0.02, 2000.0, 0.12)
		"sfx/ui_save":
			_tone(b, 0.0, 0.2, 140.0, 0.5, 80.0)
			_tone(b, 0.2, 0.05, 2200.0, 0.25)
		# Polish item 5 (23 Dec 2026).
		"sfx/page_turn":
			_noise(b, rng, 0.0, 0.32, 0.35, 0.55 * p, "swell")
		"sfx/tin_lid_open":
			_tone(b, 0.0, 0.12, 1900.0, 0.25, 1500.0)
			_noise(b, rng, 0.0, 0.15, 0.3, 0.7, "decay")
			_tone(b, 0.1, 0.3, 620.0, 0.2)
		"sfx/ink_reveal":
			_noise(b, rng, 0.0, 1.0, 0.12, 0.08, "swell")
			for i in 3:
				_tone(b, 0.2 + i * 0.22, 0.6, [587.0, 740.0, 880.0][i], 0.12)
		"sfx/watch_tick":
			for i in 4:
				_tone(b, i * 0.5, 0.03, 3200.0, 0.3)
				_tone(b, i * 0.5 + 0.25, 0.03, 2600.0, 0.22)
		"sfx/inn_door":
			_tone(b, 0.0, 0.5, 260.0, 0.25, 180.0)
			_tone(b, 0.5, 0.15, 90.0, 0.6, 50.0)
			_tone(b, 0.6, 0.5, 1568.0, 0.18)
		"sfx/event_open":
			_noise(b, rng, 0.0, 0.25, 0.25, 0.4, "decay")
			_tone(b, 0.05, 0.6, 440.0, 0.2)
			_tone(b, 0.12, 0.6, 659.0, 0.18)
		"sfx/gamble_win":
			for i in 3:
				_tone(b, i * 0.09, 0.45, [659.0, 880.0, 1318.0][i], 0.3)
		"sfx/gamble_lose":
			_tone(b, 0.0, 0.3, 330.0, 0.35, 300.0)
			_tone(b, 0.25, 0.5, 247.0, 0.35, 220.0)
			_tone(b, 0.25, 0.2, 80.0, 0.4, 50.0)
		"sfx/card_upgrade":
			_tone(b, 0.0, 0.12, 220.0, 0.6, 110.0)
			_tone(b, 0.0, 0.6, 1760.0, 0.25)
			for i in 3:
				_tone(b, 0.15 + i * 0.08, 0.5, [880.0, 1108.0, 1318.0][i], 0.22)
		"sfx/unlock_reveal":
			_noise(b, rng, 0.0, 0.6, 0.15, 0.1, "swell")
			for i in 4:
				_tone(b, 0.2 + i * 0.1, 0.9, [587.0, 740.0, 880.0, 1175.0][i], 0.22)
		"sfx/hazard_warded":
			_tone(b, 0.0, 0.08, 160.0, 0.6, 90.0)
			_tone(b, 0.04, 0.5, 1318.0, 0.28)
			_tone(b, 0.04, 0.5, 1976.0, 0.14)
		"sfx/crux_reveal":
			_tone(b, 0.0, 0.8, 73.0, 0.7, 55.0)
			_noise(b, rng, 0.0, 0.6, 0.2, 0.05, "decay")
			_tone(b, 0.2, 1.0, 147.0, 0.25, -1.0, "swell")
		"sfx/top_out":
			_noise(b, rng, 0.0, 0.2, 0.3, 0.3, "decay")
			_tone(b, 0.05, 0.4, 587.0, 0.3)
			_tone(b, 0.15, 0.5, 880.0, 0.3)
		"sfx/sale_stamp":
			_tone(b, 0.0, 0.12, 110.0, 0.6, 60.0)
			_noise(b, rng, 0.0, 0.1, 0.35, 0.5, "decay")
		"sfx/biscuit_bell":
			_tone(b, 0.0, 0.9, 1046.0, 0.3)
			_tone(b, 0.0, 0.9, 2093.0, 0.1)
			_tone(b, 0.22, 0.8, 1046.0, 0.2)
		"sfx/biscuit_bray":
			_tone(b, 0.0, 0.4, 520.0, 0.3, 380.0)
			_tone(b, 0.4, 0.5, 300.0, 0.3, 240.0)
			_tone(b, 0.9, 0.4, 500.0, 0.25, 360.0)
		"sfx/gerald_squeak":
			_tone(b, 0.0, 0.12, 2300.0 * p, 0.25, 2800.0 * p)
			_tone(b, 0.15, 0.1, 2500.0 * p, 0.2, 2100.0 * p)
		"sfx/pause_in":
			_tone(b, 0.0, 0.2, 520.0, 0.25, 390.0)
		"sfx/pause_out":
			_tone(b, 0.0, 0.2, 390.0, 0.25, 520.0)
		"sfx/gust_soft":
			_noise(b, rng, 0.0, 1.6, 0.3, 0.035, "swell")
		# v0.3 climb sounds (cloud-made files ship; these are only fallbacks).
		"sfx/card_ching", "sfx/hint_show", "sfx/chain_peak", "sfx/flow_up":
			_tone(b, 0.0, 0.03, 3200.0, 0.2)
			_tone(b, 0.005, 0.35, 1174.7 * p, 0.35)
		"sfx/terrain_bonus", "sfx/gear_clink", "sfx/pace_up":
			_tone(b, 0.0, 0.12, 2200.0 * p, 0.25)
			_tone(b, 0.06, 0.2, 1480.0, 0.2)
		"sfx/metres_land", "sfx/turn_end", "sfx/brace_block", "sfx/brace_set":
			_tone(b, 0.0, 0.3, 110.0, 0.6, 55.0)
			_noise(b, rng, 0.0, 0.15, 0.3, 0.2, "decay")
		"sfx/grab_crimp", "sfx/grab_dyno":
			_noise(b, rng, 0.0, 0.12, 0.4, 0.4 * p, "decay")
		"sfx/fingertips", "sfx/above_enter":
			_noise(b, rng, 0.0, 1.0, 0.3, 0.05, "swell")
			_tone(b, 0.3, 0.7, 293.7, 0.2)
		"sfx/speech_blip":
			for i in 4:
				_tone(b, i * 0.07, 0.06, rng.randf_range(220.0, 330.0), 0.18)
		_:
			return null
	return _to_wav(b, loop)


# ---- Building blocks --------------------------------------------------------------------

static func _ensure(b: PackedFloat32Array, end_s: float) -> void:
	var n := int(end_s * RATE) + 1
	if b.size() < n:
		b.resize(n)  # new samples are 0.0


static func _pad_to(b: PackedFloat32Array, seconds: float) -> void:
	_ensure(b, seconds)


## A sine (with one soft overtone), optionally gliding to [param f_end].
## env: "decay" (pluck), "swell" (rise then fall), "flat".
static func _tone(b: PackedFloat32Array, start: float, dur: float, f: float, amp: float, f_end: float = -1.0, env: String = "decay") -> void:
	_ensure(b, start + dur)
	var s0 := int(start * RATE)
	var n := int(dur * RATE)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		var freq := f if f_end < 0.0 else lerpf(f, f_end, t)
		phase += TAU * freq / RATE
		var e := _env(t, env)
		b[s0 + i] += amp * e * (sin(phase) + 0.25 * sin(phase * 2.0))


## Filtered white noise. lp: 0..1, lower = darker.
static func _noise(b: PackedFloat32Array, rng: RandomNumberGenerator, start: float, dur: float, amp: float, lp: float, env: String) -> void:
	_ensure(b, start + dur)
	var s0 := int(start * RATE)
	var n := int(dur * RATE)
	var y := 0.0
	for i in n:
		y += lp * (rng.randf_range(-1.0, 1.0) - y)
		b[s0 + i] += amp * _env(float(i) / n, env) * y * (1.0 / sqrt(maxf(lp, 0.02)))


static func _env(t: float, env: String) -> float:
	var attack := minf(t * 40.0, 1.0)
	match env:
		"swell":
			return sin(PI * t)
		"rise":
			return t * t
		"flat":
			return attack * minf((1.0 - t) * 20.0, 1.0)
	return attack * pow(1.0 - t, 3.0)


static func _midi(n: float) -> float:
	return 440.0 * pow(2.0, (n - 69.0) / 12.0)


static func _music(key: String, rng: RandomNumberGenerator) -> AudioStream:
	var spec: Array = MUSIC[key]
	var root: int = spec[0]
	var mode: String = spec[1]
	var bpm: float = spec[2]
	var style: String = spec[3]
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	# Chord roots in semitones above the key's root, one per bar.
	var prog: Array = [0, 7, 9, 5] if mode == "maj" else ([0, 10, 3, 10] if mode == "dor" else [0, 8, 3, 10])
	var minor_third := mode != "maj"
	var b := PackedFloat32Array()
	_ensure(b, bar * 4.0)
	for c in 4:
		var r: int = root + int(prog[c])
		var third := 3 if (minor_third and c != 1 and c != 3) or (not minor_third and c == 2) else 4
		var notes := [r, r + third, r + 7]
		for nn in notes:
			_tone(b, c * bar, bar, _midi(nn), 0.07, -1.0, "swell")
		var steps := 8 if style != "pad" else 4
		for s in steps:
			var t := c * bar + s * bar / steps
			var nn2: int = notes[s % 3] + 12
			_tone(b, t, bar / steps * 1.5, _midi(nn2), 0.06 if style == "pad" else 0.09)
		if style != "pad":
			for q in 4:
				_tone(b, c * bar + q * beat, 0.18, 90.0, 0.35, 45.0)
		if style == "tense":
			for q in 8:
				_noise(b, rng, c * bar + q * beat / 2.0, 0.05, 0.12, 0.7, "decay")
	b.resize(int(bar * 4.0 * RATE))
	return _to_wav(b, true)


static func _sting(notes: Array, step: float, length: float, falling: bool) -> AudioStream:
	var b := PackedFloat32Array()
	for i in notes.size():
		_tone(b, i * step, length - i * step, _midi(notes[i]), 0.16, -1.0, "decay")
	if falling:
		_tone(b, 0.0, 0.4, 70.0, 0.4, 45.0)
	_pad_to(b, length)
	return _to_wav(b, false)


static func _ambience(key: String, rng: RandomNumberGenerator) -> AudioStream:
	var b := PackedFloat32Array()
	var length := 8.0
	var fade := 0.5
	match key:
		"ambience/amb_act1_forest":
			_noise(b, rng, 0.0, length + fade, 0.05, 0.05, "flat")
			for i in 6:
				var t := rng.randf_range(0.2, length - 0.4)
				var f := rng.randf_range(2600.0, 3400.0)
				_tone(b, t, 0.08, f, 0.05, f * 1.2)
				_tone(b, t + 0.12, 0.08, f, 0.04, f * 1.25)
		"ambience/amb_act2_glacier":
			_noise(b, rng, 0.0, length + fade, 0.08, 0.025, "flat")
			_tone(b, 3.0, 0.8, 60.0, 0.05, 45.0)
		"ambience/amb_act3_ridge":
			_noise(b, rng, 0.0, length + fade, 0.08, 0.06, "flat")
			_noise(b, rng, 1.0, 3.0, 0.12, 0.08, "swell")
			_noise(b, rng, 5.0, 2.5, 0.1, 0.1, "swell")
		"ambience/weather_snow":
			_noise(b, rng, 0.0, length + fade, 0.04, 0.3, "flat")
		"ambience/weather_storm":
			_noise(b, rng, 0.0, length + fade, 0.1, 0.1, "flat")
			_noise(b, rng, 0.5, 3.5, 0.15, 0.12, "swell")
			_noise(b, rng, 4.2, 3.5, 0.15, 0.12, "swell")
		_:
			return null
	# Fold the tail over the start so the loop has no seam.
	_ensure(b, length + fade)
	var n := int(length * RATE)
	var f_n := int(fade * RATE)
	for i in f_n:
		var t := float(i) / f_n
		b[i] = b[i] * t + b[n + i] * (1.0 - t)
	b.resize(n)
	return _to_wav(b, true)


static func _to_wav(b: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(b.size() * 2)
	for i in b.size():
		bytes.encode_s16(i * 2, int(clampf(b[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = b.size()
	return w
