"""One recipe per sound in AUDIO_PROMPTS.md. Each returns a mono float array."""
import numpy as np
from synth import *  # noqa
import synth as S

D3, F3, A3 = 146.83, 174.61, 220.0
D4, E4, F4, Fs4, G4, A4, B4 = 293.66, 329.63, 349.23, 369.99, 392.0, 440.0, 493.88
D5, E5, F5, Fs5, G5, A5 = 587.33, 659.25, 698.46, 739.99, 783.99, 880.0
D6, Fs6, A6 = 1174.66, 1479.98, 1760.0
D2 = 73.42

R = {}  # key -> (fn, peak)


def rec(key, peak=0.85):
    def deco(fn):
        R[key] = (fn, peak)
        return fn
    return deco


# ------------------------------------------------------------------ cards

@rec("sfx/card_draw", 0.7)
def card_draw(v):
    d = 0.32
    x = paper_swish(0.22 + 0.03 * v, 1500, 7500, 0.45 + 0.05 * v, 0.6)
    x = place(x, wood_knock(700 + 80 * v, 0.08, 0.6) * 0.35, 0.2 + 0.02 * v)
    return x[:int(d * SR)]


@rec("sfx/card_hover", 0.22)
def card_hover(v):
    return paper_swish(0.09, 3000 + 400 * v, 9000, 0.35, 0.8)


@rec("sfx/card_pickup", 0.55)
def card_pickup(v):
    x = wood_knock(1100, 0.05, 0.5) * 0.4
    return place(x, paper_swish(0.14, 2000, 8000, 0.3), 0.012)


@rec("sfx/card_drop_play", 0.9)
def card_drop_play(v):
    x = thump(95, 0.3, 0.05, 0.5, 0.5, 1500)
    x = mix(x, bp(noise(0.3), 700, 3000) * exp_env(0.3, 0.012) * 0.6)
    puff = bp(noise(0.25), 1200, 5000) * hann_env(0.25, 0.2) * 0.25
    return place(x, puff, 0.02)


@rec("sfx/card_reorder", 0.5)
def card_reorder(v):
    d = 0.2
    x = bp(noise(0.15), 1400, 4500) * hann_env(0.15, 0.6 + 0.1 * v)
    x *= 1 + 0.4 * lp(noise(0.15), 120)
    return place(x, wood_knock(1500 + 150 * v, 0.05, 0.7) * 0.5, 0.14)[:int(d * SR)]


@rec("sfx/card_shuffle", 0.65)
def card_shuffle(v):
    out = silence(0.95)
    t = 0.04
    for i in range(28):
        c = bp(noise(0.012), 2500, 9000) * exp_env(0.012, 0.003, 0.0005) * S.RNG.uniform(0.4, 1.0)
        out = place(out, c, t)
        t += 0.016 + 0.006 * S.RNG.uniform()
    out = mix(out, paper_swish(0.55, 2500, 8000, 0.5, 0.3) * 0.25)
    out = place(out, wood_knock(800, 0.06, 0.5) * 0.4, 0.68)
    out = place(out, wood_knock(760, 0.06, 0.5) * 0.35, 0.8)
    return out[:int(0.95 * SR)]


@rec("sfx/trigger_tick", 0.7)
def trigger_tick(v):
    x = marimba(D5, 0.14)
    x = mix(x, modal([D5 * 4.0, D5 * 6.0], [0.05, 0.03], [0.07, 0.04], 0.14))
    return fade(x, 0.0005, 0.02)


@rec("sfx/score_tick", 0.35)
def score_tick(v):
    return modal([2300, 3900], [0.008, 0.005], [1, 0.4], 0.06) + 0.2 * hp(noise(0.06), 3000) * exp_env(0.06, 0.0007, 0)


@rec("sfx/score_mult_hit", 0.9)
def score_mult_hit(v):
    return mix(bell(D5, 0.45, 0.35, 1.2), thump(70, 0.4, 0.08, 0.6, 0.3) * 0.9)


@rec("sfx/momentum_gain", 0.75)
def momentum_gain(v):
    d = 0.65
    w = shaped_noise(d, lambda t: 350 * (1 + 7 * (t / d) ** 1.3), lambda t: 500 + 0 * t, lambda t: np.sin(np.pi * np.clip(t / d, 0, 1)) ** 1.5)
    out = w * 0.6
    for i, f in enumerate([D4, Fs4, A4, D5]):
        out = place(out, karplus(f, 0.45, 0.995, 0.7) * 0.35, 0.08 + 0.09 * i)
    return out[:int(d * SR)]


@rec("sfx/combo_big", 0.9)
def combo_big(v):
    d = 1.3
    out = drum(65, 0.6, 0.2) * 0.8
    out = place(out, bell(D5, 1.2, 0.6) * 0.5, 0.0)
    out = place(out, bell(A5, 1.1, 0.5) * 0.3, 0.05)
    out = place(out, strings([D4, Fs4, A4, D5], 0.9, 0.35, 0.4) * 0.6, 0.0)
    for i in range(9):
        out = place(out, glock(S.RNG.choice([D6, Fs6, A6, D6 * 2]), 0.4) * 0.12, 0.45 + 0.07 * i)
    return reverb(out[:int(d * SR)], 0.5, 0.2)[:int(d * SR)]


@rec("sfx/target_reached", 0.85)
def target_reached(v):
    d = 1.05
    out = horn(A3 * 2, 0.32, 0.04, 0.1, 8, 2400) * 0.8
    out = place(out, horn(D5, 0.7, 0.05, 0.4, 8, 2600), 0.28)
    cym = hp(noise(0.9), 5000) * hann_env(0.9, 0.55) * 0.12
    out = place(out, cym, 0.05)
    return reverb(out, 0.5, 0.2)[:int(d * SR)]


@rec("sfx/target_missed", 0.7)
def target_missed(v):
    d = 1.05
    out = flute(A4, 0.4, attack=0.04, release=0.1)
    out = place(out, flute(F4, 0.6, attack=0.04, release=0.35), 0.36)
    out = place(out, drum(80, 0.4, 0.09, 0.15) * 0.5, 0.36)
    return reverb(out, 0.4, 0.18)[:int(d * SR)]


# ------------------------------------------------------------------ climbing

@rec("sfx/grab_rock", 0.85)
def grab_rock(v):
    d = 0.42
    slap = lp(noise(0.03), 3500 - 300 * v) * exp_env(0.03, 0.005, 0.0005)
    body = thump(140 + 15 * v, 0.1, 0.02, 0.3, 0.2)
    out = mix(slap, body * 0.5)
    scuff = bp(noise(0.14), 900, 3200) * hann_env(0.14, 0.3) * (1 + 0.8 * lp(noise(0.14), 200))
    out = place(out, scuff * 0.35, 0.02)
    sand = grains(0.32, 60, 3000, 9000, (0.001, 0.004), np.linspace(1, 0.1, int(0.32 * SR)))
    out = place(out, sand * 0.12, 0.08)
    return out[:int(d * SR)]


@rec("sfx/ice_axe", 0.9)
def ice_axe(v):
    d = 0.5
    hit = modal([1150 + 60 * v, 2840, 4620, 6900], [0.09, 0.05, 0.03, 0.02], [1, 0.6, 0.35, 0.2], d, 0.02)
    thunk = thump(180, 0.15, 0.025, 0.4, 0.6, 3000)
    crunch = bp(noise(0.06), 2000, 9000) * exp_env(0.06, 0.012)
    chips = grains(0.35, 45, 5000, 12000, (0.002, 0.006), np.linspace(1, 0.1, int(0.35 * SR)))
    out = mix(hit * 0.45, thunk * 0.8, crunch * 0.6)
    return place(out, chips * 0.18, 0.03)[:int(d * SR)]


@rec("sfx/crampon_step", 0.8)
def crampon_step(v):
    d = 0.36
    env = np.exp(-t_axis(0.18) / 0.06)
    crunch = grains(0.18, 900, 700, 5000, (0.002, 0.008), env, 0.5)
    thud = thump(110, 0.15, 0.03, 0.3, 0.4, 1500) * 0.6
    scrape = bp(noise(0.12), 4500, 9000) * hann_env(0.12, 0.3) * 0.15
    out = mix(crunch, thud)
    return place(out, scrape, 0.02 + 0.01 * v)[:int(d * SR)]


@rec("sfx/rope_clip", 0.8)
def rope_clip(v):
    d = 0.42
    out = metal_click(3000 + 200 * v, 0.06, 0.015) * 0.6
    out = place(out, metal_click(4100, 0.08, 0.03), 0.035 + 0.01 * v)
    rustle = bp(noise(0.25), 700, 2500) * hann_env(0.25, 0.3) * (1 + lp(noise(0.25), 80)) * 0.25
    return place(out, rustle, 0.06)[:int(d * SR)]


@rec("sfx/rockfall", 0.9)
def rockfall(v):
    d = 2.0
    out = silence(d)
    t = 0.0
    k = 0
    while t < 1.75:
        dist = t / 1.75
        size = S.RNG.uniform(0.4, 1.0) * (1 - 0.6 * dist)
        f = S.RNG.uniform(160, 420)
        knock = modal([f, f * 2.3, f * 3.9], [0.04, 0.02, 0.012], [1, 0.5, 0.2], 0.12, 0.05)
        clack = lp(noise(0.05), 6000 * (1 - 0.6 * dist) + 800) * exp_env(0.05, 0.006)
        out = place(out, mix(knock * 0.6, clack) * size, t)
        t += S.RNG.uniform(0.03, 0.16) * (1 + dist)
        k += 1
    rumble = lp(brown(d), 180) * hann_env(d, 0.2) * 0.4
    out = mix(out, rumble)
    return reverb(out, 0.9, 0.3, 2500)[:int(d * SR)]


@rec("sfx/ice_crack", 0.9)
def ice_crack(v):
    d = 1.0
    snap = hp(noise(0.02), 1200) * exp_env(0.02, 0.003, 0.0002)
    split = grains(0.35, 220, 2500, 10000, (0.001, 0.004), np.linspace(1, 0.05, int(0.35 * SR)), 0.7)
    t = t_axis(0.9)
    f = 55 + 15 * np.sin(2 * np.pi * 1.7 * t + v) + 8 * lp(noise(0.9), 6)
    groan = np.sin(2 * np.pi * np.cumsum(f) / SR) * hann_env(0.9, 0.35)
    groan = lp(groan + 0.3 * np.sign(groan) * groan ** 2, 600)
    out = mix(snap, split * 0.6)
    out = place(out, groan * 0.5, 0.05)
    out = place(out, modal([2100, 3700, 5300], [0.15, 0.08, 0.05], [0.3, 0.2, 0.1], 0.4), 0.0)
    return reverb(out, 0.8, 0.25)[:int(d * SR)]


@rec("sfx/slip_scrape", 0.85)
def slip_scrape(v):
    d = 0.8
    dur = 0.5
    sk = shaped_noise(dur, lambda t: 2200 - 1500 * t / dur, lambda t: 1500 + 0 * t, lambda t: np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 0.6)
    sk *= np.clip(1 + 1.2 * lp(noise(dur), 70)[:len(sk)], 0.1, 3)
    out = sk * 0.7
    out = place(out, grains(0.55, 70, 2500, 9000, (0.002, 0.006), np.linspace(1, 0.2, int(0.55 * SR))) * 0.5, 0.15)
    gasp = breath(0.22, "in", 0.6)
    out = place(gasp, out, 0.08)
    return out[:int(d * SR)]


@rec("sfx/wind_gust", 0.8)
def wind_gust(v):
    d = 2.5
    centre = smooth_random(d, 3, 350, 900)
    g = lambda t: np.sin(np.pi * np.clip(t / d, 0, 1)) ** (1.4 + 0.3 * v)
    w = shaped_noise(d, centre, lambda t: 700 + 0 * t, g)
    flap = bp(noise(d), 600, 2500) * np.clip(lp(noise(d), 18), 0, None) * hann_env(d, 0.55) * 1.2
    return fade(mix(w, flap * 0.5), 0.05, 0.2)


@rec("sfx/fall_rope_whip", 0.9)
def fall_rope_whip(v):
    d = 2.5
    out = breath(0.25, "in", 0.9)
    rush = shaped_noise(1.15, lambda t: 300 + 900 * t / 1.15, lambda t: 900 + 0 * t, lambda t: (np.clip(t / 1.15, 0, 1)) ** 1.5)
    out = place(out, rush * 3.0, 0.15)
    tt = t_axis(1.0)
    f = 95 * (1 + 0.5 * np.exp(-tt / 0.05))
    ph = 2 * np.pi * np.cumsum(f) / SR
    twang = (np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * np.sin(3.01 * ph)) * np.exp(-tt / 0.25)
    t0 = 1.28
    out = place(out, twang * 0.8, t0)
    out = place(out, thump(70, 0.3, 0.07, 0.5, 0.6) * 0.9, t0)
    out = place(out, creak(0.6, 40, 15, (380, 820, 1500)) * 0.25, t0 + 0.05)
    for i in range(6):
        out = place(out, metal_click(S.RNG.uniform(2500, 4500), 0.07, 0.02) * 0.25, t0 + 0.02 + S.RNG.uniform(0, 0.35))
    sway = bp(noise(1.0), 400, 1600) * hann_env(1.0, 0.3) * 0.12
    out = place(out, sway, t0 + 0.3)
    return out[:int(d * SR)]


@rec("sfx/grip_lost", 0.8)
def grip_lost(v):
    d = 0.62
    out = breath(0.2, "in", 0.8)
    slide = bp(noise(0.25), 900, 2600) * hann_env(0.25, 0.3) * (1 + 0.6 * lp(noise(0.25), 150))
    out = place(out, slide * 0.6, 0.12)
    out = place(out, thump(72, 0.25, 0.06, 0.3, 0.3) * 0.8, 0.34)
    return out[:int(d * SR)]


@rec("sfx/stamina_low_breath", 0.55)
def stamina_low_breath(v):
    d = 4.0
    out = silence(d + 0.6)
    t = 0.0
    while t < d:
        out = place(out, breath(0.55, "in", 0.8), t)
        out = place(out, breath(0.6, "out", 1.0, voiced=0.25, f0=115), t + 0.5)
        t += 1.0 + 0.0 * S.RNG.uniform()
    # Loop: fold the overhang back onto the start.
    over = out[int(d * SR):]
    head = out[:int(d * SR)].copy()
    head[:len(over)] += over
    return head


@rec("sfx/grip_restored", 0.75)
def grip_restored(v):
    d = 0.75
    rub = bp(noise(0.28), 1500, 6000) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 9 * t_axis(0.28)))) * hann_env(0.28, 0.5) * 0.35
    clap = bp(noise(0.05), 800, 4000) * exp_env(0.05, 0.008, 0.0005)
    puff = bp(noise(0.25), 600, 3000) * hann_env(0.25, 0.15) * 0.2
    out = place(rub, clap, 0.3)
    out = place(out, puff, 0.31)
    out = place(out, glass(D5 * 2, 0.35, 0.01) * 0.2, 0.38)
    out = place(out, glass(A5 * 2, 0.4, 0.01) * 0.22, 0.47)
    return out[:int(d * SR)]


@rec("sfx/stamina_restored", 0.7)
def stamina_restored(v):
    d = 0.85
    out = breath(0.5, "out", 1.0, voiced=0.1, f0=110) * 0.8
    out = place(out, strings([D4, Fs4, A4], 0.55, 0.15, 0.3, 2600) * 0.5, 0.3)
    out = place(out, strings([D5], 0.45, 0.1, 0.3, 3000) * 0.25, 0.4)
    return out[:int(d * SR)]


# ------------------------------------------------------------------ map and menu

@rec("sfx/map_hover", 0.18)
def map_hover(v):
    return mix(lp(noise(0.1), 2200) * exp_env(0.1, 0.008, 0.001), 0.3 * paper_swish(0.06, 2000, 6000, 0.3))


@rec("sfx/route_chosen", 0.7)
def route_chosen(v):
    d = 0.62
    dur = 0.42
    pencil = bp(noise(dur), 2500, 7500) * hann_env(dur, 0.5) * np.clip(1 + 1.5 * lp(noise(dur), 300), 0, 3)
    pencil += 0.3 * bp(noise(dur), 300, 900) * hann_env(dur, 0.5)
    return place(pencil * 0.5, wood_knock(900, 0.1, 0.7), 0.46)[:int(d * SR)]


@rec("sfx/trail_footsteps", 0.7)
def trail_footsteps(v):
    d = 3.0
    out = silence(d)
    t = 0.12
    i = 0
    while t < 2.8:
        lvl = 1.0 if t < 2.0 else 1.0 - (t - 2.0) / 0.9
        env = np.exp(-t_axis(0.16) / 0.05)
        step = mix(grains(0.16, 700, 600, 4500, (0.002, 0.007), env, 0.5), thump(90, 0.12, 0.03, 0.2, 0.3) * 0.5)
        out = place(out, step * lvl * (0.9 if i % 2 else 1.0), t)
        jostle = bp(noise(0.12), 400, 1800) * hann_env(0.12, 0.4) * 0.12
        out = place(out, jostle * lvl, t + 0.07)
        if i % 3 == 1:
            out = place(out, metal_click(4200, 0.05, 0.02) * 0.08 * lvl, t + 0.1)
        t += 0.47 + 0.03 * S.RNG.uniform(-1, 1)
        i += 1
    return out[:int(d * SR)]


@rec("sfx/act_change", 0.85)
def act_change(v):
    d = 3.0
    h = horn(D3, 1.6, 0.25, 0.7, 10, 1400) * 0.8
    h = place(h, horn(A3, 1.0, 0.15, 0.6, 10, 1500) * 0.6, 0.55)
    h = echo(h, [0.45, 0.95, 1.5], [0.35, 0.2, 0.1], 1800)
    wind = shaped_noise(d, lambda t: 300 + 300 * t / d, lambda t: 600 + 0 * t, lambda t: np.sin(np.pi * np.clip(t / d, 0, 1)) ** 2) * 0.5
    return fade(mix(h, wind)[:int(d * SR)], 0.01, 0.4)


@rec("sfx/reward_popup", 0.8)
def reward_popup(v):
    d = 0.85
    flap = lp(noise(0.08), 1800) * exp_env(0.08, 0.015) * 0.6
    out = place(flap, lp(noise(0.06), 2200) * exp_env(0.06, 0.012) * 0.4, 0.05)
    for i, f in enumerate([D6, Fs6, A6]):
        out = place(out, glock(f, 0.5) * 0.45, 0.12 + 0.09 * i)
    return reverb(out, 0.35, 0.15)[:int(d * SR)]


@rec("sfx/card_picked", 0.75)
def card_picked(v):
    d = 0.55
    out = paper_swish(0.16, 1800, 7000, 0.6) * 0.6
    out = place(out, thump(120, 0.12, 0.025, 0.2, 0.5, 1200) * 0.6, 0.14)
    out = place(out, glass(D6, 0.35, 0.005) * 0.18, 0.18)
    return out[:int(d * SR)]


@rec("sfx/coins", 0.75)
def coins(v):
    d = 0.62
    out = silence(d)
    for i in range(4 + v):
        out = place(out, coin(dur=0.4) * S.RNG.uniform(0.4, 1.0), 0.01 + S.RNG.uniform(0, 0.2) + 0.03 * i)
    return out[:int(d * SR)]


@rec("sfx/buy", 0.8)
def buy(v):
    d = 0.75
    out = silence(d)
    for i in range(3):
        out = place(out, coin(dur=0.25) * 0.5, 0.0 + 0.05 * i)
    out = place(out, thump(150, 0.08, 0.02, 0.2, 0.5, 2000) * 0.3, 0.0)
    slide = bp(noise(0.2), 500, 2500) * hann_env(0.2, 0.5) * 0.35
    out = place(out, slide, 0.18)
    out = place(out, bell(D6, 0.6, 0.35) * 0.4, 0.38)
    return out[:int(d * SR)]


@rec("sfx/ui_hover", 0.2)
def ui_hover(v):
    return wood_knock(1900, 0.05, 0.4)


@rec("sfx/ui_click", 0.6)
def ui_click(v):
    return mix(wood_knock(1300, 0.12, 1.0), metal_click(3600, 0.05, 0.006) * 0.15)


@rec("sfx/ui_back", 0.5)
def ui_back(v):
    out = wood_knock(800, 0.08, 0.7)
    return place(out, paper_swish(0.12, 1800, 6500, 0.3) * 0.5, 0.03)[:int(0.16 * SR)]


@rec("sfx/ui_slider_tick", 0.25)
def ui_slider_tick(v):
    return metal_click(4400, 0.04, 0.004)


@rec("sfx/ui_save", 0.7)
def ui_save(v):
    d = 0.62
    out = thump(90, 0.25, 0.05, 0.3, 0.7, 900)
    out = place(out, metal_click(2600, 0.12, 0.04) * 0.7, 0.16)
    out = place(out, metal_click(3300, 0.08, 0.02) * 0.4, 0.19)
    return out[:int(d * SR)]


# ------------------------------------------------------------------ story and polish sounds

@rec("sfx/page_turn", 0.6)
def page_turn(v):
    d = 0.42
    x = paper_swish(0.36, 1200, 7000, 0.45 + 0.1 * v, 0.7)
    x = mix(x, grains(0.36, 40, 3000, 9000, (0.001, 0.003), hann_env(0.36, 0.5)) * 0.25)
    return x[:int(d * SR)]


@rec("sfx/tin_lid_open", 0.8)
def tin_lid_open(v):
    d = 0.65
    out = creak(0.35, 60, 140, (1300, 2700, 4100), 0.4) * 0.35
    clunk = modal([620, 1490, 2610, 3900], [0.08, 0.05, 0.03, 0.02], [1, 0.6, 0.4, 0.2], 0.3, 0.01)
    out = place(out, mix(clunk * 0.7, thump(200, 0.15, 0.02, 0.2, 0.3, 2500) * 0.3), 0.33)
    return out[:int(d * SR)]


@rec("sfx/ink_reveal", 0.6)
def ink_reveal(v):
    d = 1.25
    whisper = bp(noise(d), 2000, 7000) * hann_env(d, 0.4) * 0.25
    out = whisper
    for i, f in enumerate([D6, Fs6, A6]):
        out = place(out, glass(f, 0.7, 0.04) * 0.35, 0.18 + 0.22 * i)
    return reverb(out, 0.7, 0.35)[:int(d * SR)]


@rec("sfx/watch_tick", 0.6)
def watch_tick(v):
    d = 2.0
    out = silence(d)
    for i in range(4):
        f = 4200 if i % 2 == 0 else 3700
        out = place(out, metal_click(f, 0.08, 0.012) * (0.9 if i % 2 == 0 else 0.75), 0.15 + 0.45 * i)
    return out[:int(d * SR)]


@rec("sfx/inn_door", 0.85)
def inn_door(v):
    d = 1.25
    out = creak(0.6, 25, 55, (240, 520, 980), 0.35) * 0.5
    out = place(out, thump(65, 0.35, 0.09, 0.3, 0.6, 700), 0.62)
    out = place(out, bell(2 * D5 * 1.5, 0.6, 0.25, 0.8) * 0.3, 0.64)
    return reverb(out, 0.4, 0.15)[:int(d * SR)]


@rec("sfx/event_open", 0.75)
def event_open(v):
    d = 0.75
    out = thump(110, 0.18, 0.035, 0.2, 0.7, 1200) * 0.7
    out = place(out, paper_swish(0.12, 1500, 6000, 0.3) * 0.4, 0.0)
    out = place(out, karplus(A4, 0.4, 0.994, 0.6) * 0.5, 0.18)
    out = place(out, karplus(D5, 0.5, 0.995, 0.6) * 0.5, 0.32)
    return out[:int(d * SR)]


@rec("sfx/gamble_win", 0.75)
def gamble_win(v):
    d = 0.85
    out = silence(d)
    for i, f in enumerate([D5, Fs5, A5]):
        out = place(out, mix(karplus(f, 0.5, 0.996, 0.9), karplus(f * 1.003, 0.5, 0.996, 0.9)) * 0.5, 0.06 * i)
    return reverb(out, 0.35, 0.15)[:int(d * SR)]


@rec("sfx/gamble_lose", 0.7)
def gamble_lose(v):
    d = 0.85
    out = flute(A4, 0.3, attack=0.03, release=0.08)
    out = place(out, flute(E4, 0.45, attack=0.03, release=0.3), 0.27)
    out = place(out, drum(75, 0.4, 0.1, 0.12) * 0.5, 0.27)
    return reverb(out, 0.35, 0.15)[:int(d * SR)]


@rec("sfx/card_upgrade", 0.85)
def card_upgrade(v):
    d = 0.95
    out = thump(120, 0.2, 0.04, 0.3, 0.7, 1500) * 0.8
    out = place(out, bell(D5 * 2, 0.6, 0.3, 1.3) * 0.4, 0.01)
    out = place(out, glock(D6, 0.4) * 0.35, 0.3)
    out = place(out, glock(A6, 0.5) * 0.35, 0.42)
    return reverb(out, 0.3, 0.12)[:int(d * SR)]


@rec("sfx/unlock_reveal", 0.8)
def unlock_reveal(v):
    d = 1.45
    crack = mix(grains(0.08, 600, 1000, 6000, (0.001, 0.004), None, 0.5), thump(200, 0.06, 0.01, 0.2, 0.6, 3000) * 0.5)
    out = crack * 0.7
    out = place(out, paper_swish(0.38, 900, 6000, 0.5, 0.8) * 0.5, 0.08)
    for i, f in enumerate([D5, Fs5, A5, D6]):
        out = place(out, bell(f, 0.8, 0.45) * 0.3, 0.42 + 0.13 * i)
    out = place(out, strings([D4, A4, D5], 0.8, 0.2, 0.4) * 0.3, 0.45)
    return reverb(out, 0.5, 0.2)[:int(d * SR)]


@rec("sfx/hazard_warded", 0.85)
def hazard_warded(v):
    d = 0.65
    tt = t_axis(0.35)
    f = 120 * (1 + 0.4 * np.exp(-tt / 0.03))
    ph = 2 * np.pi * np.cumsum(f) / SR
    twang = (np.sin(ph) + 0.4 * np.sin(2 * ph)) * np.exp(-tt / 0.09)
    out = mix(twang * 0.6, thump(85, 0.2, 0.04, 0.3, 0.5) * 0.7)
    out = place(out, bell(A5, 0.5, 0.3) * 0.45, 0.1)
    return out[:int(d * SR)]


@rec("sfx/crux_reveal", 0.9)
def crux_reveal(v):
    d = 1.45
    out = drum(52, 1.0, 0.35, 0.3)
    out = place(out, horn(D2 * 2, 1.3, 0.4, 0.5, 10, 900) * 0.55, 0.05)
    return reverb(out, 0.8, 0.25, 2500)[:int(d * SR)]


@rec("sfx/top_out", 0.75)
def top_out(v):
    d = 0.75
    haul = bp(noise(0.25), 300, 1800) * hann_env(0.25, 0.5) * 0.5
    out = mix(haul, thump(90, 0.15, 0.03, 0.2, 0.4) * 0.4)
    out = place(out, breath(0.3, "out", 0.6, 0.15, 125), 0.12)
    out = place(out, strum([D4, A4, D5, Fs5], 0.4, 0.012) * 0.3, 0.3)
    out = place(out, strum([A3 * 2, E5, A5], 0.4, 0.012) * 0.3, 0.45)
    return out[:int(d * SR)]


@rec("sfx/sale_stamp", 0.85)
def sale_stamp(v):
    return thump(140, 0.4, 0.035, 0.15, 0.8, 1100)


@rec("sfx/biscuit_bell", 0.65)
def biscuit_bell(v):
    d = 1.0
    out = silence(d)
    for j, t0 in enumerate([0.0, 0.42]):
        for k in range(3):
            out = place(out, bell(1850 + 30 * j, 0.5, 0.18, 1.2) * (0.8 - 0.2 * k), t0 + 0.045 * k + 0.01 * S.RNG.uniform())
    return out[:int(d * SR)]


@rec("sfx/gerald_squeak", 0.65)
def gerald_squeak(v):
    d = 0.42
    out = silence(d)
    n = 2 if v == 1 else 1
    for i in range(n):
        dur = 0.12 if n == 2 else 0.18
        t = t_axis(dur)
        f = 2600 + 1600 * np.sin(np.pi * t / dur) ** 0.7 + 300 * v
        ph = 2 * np.pi * np.cumsum(f) / SR
        chirp = (np.sin(ph) + 0.3 * np.sin(2 * ph) + 0.1 * np.sin(3 * ph)) * hann_env(dur, 0.25)
        chirp += bp(noise(dur), 3000, 7000) * hann_env(dur, 0.2) * 0.12
        out = place(out, chirp, 0.02 + 0.15 * i)
    return out[:int(d * SR)]


@rec("sfx/pause_in", 0.35)
def pause_in(v):
    d = 0.26
    out = wood_knock(600, 0.08, 0.6)
    w = shaped_noise(0.22, lambda t: 2500 - 1800 * t / 0.22, lambda t: 1200 + 0 * t, lambda t: np.sin(np.pi * np.clip(t / 0.22, 0, 1)))
    return place(out, w * 0.4, 0.02)[:int(d * SR)]


@rec("sfx/pause_out", 0.35)
def pause_out(v):
    d = 0.26
    out = wood_knock(750, 0.08, 0.6)
    w = shaped_noise(0.22, lambda t: 700 + 1800 * t / 0.22, lambda t: 1200 + 0 * t, lambda t: np.sin(np.pi * np.clip(t / 0.22, 0, 1)))
    return place(out, w * 0.4, 0.02)[:int(d * SR)]


@rec("sfx/gust_soft", 0.45)
def gust_soft(v):
    d = 1.8
    w = shaped_noise(d, smooth_random(d, 2, 500, 1100), lambda t: 900 + 0 * t, lambda t: np.sin(np.pi * np.clip(t / d, 0, 1)) ** 2)
    return fade(w, 0.05, 0.2)


# ------------------------------------------------------------------ v0.3 climb (25 Dec 2026)
# Orange's ask: a real click and a ching when a card fires, rising in pitch
# with each card in a turn (the screen pitches these up along a scale), and
# a sound for every new mechanic. All in D, like the rest of the game.

@rec("sfx/card_ching", 0.9)
def card_ching(v):
    """A card firing: a crisp chip click, then a bright ching that rings."""
    d = 0.6
    click = metal_click(5200 + 300 * v, 0.03, 0.006) * 0.55
    clack = modal([2850, 4400, 6100], [0.012, 0.008, 0.005], [1, 0.6, 0.35], 0.05) * 0.5
    ching = bell(D6, 0.55, 0.22, 1.4) * 0.55
    sparkle = mix(glass(D6 * 2, 0.4, 0.002) * 0.12, glass(A6, 0.45, 0.002) * 0.1)
    out = mix(click, clack)
    out = place(out, ching, 0.006)
    out = place(out, sparkle, 0.012)
    return out[:int(d * SR)]


@rec("sfx/score_tick", 0.42)
def score_tick_v03(v):
    """One part of a move's count: a short poker-chip clack, high and dry."""
    x = modal([3100, 4700, 6600], [0.010, 0.007, 0.004], [1, 0.55, 0.3], 0.07, 0.01)
    x = mix(x, hp(noise(0.07), 4000) * exp_env(0.07, 0.0009, 0) * 0.35)
    return mix(x, thump(420, 0.05, 0.008, 0.2, 0.0) * 0.25)


@rec("sfx/score_mult_hit", 0.9)
def score_mult_hit_v03(v):
    """A multiplier in the count: a hard metal ching over a low knock."""
    d = 0.7
    ring = bell(A5, 0.6, 0.28, 1.5) * 0.7
    hi = glass(A6, 0.5, 0.002) * 0.18
    knock = thump(110, 0.18, 0.03, 0.5, 0.4, 2500) * 0.6
    return place(mix(knock, metal_click(4800, 0.04, 0.01) * 0.5), mix(ring, hi), 0.004)[:int(d * SR)]


@rec("sfx/terrain_bonus", 0.8)
def terrain_bonus(v):
    """The move matches the rock (x1.5): a stone knock and a quick shimmer up."""
    d = 0.7
    out = wood_knock(520, 0.12, 0.5) * 0.6
    for i, f in enumerate([D5, Fs5, A5, D6]):
        out = place(out, glock(f, 0.35) * (0.22 + 0.04 * i), 0.03 + 0.035 * i)
    sweep = shaped_noise(0.35, lambda t: 2500 + 9000 * t, lambda t: 1500 + 0 * t, lambda t: np.sin(np.pi * np.clip(t / 0.35, 0, 1)))
    return place(out, sweep * 0.12, 0.02)[:int(d * SR)]


@rec("sfx/gear_clink", 0.7)
def gear_clink(v):
    """A piece of gear firing: two carabiners knocking together."""
    out = metal_click(3600 + 250 * v, 0.07, 0.025) * 0.7
    return place(out, metal_click(2700 + 150 * v, 0.09, 0.035) * 0.55, 0.028)[:int(0.18 * SR)]


@rec("sfx/metres_land", 0.95)
def metres_land(v):
    """The count lands and Jeff moves up: a deep thock with a rush upward."""
    d = 0.75
    rush = shaped_noise(0.28, lambda t: 400 + 3500 * (t / 0.28) ** 1.5, lambda t: 700 + 0 * t, lambda t: (t / 0.28) ** 2)
    out = rush * 0.35
    hit = mix(thump(62, 0.45, 0.11, 0.7, 0.35, 900), thump(130, 0.2, 0.04, 0.3, 0.2) * 0.4)
    out = place(out, hit, 0.26)
    out = place(out, bell(D5, 0.4, 0.2, 0.8) * 0.18, 0.27)
    return out[:int(d * SR)]


@rec("sfx/grab_crimp", 0.75)
def grab_crimp(v):
    """Fingertips on a thin edge: a tight chalky tick and a little scrape."""
    d = 0.3
    tick = modal([2300 + 200 * v, 3700, 5200], [0.012, 0.008, 0.005], [1, 0.5, 0.3], 0.06, 0.02)
    chalk = bp(noise(0.12), 2500, 8000) * hann_env(0.12, 0.2) * 0.35
    return place(mix(tick * 0.7, thump(190, 0.08, 0.015, 0.2, 0.3) * 0.4), chalk, 0.01)[:int(d * SR)]


@rec("sfx/grab_dyno", 0.9)
def grab_dyno(v):
    """A dyno: a whoosh up through the air, then a hard slap on the catch."""
    d = 0.65
    whoosh = shaped_noise(0.32, lambda t: 300 + 2600 * (t / 0.32), lambda t: 500 + 0 * t, lambda t: np.sin(np.pi * np.clip(t / 0.32, 0, 1)) ** 1.2)
    out = whoosh * 0.55
    slap = mix(lp(noise(0.04), 4000) * exp_env(0.04, 0.004, 0.0003), thump(120, 0.14, 0.025, 0.4, 0.3) * 0.7)
    out = place(out, slap, 0.3)
    swing = bp(noise(0.2), 600, 2000) * hann_env(0.2, 0.3) * 0.2
    return place(out, swing, 0.34)[:int(d * SR)]


@rec("sfx/brace_set", 0.8)
def brace_set(v):
    """Bracing: a carabiner clip, the rope pulled tight, a low settle."""
    d = 0.55
    out = metal_click(3300, 0.06, 0.02) * 0.6
    out = place(out, metal_click(4300, 0.08, 0.03) * 0.5, 0.04)
    tight = creak(0.18, 50, 90, (300, 700, 1400), 0.2) * 0.35
    out = place(out, tight, 0.08)
    return place(out, thump(75, 0.25, 0.06, 0.3, 0.3, 900) * 0.6, 0.12)[:int(d * SR)]


@rec("sfx/brace_block", 0.9)
def brace_block(v):
    """Brace soaks up a hit: a heavy shield clang that rings out."""
    d = 0.9
    clang = modal([380, 913, 1520, 2470, 3300], [0.35, 0.22, 0.14, 0.09, 0.05], [1, 0.7, 0.5, 0.3, 0.2], d, 0.01)
    out = mix(clang * 0.55, thump(70, 0.35, 0.08, 0.5, 0.5, 1500) * 0.8)
    out = place(out, bell(A4, 0.7, 0.4) * 0.25, 0.01)
    return reverb(out, 0.35, 0.15)[:int(d * SR)]


@rec("sfx/pace_up", 0.7)
def pace_up(v):
    """Pace: a quick upward whoosh with two rising plucks."""
    d = 0.5
    w = shaped_noise(0.3, lambda t: 600 + 4000 * (t / 0.3), lambda t: 600 + 0 * t, lambda t: np.sin(np.pi * np.clip(t / 0.3, 0, 1)))
    out = w * 0.4
    out = place(out, karplus(A4, 0.3, 0.994, 0.7) * 0.4, 0.06)
    return place(out, karplus(D5, 0.35, 0.995, 0.75) * 0.45, 0.15)[:int(d * SR)]


@rec("sfx/flow_up", 0.55)
def flow_up(v):
    """Flow rising between moves: a soft rising two-note marimba."""
    out = marimba(Fs5, 0.2) * 0.6
    return place(out, marimba(A5, 0.25) * 0.7, 0.07)[:int(0.35 * SR)]


@rec("sfx/turn_end", 0.85)
def turn_end(v):
    """End turn: the mountain's move. A low drum and a short swell."""
    d = 0.9
    out = drum(55, 0.8, 0.25, 0.35)
    swell = lp(noise(0.6), 900) * ar_env(0.6, 0.35, 0.2, 2.0) * 0.4
    out = place(out, swell, 0.0)
    return place(out, horn(D2 * 2, 0.6, 0.15, 0.35, 8, 700) * 0.25, 0.05)[:int(d * SR)]


@rec("sfx/fingertips", 0.85)
def fingertips(v):
    """Fingertips: two heartbeats, a scrape, and a tight held note."""
    d = 1.5
    out = silence(d)
    for i in range(2):
        out = place(out, thump(55, 0.18, 0.05, 0.2, 0.1) * 0.9, 0.05 + 0.38 * i)
        out = place(out, thump(48, 0.16, 0.045, 0.2, 0.1) * 0.6, 0.2 + 0.38 * i)
    scrape = bp(noise(0.4), 1500, 6000) * hann_env(0.4, 0.15) * (1 + 0.8 * lp(noise(0.4), 60)) * 0.35
    out = place(out, scrape, 0.12)
    out = place(out, strings([D4, G4, A4], 0.9, 0.15, 0.4, 1800) * 0.35, 0.55)
    return reverb(out, 0.4, 0.15)[:int(d * SR)]


@rec("sfx/hint_show", 0.6)
def hint_show(v):
    """The route hint lights up: three soft rising marimba notes."""
    out = silence(0.6)
    for i, f in enumerate([D5, Fs5, A5]):
        out = place(out, marimba(f, 0.3) * 0.55, 0.06 * i)
    return out


@rec("sfx/above_enter", 0.85)
def above_enter(v):
    """Climbing on above the summit: wind rising and a far horn."""
    d = 2.0
    wind = shaped_noise(d, lambda t: 300 + 500 * np.sin(np.pi * t / d), lambda t: 400 + 0 * t, lambda t: np.sin(np.pi * np.clip(t / d, 0, 1)) ** 1.5)
    out = wind * 0.5
    out = place(out, horn(D4, 1.4, 0.4, 0.6, 8, 1200) * 0.4, 0.3)
    out = place(out, horn(A4, 1.0, 0.3, 0.5, 8, 1300) * 0.3, 0.8)
    return reverb(out, 0.8, 0.25, 2500)[:int(d * SR)]


@rec("sfx/chain_peak", 0.85)
def chain_peak(v):
    """Four or more cards in one turn: a bright flourish over the ching."""
    d = 0.9
    out = silence(d)
    for i, f in enumerate([D6, Fs6, A6, D6 * 2]):
        out = place(out, glock(f, 0.5) * (0.25 + 0.05 * i), 0.04 * i)
    cym = hp(noise(0.7), 6000) * hann_env(0.7, 0.2) * 0.12
    return reverb(place(out, cym, 0.0), 0.4, 0.18)[:int(d * SR)]
