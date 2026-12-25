"""Mixes a listenable sampler of the v0.3 climb's sounds, timed as the pitch
screen plays them: two turns of cards (the ching rising one scale step per
card, the count's clicks and chings following it), the mountain's turn with
Brace blocking, Fingertips, and a top-out. Climbing music underneath, low.

Run: python3 audio_source/sampler_v03_climb.py OUT.mp3
"""
import os
import subprocess
import sys

import numpy as np
import soundfile as sf
from scipy.signal import resample

ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "godot_project", "assets", "audio")
SR = 44100
SCALE = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]


def load(name):
    for cand in (name, name + "_01"):
        for ext in ("ogg", "mp3", "wav"):
            p = os.path.join(ROOT, cand + "." + ext)
            if os.path.exists(p):
                wav = "/tmp/_samp.wav"
                subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", p, "-ac", "1", "-ar", str(SR), wav], check=True)
                x, _ = sf.read(wav)
                return x
    raise FileNotFoundError(name)


CACHE = {}


def snd(name, pitch=1.0, db=0.0):
    if name not in CACHE:
        CACHE[name] = load(name)
    x = CACHE[name]
    if pitch != 1.0:
        x = resample(x, max(1, int(len(x) / pitch)))  # faster = higher, as Godot's pitch_scale
    return x * 10 ** (db / 20)


def chain_pitch(n):
    return 2 ** (SCALE[min(n, len(SCALE) - 1)] / 12)


class Mix:
    def __init__(self, dur):
        self.buf = np.zeros(int(dur * SR))

    def at(self, t, x):
        i = int(t * SR)
        j = min(len(self.buf), i + len(x))
        self.buf[i:j] += x[:j - i]


def move(m, t, chain, steps, tag="jug", flow_add=False):
    """A move card: drop and ching, then its count, then it lands."""
    cp = chain_pitch(chain)
    m.at(t, snd("sfx/card_drop_play", 1.0, -8))
    m.at(t, snd("sfx/card_ching", cp, -2))
    if chain == 3:
        m.at(t, snd("sfx/chain_peak", 1.0, -4))
    tt = t + 0.12
    for k, s in enumerate(steps):
        up = cp * (1 + 0.06 * k)
        if s == "x":
            m.at(tt, snd("sfx/score_mult_hit", up, -6))
        elif s == "band":
            m.at(tt, snd("sfx/terrain_bonus", cp, -4))
        elif s == "gear":
            m.at(tt, snd("sfx/gear_clink", up, -5))
        else:
            m.at(tt, snd("sfx/score_tick", up, -4))
        tt += 0.09
    m.at(tt, snd("sfx/metres_land", 1.0, -3))
    m.at(tt, snd({"crimp": "sfx/grab_crimp", "dyno": "sfx/grab_dyno"}.get(tag, "sfx/grab_rock"), 1.0, -3))
    if flow_add:
        m.at(tt + 0.05, snd("sfx/flow_up", cp, -6))
    return tt + 0.55


def skill(m, t, chain, name):
    m.at(t, snd("sfx/card_drop_play", 1.0, -8))
    m.at(t, snd("sfx/card_ching", chain_pitch(chain), -2))
    if chain == 3:
        m.at(t, snd("sfx/chain_peak", 1.0, -4))
    m.at(t + 0.05, snd(name, 1.0, -3))
    return t + 0.7


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "v03_climb_sampler.mp3"
    m = Mix(22.0)
    t = 0.4
    m.at(t, snd("sfx/hint_show", 1.0, -5))
    t += 0.9
    # Turn 1: Flash (crimp, matches the band), Chalk Up (Brace), Pull Up, Dyno.
    t = move(m, t, 0, ["=", "gear", "band"], "crimp", flow_add=True)
    t = skill(m, t, 1, "sfx/brace_set")
    t = move(m, t, 2, ["=", "+", "gear", "x", "x"], "jug")
    t = move(m, t, 3, ["=", "gear", "x", "band", "x"], "dyno")
    t += 0.3
    # The mountain's turn: Brace takes most of the rockfall.
    m.at(t, snd("sfx/turn_end", 1.0, -4))
    m.at(t, snd("sfx/rockfall", 1.0, -3))
    m.at(t + 0.15, snd("sfx/brace_block", 1.0, -7))
    m.at(t + 0.2, snd("sfx/grip_lost", 1.0, -3))
    t += 1.6
    m.at(t, snd("sfx/card_shuffle", 1.0, -10))
    t += 0.8
    # Turn 2: five cards, Pace, the chain climbing up the scale.
    t = skill(m, t, 0, "sfx/pace_up")
    t = move(m, t, 1, ["=", "+", "gear", "x"], "jug")
    t = move(m, t, 2, ["=", "+", "gear", "band", "x"], "crimp")
    t = move(m, t, 3, ["=", "+", "gear", "x", "x"], "jug")
    t = move(m, t, 4, ["=", "+", "+", "gear", "band", "x", "x"], "dyno")
    m.at(t - 0.4, snd("sfx/combo_big", 1.0, -4))
    t += 0.6
    m.at(t, snd("sfx/top_out", 1.0, -2))
    m.at(t + 0.1, snd("sfx/target_reached", 1.0, -3))
    t += 1.6
    # Fingertips, and the climb above the summit, as a coda.
    m.at(t, snd("sfx/fingertips", 1.0, -2))
    t += 1.8
    m.at(t, snd("sfx/above_enter", 1.0, -3))
    t += 2.2
    m.buf = m.buf[:int(t * SR)]
    music = snd("music/climb_act1", 1.0, -20)
    n = min(len(music), len(m.buf))
    bed = np.zeros(len(m.buf))
    bed[:n] = music[:n]
    fade = np.linspace(1, 0, int(1.5 * SR))
    bed[-len(fade):] *= fade
    x = m.buf + bed
    x = x / max(1e-9, np.max(np.abs(x))) * 0.92
    sf.write("/tmp/_sampler.wav", x.astype(np.float32), SR)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", "/tmp/_sampler.wav", "-b:a", "192k", out], check=True)
    print(out, "%.1f s" % (len(x) / SR))


if __name__ == "__main__":
    main()
