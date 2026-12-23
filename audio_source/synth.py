"""Small sound synthesis kit for Summit Tally's sound effects.

Everything is made from noise, sines and simple physical models, so the
sounds carry no third-party licence.
"""
import numpy as np
from scipy import signal

SR = 44100
RNG = np.random.default_rng(7)


def seed(s):
    global RNG
    RNG = np.random.default_rng(s)


def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def silence(dur):
    return np.zeros(int(dur * SR))


def noise(dur):
    return RNG.standard_normal(int(dur * SR))


def pink(dur):
    n = int(dur * SR)
    w = np.fft.rfft(RNG.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    f[0] = f[1]
    w /= np.sqrt(f)
    x = np.fft.irfft(w, n)
    return x / (np.std(x) + 1e-9)


def brown(dur):
    n = int(dur * SR)
    w = np.fft.rfft(RNG.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    f[0] = f[1]
    w /= f
    x = np.fft.irfft(w, n)
    return x / (np.std(x) + 1e-9)


def bp(x, lo, hi, order=2):
    hi = min(hi, SR / 2 * 0.95)
    sos = signal.butter(order, [lo, hi], btype="band", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def lp(x, fc, order=2):
    sos = signal.butter(order, min(fc, SR / 2 * 0.95), btype="low", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def hp(x, fc, order=2):
    sos = signal.butter(order, fc, btype="high", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def norm(x, peak=0.9):
    m = np.max(np.abs(x)) + 1e-9
    return x / m * peak


def exp_env(dur, tau, attack=0.002):
    t = t_axis(dur)
    e = np.exp(-t / tau)
    a = int(attack * SR)
    if a > 0:
        e[:a] *= np.linspace(0, 1, a)
    return e


def ar_env(dur, attack, release, shape=2.0):
    """Rise over attack seconds, then fall to zero by the end."""
    n = int(dur * SR)
    a = max(1, int(attack * SR))
    e = np.ones(n)
    e[:a] = np.linspace(0, 1, a) ** shape
    r = max(1, int(release * SR))
    r = min(r, n - a) if n - a > 0 else 1
    e[n - r:] *= np.linspace(1, 0, r) ** shape
    return e


def hann_env(dur, skew=0.5):
    """A smooth bump peaking at skew (0..1) of the way through."""
    t = np.linspace(0, 1, int(dur * SR))
    out = np.where(t < skew, np.sin(np.pi / 2 * t / max(skew, 1e-6)) ** 2,
                   np.cos(np.pi / 2 * (t - skew) / max(1 - skew, 1e-6)) ** 2)
    return out


def place(dst, src, at):
    """Adds src into dst starting at time at (seconds), growing dst if needed."""
    i = int(at * SR)
    end = i + len(src)
    if end > len(dst):
        dst = np.concatenate([dst, np.zeros(end - len(dst))])
    dst[i:end] += src
    return dst


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def fade(x, fin=0.002, fout=0.01):
    x = x.copy()
    a = min(len(x), int(fin * SR))
    b = min(len(x), int(fout * SR))
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.linspace(1, 0, b)
    return x


# ---------------------------------------------------------------- resonators

def modal(freqs, decays, amps, dur, detune=0.0):
    t = t_axis(dur)
    out = np.zeros_like(t)
    for f, d, a in zip(freqs, decays, amps):
        f = f * (1 + detune * RNG.uniform(-1, 1))
        ph = RNG.uniform(0, 2 * np.pi)
        out += a * np.sin(2 * np.pi * f * t + ph) * np.exp(-t / d)
    return out


def wood_knock(f0=900, dur=0.12, bright=1.0):
    """A dry wooden knock: a few inharmonic partials and a soft transient."""
    ratios = [1.0, 2.57, 4.1, 6.3]
    freqs = [f0 * r for r in ratios]
    decays = [0.035, 0.018, 0.010, 0.006]
    amps = [1.0, 0.55 * bright, 0.3 * bright, 0.15 * bright]
    body = modal(freqs, decays, amps, dur, detune=0.01)
    click = lp(noise(dur), 5000) * exp_env(dur, 0.002, 0.0)
    return fade(body + 0.35 * click)


def marimba(f0, dur=0.35, bright=1.0):
    freqs = [f0, f0 * 3.93, f0 * 9.2]
    decays = [0.18, 0.05, 0.015]
    amps = [1.0, 0.25 * bright, 0.08 * bright]
    body = modal(freqs, decays, amps, dur)
    click = bp(noise(dur), 1500, 6000) * exp_env(dur, 0.0015, 0.0)
    return fade(body + 0.08 * click)


def bell(f0, dur=1.5, decay=0.8, bright=1.0):
    """A small brass bell: church-bell-like partial ratios."""
    ratios = [0.5, 1.0, 1.19, 1.5, 2.0, 2.52, 3.0, 4.07]
    amps = [0.35, 1.0, 0.5, 0.35, 0.45 * bright, 0.25 * bright, 0.15 * bright, 0.1 * bright]
    decays = [decay * 1.4, decay, decay * 0.7, decay * 0.6, decay * 0.45, decay * 0.35, decay * 0.25, decay * 0.18]
    x = modal([f0 * r for r in ratios], decays, amps, dur, detune=0.002)
    strike = hp(noise(dur), 3000) * exp_env(dur, 0.002, 0.0) * 0.15
    return fade(x + strike, 0.001, 0.05)


def glock(f0, dur=0.9):
    x = modal([f0, f0 * 2.76, f0 * 5.4], [0.5, 0.12, 0.04], [1.0, 0.3, 0.12], dur)
    return fade(x, 0.001, 0.05)


def glass(f0, dur=1.0, attack=0.03):
    t = t_axis(dur)
    x = np.sin(2 * np.pi * f0 * t) + 0.25 * np.sin(2 * np.pi * f0 * 2.01 * t) + 0.08 * np.sin(2 * np.pi * f0 * 3.02 * t)
    return fade(x * exp_env(dur, dur * 0.35, attack), 0.001, 0.05)


def metal_click(f0=3200, dur=0.06, ring=0.02):
    ratios = [1.0, 1.73, 2.61, 3.4]
    x = modal([f0 * r for r in ratios], [ring, ring * 0.7, ring * 0.5, ring * 0.3], [1, 0.6, 0.4, 0.25], dur, detune=0.03)
    click = hp(noise(dur), 4000) * exp_env(dur, 0.0008, 0.0)
    return fade(x + 0.5 * click)


def coin(f0=None, dur=0.45):
    f0 = f0 or RNG.uniform(2600, 4200)
    ratios = [1.0, 1.47, 2.09, 2.76, 3.53]
    x = modal([f0 * r for r in ratios], [0.25, 0.18, 0.12, 0.08, 0.05], [1, 0.7, 0.5, 0.35, 0.2], dur, detune=0.01)
    return fade(x + 0.3 * hp(noise(dur), 5000) * exp_env(dur, 0.001, 0.0))


def thump(f0=80, dur=0.25, tau=0.06, drop=0.4, noise_amt=0.3, noise_lp=1200):
    t = t_axis(dur)
    f = f0 * (1 + drop * np.exp(-t / 0.02))
    ph = 2 * np.pi * np.cumsum(f) / SR
    body = np.sin(ph) * np.exp(-t / tau)
    n = lp(noise(dur), noise_lp) * exp_env(dur, tau * 0.25, 0.0)
    return fade(body + noise_amt * n)


def drum(f0=70, dur=0.6, tau=0.18, skin=0.25):
    t = t_axis(dur)
    f = f0 * (1 + 0.6 * np.exp(-t / 0.03))
    ph = 2 * np.pi * np.cumsum(f) / SR
    body = np.sin(ph) * np.exp(-t / tau) + 0.3 * np.sin(1.6 * ph) * np.exp(-t / (tau * 0.5))
    hit = bp(noise(dur), 200, 2500) * exp_env(dur, 0.012, 0.0)
    return fade(body + skin * hit)


def karplus(f0, dur=1.0, damp=0.996, bright=0.5):
    n = int(dur * SR)
    p = int(SR / f0)
    buf = RNG.uniform(-1, 1, p)
    if bright < 1.0:
        buf = lp(buf, 800 + 9000 * bright, 1)
    out = np.zeros(n)
    for i in range(n):
        out[i] = buf[i % p]
        nxt = buf[(i + 1) % p]
        buf[i % p] = damp * 0.5 * (buf[i % p] + nxt)
    return fade(out, 0.0005, 0.03)


def strum(freqs, dur=1.2, gap=0.018, damp=0.997, bright=0.55):
    out = np.zeros(int(dur * SR) + int(gap * len(freqs) * SR) + 10)
    for i, f in enumerate(freqs):
        out = place(out, karplus(f, dur, damp, bright) * (0.9 - 0.05 * i), i * gap)
    return out


def flute(f0, dur, vibrato=5.0, depth=0.006, breath=0.12, attack=0.06, release=0.12, f1=None):
    t = t_axis(dur)
    f = np.full_like(t, f0) if f1 is None else np.linspace(f0, f1, len(t))
    f = f * (1 + depth * np.sin(2 * np.pi * vibrato * t) * np.clip(t / 0.25, 0, 1))
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = np.sin(ph) + 0.18 * np.sin(2 * ph) + 0.06 * np.sin(3 * ph)
    air = bp(noise(dur), f0 * 0.8, f0 * 4) * breath
    return (tone + air) * ar_env(dur, attack, release, 1.5)


def horn(f0, dur, attack=0.12, release=0.4, harmonics=8, cutoff=1800, vibrato=4.5):
    t = t_axis(dur)
    f = f0 * (1 + 0.004 * np.sin(2 * np.pi * vibrato * t) * np.clip((t - 0.2) / 0.3, 0, 1))
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.zeros_like(t)
    for k in range(1, harmonics + 1):
        x += np.sin(k * ph) / k ** 1.1
    # Brighter as it swells, like a real horn.
    env = ar_env(dur, attack, release, 1.6)
    bright = lp(x, cutoff)
    dark = lp(x, cutoff * 0.35)
    return (dark * (1 - env) + bright * env) * env


def strings(freqs, dur, attack=0.35, release=0.5, cutoff=2200):
    t = t_axis(dur)
    x = np.zeros_like(t)
    for f in freqs:
        for d in (-0.004, 0.0, 0.005):
            ff = f * (1 + d) * (1 + 0.003 * np.sin(2 * np.pi * 5.2 * t + RNG.uniform(0, 6)))
            ph = 2 * np.pi * np.cumsum(ff) / SR
            saw = 2 * ((ph / (2 * np.pi)) % 1.0) - 1
            x += saw
    x = lp(x, cutoff, 2)
    return x * ar_env(dur, attack, release, 1.5) / len(freqs)


# ---------------------------------------------------------------- textures

def grains(dur, rate, f_lo, f_hi, gdur=(0.002, 0.01), amp_env=None, amp_jitter=0.6):
    """Sparse tiny filtered clicks (sand, gravel, chips)."""
    out = np.zeros(int(dur * SR))
    count = RNG.poisson(rate * dur)
    for _ in range(count):
        at = RNG.uniform(0, dur)
        gd = RNG.uniform(*gdur)
        g = bp(noise(gd + 0.01), f_lo, f_hi) * exp_env(gd + 0.01, gd * 0.4, 0.0003)
        a = 1 - amp_jitter * RNG.uniform()
        if amp_env is not None:
            a *= amp_env[min(len(amp_env) - 1, int(at * SR))]
        out = place(out, g * a, at)
    return out[:int(dur * SR)]


def paper_swish(dur=0.2, lo=1800, hi=7000, skew=0.4, rough=0.5):
    x = bp(noise(dur), lo, hi)
    e = hann_env(dur, skew)
    r = 1 + rough * lp(noise(dur), 60)
    return x * e * np.clip(r, 0.2, 2)


def shaped_noise(dur, centre, width, gain, base=None, nfft=2048):
    """Noise whose spectrum follows a band moving over time.

    centre, width, gain: callables of t (array, seconds) returning Hz, Hz, linear.
    """
    x = base if base is not None else noise(dur + nfft / SR)
    f, tt, Z = signal.stft(x, fs=SR, nperseg=nfft, noverlap=nfft * 3 // 4)
    c = np.asarray(centre(tt))[None, :]
    w = np.asarray(width(tt))[None, :]
    g = np.asarray(gain(tt))[None, :]
    F = f[:, None]
    shape = np.exp(-0.5 * ((np.log(F + 20) - np.log(c)) / (np.log(1 + w / c))) ** 2)
    _, y = signal.istft(Z * shape * g, fs=SR, nperseg=nfft, noverlap=nfft * 3 // 4)
    return y[:int(dur * SR)]


def smooth_random(dur, rate_hz, lo, hi, seed_off=0):
    """A slow random curve between lo and hi, as a function usable by shaped_noise."""
    n = max(4, int(dur * rate_hz) + 4)
    pts = RNG.uniform(lo, hi, n)
    xs = np.linspace(0, dur, n)

    def f(t):
        from scipy.interpolate import CubicSpline
        return np.clip(CubicSpline(xs, pts, bc_type="natural")(np.clip(t, 0, dur)), min(lo, hi) * 0.5, max(lo, hi) * 1.5)
    return f


def breath(dur, kind="in", level=1.0, voiced=0.0, f0=120):
    """A breath: in is brighter and rises, out is lower and falls."""
    if kind == "in":
        x = bp(noise(dur), 900, 4200) * hann_env(dur, 0.7)
    else:
        x = bp(noise(dur), 350, 2600) * hann_env(dur, 0.25)
        if voiced > 0:
            t = t_axis(dur)
            ph = 2 * np.pi * np.cumsum(f0 * (1 - 0.15 * t / dur) * np.ones_like(t)) / SR
            v = sum(np.sin(k * ph) / k for k in range(1, 12))
            v = bp(v, 300, 2500) * hann_env(dur, 0.2)
            x = x + voiced * v / (np.max(np.abs(v)) + 1e-9) * np.max(np.abs(x))
    return x * level


def creak(dur, rate_from=30, rate_to=60, res=(420, 900, 1600), jitter=0.3):
    """Friction creak: a stick-slip pulse train through a few resonances."""
    n = int(dur * SR)
    out = np.zeros(n)
    t = 0.0
    while t < dur:
        r = rate_from + (rate_to - rate_from) * (t / dur)
        r *= 1 + jitter * RNG.uniform(-1, 1)
        i = int(t * SR)
        if i < n:
            out[i] += RNG.uniform(0.5, 1.0)
        t += 1.0 / max(r, 5)
    y = np.zeros(n)
    for f in res:
        b, a = signal.iirpeak(f, 12, fs=SR)
        y += signal.lfilter(b, a, out)
    return y * hann_env(dur, 0.5)


def reverb(x, size=0.6, wet=0.25, damp=4000, pre=0.01):
    ir_len = size * 2.5
    ir = noise(ir_len) * np.exp(-t_axis(ir_len) / (size * 0.35))
    ir = lp(ir, damp)
    ir = np.concatenate([np.zeros(int(pre * SR)), ir])
    ir /= np.sqrt(np.sum(ir ** 2))
    y = signal.fftconvolve(x, ir)[:len(x) + len(ir)]
    out = np.zeros(len(y))
    out[:len(x)] += x * (1 - wet)
    out += y * wet
    return out


def echo(x, delays, gains, lp_fc=3000):
    out = x.copy()
    for d, g in zip(delays, gains):
        out = place(out, lp(x, lp_fc) * g, d)
    return out


def loopify(x, xfade):
    """Makes x loop seamlessly: the tail fades into the head."""
    n = int(xfade * SR)
    body = x[:-n].copy()
    tail = x[-n:]
    w = np.linspace(0, np.pi / 2, n)
    body[:n] = body[:n] * np.sin(w) + tail * np.cos(w)
    return body


def trim(x, thresh=1e-4):
    idx = np.where(np.abs(x) > thresh * np.max(np.abs(x)))[0]
    if len(idx) == 0:
        return x
    return x[:idx[-1] + 1]
