"""Ambience loops: stereo, seamless."""
import os, sys, subprocess, zlib
import numpy as np, soundfile as sf
sys.path.insert(0, os.path.dirname(__file__))
import synth as S
from synth import *  # noqa

XF = 4.0


def wind_layer(dur, centre_lo, centre_hi, width, gain_lo, gain_hi, rate=0.12, crate=0.08):
    c = smooth_random(dur, crate, centre_lo, centre_hi)
    g = smooth_random(dur, rate, gain_lo, gain_hi)
    L = shaped_noise(dur, c, lambda t: width + 0 * t, lambda t: np.clip(g(t), 0, None))
    R = shaped_noise(dur, c, lambda t: width + 0 * t, lambda t: np.clip(g(t), 0, None))
    return L, R


def pan(x, p):
    """p in -1..1."""
    a = (p + 1) * np.pi / 4
    return x * np.cos(a), x * np.sin(a)


def add(st, x, at, p):
    L, R = pan(x, p)
    st[0] = place(st[0], L, at)
    st[1] = place(st[1], R, at)
    return st


def bird(kind):
    if kind == 0:  # rising whistles
        out = silence(0.8)
        for i in range(S.RNG.integers(2, 4)):
            d = 0.13
            t = t_axis(d)
            f = np.linspace(2400, 3600, len(t)) * S.RNG.uniform(0.9, 1.1)
            out = place(out, np.sin(2 * np.pi * np.cumsum(f) / SR) * hann_env(d, 0.4), 0.2 * i)
        return out
    if kind == 1:  # trill
        d = S.RNG.uniform(0.4, 0.7)
        t = t_axis(d)
        f = 4200 * S.RNG.uniform(0.9, 1.1) * (1 + 0.05 * np.sin(2 * np.pi * 3 * t))
        am = (0.5 + 0.5 * np.sin(2 * np.pi * 24 * t)) ** 2
        return np.sin(2 * np.pi * np.cumsum(f) / SR) * am * hann_env(d, 0.3)
    # two-note call
    out = silence(0.7)
    f1 = S.RNG.uniform(2900, 3400)
    for i, f in enumerate([f1, f1 * 0.8]):
        d = 0.18
        t = t_axis(d)
        ff = f * (1 - 0.06 * t / d)
        out = place(out, (np.sin(2 * np.pi * np.cumsum(ff) / SR) + 0.2 * np.sin(4 * np.pi * np.cumsum(ff) / SR)) * hann_env(d, 0.3), 0.26 * i)
    return out


def forest(dur):
    L, R = wind_layer(dur, 2200, 4200, 2500, 0.25, 1.0, 0.1)
    L2, R2 = wind_layer(dur, 500, 900, 600, 0.2, 0.6, 0.1)
    st = [L + 0.6 * L2, R + 0.6 * R2]
    stream = bp(pink(dur), 350, 2600) * (1 + 0.35 * lp(noise(dur), 9))
    bubbles = grains(dur, 35, 700, 2400, (0.004, 0.012), None, 0.7)
    sl, sr = pan(stream * 0.35 + bubbles * 0.25, -0.5)
    st = [st[0] + sl * 0.5, st[1] + sr * 0.5]
    for _ in range(26):
        b = bird(S.RNG.integers(0, 3))
        b = reverb(lp(b, S.RNG.uniform(5000, 9000)), 0.6, 0.35)
        st = add(st, b * S.RNG.uniform(0.04, 0.12), S.RNG.uniform(1, dur - 2), S.RNG.uniform(-0.9, 0.9))
    for _ in range(3):
        st = add(st, creak(0.9, 12, 22, (260, 620, 1100), 0.4) * 0.15, S.RNG.uniform(3, dur - 3), S.RNG.uniform(-0.7, 0.7))
    return st


def glacier(dur):
    L, R = wind_layer(dur, 220, 650, 500, 0.5, 1.0, 0.08)
    H, H2 = wind_layer(dur, 1800, 3500, 2000, 0.05, 0.25, 0.15)
    st = [L + H, R + H2]
    for _ in range(5):
        d = S.RNG.uniform(1.5, 2.5)
        t = t_axis(d)
        f = S.RNG.uniform(45, 70) + 10 * np.sin(2 * np.pi * S.RNG.uniform(0.8, 1.6) * t)
        g = np.sin(2 * np.pi * np.cumsum(f) / SR)
        g = lp(g + 0.4 * g ** 3, 400) * hann_env(d, 0.4)
        st = add(st, reverb(g, 1.0, 0.4, 1500) * 0.25, S.RNG.uniform(2, dur - 4), S.RNG.uniform(-0.6, 0.6))
    for _ in range(4):
        snap = mix(hp(noise(0.02), 1500) * exp_env(0.02, 0.003, 0.0002), grains(0.3, 150, 2000, 7000, (0.001, 0.004), np.linspace(1, 0.05, int(0.3 * SR))) * 0.5)
        snap = reverb(lp(snap, 3500), 1.4, 0.6, 2500)
        st = add(st, snap * 0.18, S.RNG.uniform(2, dur - 4), S.RNG.uniform(-0.9, 0.9))
    return st


def ridge(dur):
    L, R = wind_layer(dur, 350, 1100, 900, 0.4, 1.0, 0.22, 0.12)
    howl_c = smooth_random(dur, 0.1, 480, 1050)
    howl_g = smooth_random(dur, 0.18, 0.0, 1.0)
    hl = shaped_noise(dur, howl_c, lambda t: 45 + 0 * t, lambda t: np.clip(howl_g(t), 0, None) ** 2)
    hr = shaped_noise(dur, lambda t: howl_c(t) * 1.06, lambda t: 45 + 0 * t, lambda t: np.clip(howl_g(t), 0, None) ** 2)
    k = 3.5
    st = [L + k * hl, R + k * hr]
    for _ in range(9):
        d = S.RNG.uniform(0.8, 1.6)
        flap = bp(noise(d), 500, 2500) * np.clip(lp(noise(d), 16) * 3, 0, None) * hann_env(d, 0.5)
        st = add(st, flap * 0.25, S.RNG.uniform(1, dur - 3), S.RNG.uniform(-0.6, 0.6))
    return st


def snow(dur):
    base = lp(pink(dur), 1100) * 0.6
    L, R = wind_layer(dur, 300, 700, 500, 0.15, 0.45, 0.07)
    ticks_l = grains(dur, 18, 3000, 8000, (0.001, 0.003), None, 0.8) * 0.12
    ticks_r = grains(dur, 18, 3000, 8000, (0.001, 0.003), None, 0.8) * 0.12
    b2 = lp(pink(dur), 1100) * 0.6
    return [base + L + ticks_l, b2 + R + ticks_r]


def storm(dur):
    L, R = wind_layer(dur, 300, 1400, 1400, 0.45, 1.0, 0.3, 0.15)
    rumble_l = lp(brown(dur), 140) * 0.6
    rumble_r = lp(brown(dur), 140) * 0.6
    gust = smooth_random(dur, 0.25, 0.3, 1.0)
    ge = np.clip(gust(t_axis(dur)), 0.1, 1.2)
    pel_l = grains(dur, 500, 2000, 8000, (0.001, 0.004), ge, 0.6) * 0.25
    pel_r = grains(dur, 500, 2000, 8000, (0.001, 0.004), ge, 0.6) * 0.25
    return [L + rumble_l + pel_l, R + rumble_r + pel_r]


ITEMS = {
    "ambience/amb_act1_forest": (forest, 90),
    "ambience/amb_act2_glacier": (glacier, 90),
    "ambience/amb_act3_ridge": (ridge, 90),
    "ambience/weather_snow": (snow, 60),
    "ambience/weather_storm": (storm, 60),
}

if __name__ == "__main__":
    repo = sys.argv[1]
    only = sys.argv[2:]
    TARGET = {}
    for l in open(os.path.join(os.path.dirname(__file__), "placeholder_rms.txt")):
        k, r, pk = l.split()
        if r != "none":
            TARGET[k] = float(r)
    for key, (fn, dur) in ITEMS.items():
        if only and key not in only:
            continue
        S.seed(zlib.crc32(key.encode()))
        st = fn(dur + XF)
        st = [loopify(np.asarray(c[:int((dur + XF) * SR)]), XF) for c in st]
        x = np.stack(st, 1)
        x -= x.mean(0)
        rms = np.sqrt(np.mean(x ** 2)) + 1e-9
        x *= TARGET.get(key, 0.05) / rms
        if np.max(np.abs(x)) > 0.95:
            x *= 0.95 / np.max(np.abs(x))
        wav = "/tmp/sfx_wav/" + key.split("/")[1] + ".wav"
        sf.write(wav, x.astype(np.float32), SR, subtype="PCM_16")
        out = os.path.join(repo, "godot_project/assets/audio", key + ".ogg")
        os.makedirs(os.path.dirname(out), exist_ok=True)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "5", out], check=True)
        print(key, "%.1fs" % (len(x) / SR), "peak %.2f" % np.max(np.abs(x)))
