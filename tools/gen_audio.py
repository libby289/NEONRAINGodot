#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
NEON RAIN - procedural audio generator
--------------------------------------
Renders every SFX / ambience / music loop used by the game with hand written
DSP (numpy).  Output : 44100 Hz / 16 bit PCM / stereo WAV, peak normalised.

Only writes into  assets/audio/ .
"""

import os
import sys
import wave
import numpy as np
from scipy.signal import lfilter, fftconvolve

if hasattr(sys.stdout, "reconfigure"):
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "audio")

TWO_PI = 2.0 * np.pi


# ----------------------------------------------------------------------------
#  basic helpers
# ----------------------------------------------------------------------------
def ns(dur):
    """seconds -> samples"""
    return max(1, int(round(dur * SR)))


def tarr(n):
    return np.arange(n, dtype=np.float64) / SR


def db2lin(x):
    return 10.0 ** (x / 20.0)


def to_db(v):
    return 20.0 * np.log10(max(float(v), 1e-10))


def note(m):
    """midi note -> freq"""
    return 440.0 * (2.0 ** ((m - 69.0) / 12.0))


def norm(x):
    m = float(np.max(np.abs(x)))
    return x / m if m > 1e-12 else x


def soft_clip(x, drive=1.0):
    d = max(drive, 1e-6)
    return np.tanh(x * d) / np.tanh(d)


def rms(x):
    return float(np.sqrt(np.mean(np.square(x)) + 1e-20))


def taper(x, ms=8.0):
    """force the last few ms to zero to avoid end-of-buffer clicks"""
    y = np.array(x, dtype=np.float64, copy=True)
    n = len(y)
    nr = min(int(ms * SR / 1000.0), n // 2)
    if nr > 1:
        ramp = np.linspace(1.0, 0.0, nr)
        if y.ndim == 1:
            y[-nr:] *= ramp
        else:
            y[-nr:] *= ramp[:, None]
    return y


# ----------------------------------------------------------------------------
#  noise
# ----------------------------------------------------------------------------
def white(n, rng):
    return rng.standard_normal(n)


def pink(n, rng):
    w = rng.standard_normal(n)
    spec = np.fft.rfft(w)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    f[0] = f[1] if len(f) > 1 else 1.0
    spec /= np.sqrt(f)
    spec[0] = 0.0
    out = np.fft.irfft(spec, n)
    return norm(out)


def brown(n, rng):
    w = rng.standard_normal(n)
    spec = np.fft.rfft(w)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    f[0] = f[1] if len(f) > 1 else 1.0
    spec /= f
    spec[0] = 0.0
    out = np.fft.irfft(spec, n)
    return norm(out)


# ----------------------------------------------------------------------------
#  filters  (RBJ biquad coefficients, executed with lfilter)
# ----------------------------------------------------------------------------
def _coef(kind, fc, q=0.7071, gain_db=0.0):
    fc = float(np.clip(fc, 10.0, SR * 0.47))
    q = max(float(q), 0.05)
    w0 = TWO_PI * fc / SR
    cw, sw = np.cos(w0), np.sin(w0)
    alpha = sw / (2.0 * q)
    if kind == "lp":
        b = np.array([(1 - cw) * 0.5, 1 - cw, (1 - cw) * 0.5])
        a = np.array([1 + alpha, -2 * cw, 1 - alpha])
    elif kind == "hp":
        b = np.array([(1 + cw) * 0.5, -(1 + cw), (1 + cw) * 0.5])
        a = np.array([1 + alpha, -2 * cw, 1 - alpha])
    elif kind == "bp":
        b = np.array([alpha, 0.0, -alpha])
        a = np.array([1 + alpha, -2 * cw, 1 - alpha])
    elif kind == "peak":
        A = 10.0 ** (gain_db / 40.0)
        b = np.array([1 + alpha * A, -2 * cw, 1 - alpha * A])
        a = np.array([1 + alpha / A, -2 * cw, 1 - alpha / A])
    else:
        raise ValueError(kind)
    return b / a[0], a / a[0]


def _filt(x, b, a):
    return lfilter(b, a, x)


def lp(x, fc, order=2):
    b, a = _coef("lp", fc)
    y = _filt(x, b, a)
    if order >= 4:
        y = _filt(y, b, a)
    return y


def hp(x, fc, order=2):
    b, a = _coef("hp", fc)
    y = _filt(x, b, a)
    if order >= 4:
        y = _filt(y, b, a)
    return y


def bp(x, fc, q=1.0):
    b, a = _coef("bp", fc, q)
    return _filt(x, b, a)


def band(x, lo, hi, order=2):
    return lp(hp(x, lo, order), hi, order)


# ----------------------------------------------------------------------------
#  envelopes / oscillators
# ----------------------------------------------------------------------------
def perc(n, decay, attack=0.002):
    t = np.arange(n) / SR
    e = np.exp(-np.maximum(t - attack, 0.0) / max(decay, 1e-4))
    na = min(int(attack * SR), n)
    if na > 1:
        e[:na] *= np.linspace(0.0, 1.0, na)
    # never let a percussive layer stop on a non-zero value (click protection)
    nr = min(ns(0.006), n // 4)
    if nr > 1:
        e[-nr:] *= np.linspace(1.0, 0.0, nr)
    return e


def adsr(n, a=0.01, d=0.1, s=0.7, r=0.2):
    n = int(n)
    na = min(int(a * SR), n // 3)
    nr = min(int(r * SR), n // 3)
    nd = min(int(d * SR), max(1, n - na - nr))
    e = np.full(n, float(s))
    if na > 0:
        e[:na] = np.linspace(0.0, 1.0, na) ** 0.7
    if nd > 0:
        e[na:na + nd] = 1.0 + (s - 1.0) * np.linspace(0.0, 1.0, nd)
    if nr > 0:
        e[n - nr:] = s * np.linspace(1.0, 0.0, nr) ** 1.4
    return e


def pad_to(x, n):
    """zero pad (or trim) a signal to exactly n samples"""
    x = np.asarray(x, dtype=np.float64)
    if len(x) >= n:
        return x[:n]
    return np.concatenate([x, np.zeros(n - len(x))])


def sweep_sine(f0, f1, dur, curve="exp", phase=0.0):
    n = ns(dur)
    t = tarr(n)
    if curve == "exp" and f0 > 0 and f1 > 0:
        f = f0 * (f1 / f0) ** (t / dur)
    else:
        f = f0 + (f1 - f0) * (t / dur)
    ph = phase + TWO_PI * np.cumsum(f) / SR
    return np.sin(ph)


def _blep(ph, dt):
    y = np.zeros_like(ph)
    m = ph < dt
    if np.any(m):
        x = ph[m] / dt[m]
        y[m] = 2.0 * x - x * x - 1.0
    m = ph > 1.0 - dt
    if np.any(m):
        x = (ph[m] - 1.0) / dt[m]
        y[m] = x * x + 2.0 * x + 1.0
    return y


def osc_saw(freq, n, phase=0.0):
    f = np.full(n, float(freq)) if np.isscalar(freq) else np.asarray(freq, dtype=np.float64)
    dt = np.clip(f / SR, 1e-9, 0.45)
    ph = (phase + np.cumsum(dt)) % 1.0
    return 2.0 * ph - 1.0 - _blep(ph, dt)


def osc_square(freq, n, phase=0.0):
    return 0.5 * (osc_saw(freq, n, phase) - osc_saw(freq, n, phase + 0.5))


def osc_tri(freq, n, phase=0.0):
    return 0.5 * (np.abs(osc_saw(freq, n, phase)) * 2.0 - 1.0) * -1.0


# ----------------------------------------------------------------------------
#  reverb  (convolution with synthetic exponentially decaying IR)
# ----------------------------------------------------------------------------
def make_ir(dur=1.6, decay=0.45, predelay=0.012, damp=5500.0, seed=1):
    rng = np.random.default_rng(seed)
    n = ns(dur)
    t = tarr(n)
    env = np.exp(-t / max(decay, 1e-3))
    ir = rng.standard_normal((n, 2)) * env[:, None]
    for c in range(2):
        ir[:, c] = lp(ir[:, c], damp)
    ir[:min(ns(predelay), n)] = 0.0
    e = np.sqrt(np.sum(ir * ir, axis=0, keepdims=True) + 1e-12)
    return ir / e


def stereoize(x, wet=0.22, dur=1.4, decay=0.4, damp=6000.0, predelay=0.012, seed=7):
    """mono -> stereo using a decorrelated stereo reverb IR"""
    x = np.asarray(x, dtype=np.float64)
    n = len(x)
    ir = make_ir(dur, decay, predelay, damp, seed)
    w0 = fftconvolve(x, ir[:, 0])[:n]
    w1 = fftconvolve(x, ir[:, 1])[:n]
    l = x + wet * w0
    r = x * 0.985 + wet * w1
    return np.stack([l, r], axis=1)


def reverb_stereo(x, amount=0.25, dur=1.6, decay=0.45, damp=5500.0, seed=1):
    ir = make_ir(dur, decay, 0.012, damp, seed)
    n = len(x)
    w0 = fftconvolve(x[:, 0], ir[:, 0])[:n]
    w1 = fftconvolve(x[:, 1], ir[:, 1])[:n]
    return x + amount * np.stack([w0, w1], axis=1)


# ----------------------------------------------------------------------------
#  loop helpers
# ----------------------------------------------------------------------------
def xfade_loop(x, N, xf):
    """x has length >= N+xf (shorter input is wrapped), returns a loop of N samples"""
    x = np.asarray(x, dtype=np.float64)
    if x.ndim == 1:
        x = np.stack([x, x], axis=1)
    xf = min(xf, N // 2)
    need = N + xf
    if len(x) < need:
        extra = need - len(x)
        x = np.concatenate([x, x[:extra]], axis=0)
    out = x[:N].copy()
    w = np.linspace(0.0, 1.0, xf)
    fi = np.sin(w * np.pi * 0.5)[:, None]
    fo = np.cos(w * np.pi * 0.5)[:, None]
    out[:xf] = x[:xf] * fi + x[N:N + xf] * fo
    return out


def wrap_tail(buf, N):
    """loop a musical render by adding the rendered tail on top of the head"""
    out = buf[:N].copy()
    tail = min(len(buf) - N, N)
    if tail > 0:
        out[:tail] += buf[N:N + tail]
    return out


def cyclic_hp(x, fc, order=2):
    """highpass a loop with steady filter state on both ends (keeps it seamless)"""
    n = len(x)
    y = np.zeros_like(x)
    for c in range(x.shape[1]):
        tmp = hp(np.tile(x[:, c], 3), fc, order)
        y[:, c] = tmp[n:2 * n]
    return y


# ----------------------------------------------------------------------------
#  mix helper
# ----------------------------------------------------------------------------
def add(buf, sig, at_sec, gain=1.0, pan=0.0, send=None, send_amt=0.0):
    i = int(round(at_sec * SR))
    if i < 0 or i >= len(buf):
        return
    n = min(len(sig), len(buf) - i)
    if n <= 0:
        return
    seg = sig[:n] * gain
    l = np.cos((pan + 1.0) * np.pi * 0.25)
    r = np.sin((pan + 1.0) * np.pi * 0.25)
    buf[i:i + n, 0] += seg * l
    buf[i:i + n, 1] += seg * r
    if send is not None and send_amt > 0.0:
        send[i:i + n, 0] += seg * l * send_amt
        send[i:i + n, 1] += seg * r * send_amt


# ============================================================================
#  SFX  --  weapons
# ============================================================================
def _metal_ring(dur, freqs, decays, rng, amps=None):
    n = ns(dur)
    t = tarr(n)
    out = np.zeros(n)
    if amps is None:
        amps = [1.0] * len(freqs)
    for f, d, a in zip(freqs, decays, amps):
        out += a * np.sin(TWO_PI * f * t + rng.uniform(0, TWO_PI)) * np.exp(-t / d)
    return out


def gen_sfx_rifle():
    dur = 0.55
    n = ns(dur)
    rng = np.random.default_rng(101)
    out = np.zeros(n)
    t = tarr(n)

    # ignition click
    click = norm(hp(white(n, rng), 3000)) * perc(n, 0.0016, 0.0003)
    out += 0.75 * click

    # broadband crack
    crack = norm(band(white(n, rng), 900, 13000)) * perc(n, 0.022, 0.0004)
    out += 1.0 * crack

    # chest body
    body = norm(band(white(n, rng), 180, 4200)) * perc(n, 0.085, 0.001)
    out += 0.85 * body

    # low impulse
    sub = sweep_sine(165.0, 46.0, dur, "exp") * perc(n, 0.105, 0.001)
    out += 1.05 * sub

    # metal tail
    ring = _metal_ring(dur, [1750, 2620, 3900, 5400], [0.05, 0.085, 0.12, 0.16], rng,
                       [1.0, 0.7, 0.45, 0.25])
    out += 0.16 * norm(ring) * perc(n, 0.20, 0.002)

    # distant echo taps
    for k, (dt, g) in enumerate([(0.088, 0.30), (0.163, 0.16), (0.241, 0.08)], 1):
        i = ns(dt)
        if i < n:
            out[i:] += g * lp(out[:n - i], 2600) * 0.9
    return stereoize(out, wet=0.22, dur=0.7, decay=0.25, damp=4500, seed=11)


def gen_sfx_shotgun():
    dur = 0.9
    n = ns(dur)
    rng = np.random.default_rng(102)
    out = np.zeros(n)

    click = norm(hp(white(n, rng), 2200)) * perc(n, 0.002, 0.0003)
    out += 0.6 * click

    crack = norm(band(white(n, rng), 400, 9000)) * perc(n, 0.05, 0.0005)
    out += 1.0 * crack

    body = norm(band(white(n, rng), 120, 3000)) * perc(n, 0.16, 0.001)
    out += 0.95 * body

    sub = pad_to(sweep_sine(120.0, 32.0, 0.5, "exp"), n) * perc(n, 0.26, 0.001)
    out += 1.15 * sub

    # long low bloom
    bloom = norm(lp(white(n, rng), 320)) * perc(n, 0.30, 0.004)
    out += 0.35 * bloom

    ring = _metal_ring(dur, [980, 1510, 2330, 3400], [0.08, 0.12, 0.18, 0.24], rng,
                       [1.0, 0.6, 0.4, 0.2])
    out += 0.11 * norm(ring)

    # pump action : unlock click, slide, lock clack
    def mech_click(at, f_c, g, seed):
        r2 = np.random.default_rng(seed)
        ln = ns(0.09)
        c = norm(bp(white(ln, r2), f_c, 2.5)) * perc(ln, 0.012, 0.0004)
        c += 0.35 * norm(_metal_ring(0.09, [f_c * 1.7, f_c * 2.9], [0.02, 0.035], r2))
        add_into(out, c, at, g)

    def add_into(buf, sig, at, g):
        i = ns(at)
        m = min(len(sig), len(buf) - i)
        if m > 0:
            buf[i:i + m] += g * sig[:m]

    mech_click(0.615, 2600, 0.35, 301)
    # slide
    sl_n = ns(0.13)
    r3 = np.random.default_rng(302)
    slide = norm(band(white(sl_n, r3), 900, 4200)) * adsr(sl_n, 0.02, 0.06, 0.25, 0.04)
    add_into(out, slide, 0.655, 0.22)
    mech_click(0.79, 3200, 0.30, 303)

    return stereoize(out, wet=0.28, dur=0.9, decay=0.32, damp=3800, seed=12)


def gen_sfx_smg():
    dur = 0.35
    n = ns(dur)
    rng = np.random.default_rng(103)
    out = np.zeros(n)

    click = norm(hp(white(n, rng), 4200)) * perc(n, 0.0012, 0.0002)
    out += 0.9 * click
    crack = norm(band(white(n, rng), 1800, 15000)) * perc(n, 0.015, 0.0003)
    out += 1.0 * crack
    body = norm(band(white(n, rng), 400, 7000)) * perc(n, 0.045, 0.0006)
    out += 0.6 * body
    sub = pad_to(sweep_sine(200.0, 70.0, 0.12, "exp"), n) * perc(n, 0.05, 0.0008)
    out += 0.55 * sub
    ring = _metal_ring(dur, [2300, 3700, 6100], [0.03, 0.05, 0.07], rng)
    out += 0.12 * norm(ring) * perc(n, 0.1, 0.001)
    return stereoize(out, wet=0.18, dur=0.5, decay=0.2, damp=6000, seed=13)


def gen_sfx_rail():
    dur = 1.3
    n = ns(dur)
    rng = np.random.default_rng(104)
    out = np.zeros(n)

    # ---- charge whine (0 .. 0.52 s) ----
    chg_len = 0.52
    cn = ns(chg_len)
    t = tarr(cn)
    f = 320.0 * (3300.0 / 320.0) ** (t / chg_len)
    vib = 1.0 + 0.012 * np.sin(TWO_PI * 7.5 * t)
    ph = TWO_PI * np.cumsum(f * vib) / SR
    whine = np.sin(ph) + 0.35 * np.sin(2 * ph) + 0.18 * np.sin(3.01 * ph)
    chg_env = (t / chg_len) ** 1.7
    chg_env *= 1.0 - 0.75 * np.exp(-((t - chg_len + 0.02) / 0.02) ** 2)
    whine = whine * chg_env * 0.42
    # electric buzz layer
    buzz = osc_saw(f * 0.5, cn) * 0.10 * chg_env
    whine += lp(buzz, 4000)
    out[:cn] += whine

    # ---- discharge ----
    i0 = ns(0.50)
    dn = n - i0
    td = tarr(dn)
    dis = norm(hp(white(dn, rng), 1200)) * perc(dn, 0.03, 0.0005) * 1.0
    dis += norm(band(white(dn, rng), 300, 9000)) * perc(dn, 0.12, 0.0008) * 0.8
    boom = sweep_sine(160.0, 34.0, dn / SR, "exp") * perc(dn, 0.30, 0.001) * 1.2
    ring = _metal_ring(dn / SR, [1900, 2870, 4300, 6200, 8100],
                       [0.12, 0.18, 0.25, 0.32, 0.4], rng,
                       [1.0, 0.7, 0.5, 0.3, 0.18])
    ring = norm(ring) * perc(dn, 0.45, 0.002) * 0.30
    out[i0:] += dis + boom + ring

    # ---- long tail ----
    tail = norm(lp(white(n, rng), 900)) * perc(n, 0.55, 0.05) * 0.10
    out += tail
    return stereoize(out, wet=0.40, dur=1.3, decay=0.65, damp=5000, seed=14)


def gen_sfx_reload():
    dur = 1.7
    n = ns(dur)
    rng = np.random.default_rng(105)
    mono = np.zeros(n)

    def click(at, fc, q, decay, g, seed, ring=True):
        r2 = np.random.default_rng(seed)
        ln = ns(decay * 6 + 0.02)
        c = norm(bp(white(ln, r2), fc, q)) * perc(ln, decay, 0.0004)
        if ring:
            c += 0.4 * pad_to(norm(_metal_ring(decay * 6 + 0.02, [fc * 1.6, fc * 2.4, fc * 3.7],
                                             [0.02, 0.03, 0.045], r2)), ln)
        i = ns(at)
        m = min(len(c), n - i)
        mono[i:i + m] += g * c[:m]

    def slide(at, dur_, lo, hi, g, seed, rise=False):
        ln = ns(dur_)
        r2 = np.random.default_rng(seed)
        nz = band(white(ln, r2), lo, hi)
        e = adsr(ln, 0.012, dur_ * 0.4, 0.35, dur_ * 0.35)
        if rise:
            e = e * np.linspace(0.4, 1.0, ln)
        i = ns(at)
        m = min(ln, n - i)
        mono[i:i + m] += g * norm(nz[:m]) * e[:m]

    # 1) magazine release + drop out
    click(0.02, 3000, 3.0, 0.008, 0.55, 401)
    slide(0.05, 0.30, 700, 4500, 0.30, 402)
    click(0.33, 1500, 2.2, 0.02, 0.38, 403)
    # mag hits floor
    ln = ns(0.2)
    thud = sweep_sine(140.0, 55.0, 0.2, "exp") * perc(ln, 0.06, 0.001)
    mono[ns(0.36):ns(0.36) + ln] += 0.35 * thud
    click(0.38, 2400, 2.0, 0.01, 0.22, 404)

    # 2) magazine insert
    slide(0.62, 0.16, 900, 3800, 0.25, 405, rise=True)
    ln = ns(0.2)
    thud = sweep_sine(170.0, 60.0, 0.2, "exp") * perc(ln, 0.05, 0.001)
    mono[ns(0.76):ns(0.76) + ln] += 0.55 * thud
    click(0.78, 3400, 2.6, 0.012, 0.60, 406)
    click(0.815, 2100, 3.2, 0.01, 0.32, 407)

    # 3) bolt pull + release
    click(1.16, 3800, 3.4, 0.008, 0.42, 408)
    slide(1.19, 0.14, 1200, 5200, 0.28, 409)
    click(1.32, 2600, 3.0, 0.009, 0.38, 410)
    click(1.40, 3300, 2.4, 0.007, 0.30, 411)
    click(1.52, 2900, 2.0, 0.015, 0.62, 412)
    click(1.56, 1600, 2.0, 0.02, 0.35, 413)

    # mechanical body resonance
    body = norm(lp(mono, 300)) * 0.25
    mono = mono + body
    return stereoize(mono, wet=0.18, dur=0.8, decay=0.22, damp=5000, seed=15)


def gen_sfx_dry():
    n = ns(0.18)
    rng = np.random.default_rng(106)
    t = tarr(n)
    c1 = norm(hp(white(n, rng), 3000)) * perc(n, 0.0015, 0.0002)
    c2 = norm(hp(white(n, rng), 5500)) * perc(n, 0.006, 0.0008) * 0.5
    tone = np.sin(TWO_PI * 2150 * t) * perc(n, 0.012, 0.0005) * 0.35
    tone += np.sin(TWO_PI * 3450 * t) * perc(n, 0.008, 0.0005) * 0.2
    out = 0.9 * c1 + c2 + tone
    return stereoize(out, wet=0.10, dur=0.25, decay=0.08, damp=8000, seed=16)


def gen_sfx_hit():
    dur = 0.12
    n = ns(dur)
    rng = np.random.default_rng(107)
    t = tarr(n)
    out = np.zeros(n)
    for f, g, d in [(2250, 1.0, 0.035), (3400, 0.55, 0.028), (5100, 0.3, 0.02), (6800, 0.15, 0.012)]:
        out += g * np.sin(TWO_PI * f * t) * perc(n, d, 0.0004)
    out += 0.5 * norm(hp(white(n, rng), 4000)) * perc(n, 0.003, 0.0003)
    out = soft_clip(out * 1.2, 0.9)
    return stereoize(out, wet=0.16, dur=0.3, decay=0.12, damp=9000, seed=17)


def gen_sfx_headshot():
    dur = 0.35
    n = ns(dur)
    rng = np.random.default_rng(108)
    t = tarr(n)
    out = np.zeros(n)
    freqs = [3100, 4550, 6200, 7900, 9400]
    decs = [0.16, 0.11, 0.08, 0.06, 0.045]
    amps = [1.0, 0.7, 0.5, 0.3, 0.18]
    for f, d, a in zip(freqs, decs, amps):
        out += a * np.sin(TWO_PI * f * t + rng.uniform(0, 6.28)) * perc(n, d, 0.0006)
    out += 0.6 * norm(hp(white(n, rng), 6000)) * perc(n, 0.01, 0.0003)
    out += 0.35 * np.sin(TWO_PI * 1650 * t) * perc(n, 0.06, 0.001)
    out = soft_clip(out * 1.1, 0.8)
    return stereoize(out, wet=0.45, dur=0.6, decay=0.22, damp=9000, seed=18)


def gen_sfx_kill():
    dur = 0.45
    n = ns(dur)
    rng = np.random.default_rng(109)
    t = tarr(n)
    out = np.zeros(n)

    thud = pad_to(sweep_sine(110.0, 45.0, 0.2, "exp"), n) * perc(n, 0.10, 0.001)
    out += 0.9 * thud

    # rising electronic confirmation
    rise_len = 0.16
    rn = ns(rise_len)
    f = 220.0 * (1200.0 / 220.0) ** (tarr(rn) / rise_len)
    ph = TWO_PI * np.cumsum(f) / SR
    tone = (np.sin(ph) + 0.4 * np.sin(2 * ph)) * np.linspace(0.2, 1.0, rn)
    i = ns(0.05)
    out[i:i + rn] += 0.55 * tone

    # final sparkle
    ring = _metal_ring(dur, [1760, 2640, 3960], [0.1, 0.08, 0.06], rng)
    out += 0.18 * norm(ring) * perc(n, 0.18, 0.001)
    out = soft_clip(out * 1.1, 0.9)
    return stereoize(out, wet=0.30, dur=0.7, decay=0.3, damp=6000, seed=19)


def gen_sfx_explosion():
    dur = 1.4
    n = ns(dur)
    rng = np.random.default_rng(110)
    t = tarr(n)
    out = np.zeros(n)

    # sub drop
    out += 1.15 * pad_to(sweep_sine(95.0, 26.0, 1.0, "exp"), n) * perc(n, 0.55, 0.002)

    # blast noise (wide, filtered)
    blast = norm(lp(white(n, rng), 5200)) * perc(n, 0.22, 0.001)
    out += 1.0 * blast
    mid = norm(band(white(n, rng), 300, 2600)) * perc(n, 0.35, 0.002)
    out += 0.75 * mid

    # initial crack
    out += 0.6 * norm(hp(white(n, rng), 2500)) * perc(n, 0.02, 0.0003)

    # debris crackles
    for _ in range(46):
        at = rng.uniform(0.08, 1.15)
        ln = ns(rng.uniform(0.012, 0.05))
        if ns(at) + ln >= n:
            continue
        c = norm(hp(white(ln, rng), rng.uniform(1500, 5000))) * perc(ln, rng.uniform(0.006, 0.02), 0.0004)
        out[ns(at):ns(at) + ln] += c * rng.uniform(0.05, 0.22)

    # rumble tail
    out += 0.35 * norm(lp(brown(n, rng), 150)) * perc(n, 0.8, 0.02)
    out = soft_clip(out * 1.25, 1.1)
    return stereoize(out, wet=0.45, dur=1.6, decay=0.75, damp=3500, seed=20)


def gen_sfx_enemy_shot():
    dur = 0.35
    n = ns(dur)
    rng = np.random.default_rng(111)
    t = tarr(n)
    f0, f1 = 1700.0, 260.0
    f = f0 * (f1 / f0) ** (t / 0.22)
    ph = TWO_PI * np.cumsum(f) / SR
    sig = np.sin(ph) + 0.45 * np.sign(np.sin(ph)) * 0.4
    sig = soft_clip(sig * 1.6, 1.2)
    e = adsr(n, 0.003, 0.10, 0.35, 0.18)
    out = 0.9 * sig * e
    out += 0.35 * norm(hp(white(n, rng), 3000)) * perc(n, 0.012, 0.0004)
    out += 0.30 * pad_to(sweep_sine(120.0, 60.0, 0.2), n) * perc(n, 0.08, 0.001)
    return stereoize(out, wet=0.22, dur=0.6, decay=0.25, damp=7000, seed=21)


def gen_sfx_boss_roar():
    dur = 2.6
    n = ns(dur)
    rng = np.random.default_rng(112)
    t = tarr(n)
    out = np.zeros(n)

    # low saw cluster with slow pitch drift
    base = 41.0
    drift = 1.0 + 0.06 * np.sin(TWO_PI * 0.7 * t) + 0.03 * np.sin(TWO_PI * 1.9 * t + 1.0)
    for mult, amp, det in [(1.0, 1.0, 0.0), (0.5, 0.8, 0.0), (1.5, 0.45, 0.004), (2.0, 0.3, -0.005), (2.98, 0.18, 0.007)]:
        f = base * mult * drift * (1.0 + det)
        out += amp * osc_saw(f, n, rng.uniform(0, 1))
    out = soft_clip(out * 2.2, 1.4)

    # growl AM
    am = 0.72 + 0.28 * np.sin(TWO_PI * (11.0 + 2.0 * np.sin(TWO_PI * 0.35 * t)) * t)
    out *= am

    # formant sweep
    formant = bp(out, 420, 3.0) * 1.4 + bp(out, 900, 4.0) * 0.7 + out * 0.35
    out = formant

    # breath noise
    out += 0.22 * norm(band(white(n, rng), 200, 2500)) * (0.6 + 0.4 * np.sin(TWO_PI * 5.0 * t))

    # envelope with sub-tail
    e = adsr(n, 0.16, 0.35, 0.82, 0.9)
    out *= e
    out += 0.35 * pad_to(sweep_sine(58.0, 30.0, dur * 0.9), n) * perc(n, 1.0, 0.05)
    out = soft_clip(out * 1.6, 1.3)
    out = stereoize(out, wet=0.5, dur=2.6, decay=1.1, damp=3000, seed=22)
    return out


def gen_sfx_hurt():
    dur = 0.4
    n = ns(dur)
    rng = np.random.default_rng(113)
    t = tarr(n)
    out = np.zeros(n)

    thud = pad_to(sweep_sine(120.0, 42.0, 0.25, "exp"), n) * perc(n, 0.12, 0.002)
    out += 0.95 * thud
    out += 0.35 * norm(lp(white(n, rng), 500)) * perc(n, 0.16, 0.004)

    # heartbeat thump-thump
    for at, g in [(0.0, 1.0), (0.19, 0.55)]:
        ln = ns(0.13)
        hb = sweep_sine(72.0, 38.0, 0.13, "exp") * perc(ln, 0.05, 0.003)
        i = ns(at)
        out[i:i + ln] += g * 0.7 * hb

    out = lp(out, 2200, 2)
    out = soft_clip(out * 2.0, 1.0)
    return stereoize(out, wet=0.12, dur=0.5, decay=0.2, damp=3000, seed=23)


def gen_sfx_heartbeat():
    dur = 0.9
    n = ns(dur)
    out = np.zeros(n)

    def thump(at, g, f0, f1, dec):
        ln = ns(0.22)
        s = sweep_sine(f0, f1, 0.22, "exp") * perc(ln, dec, 0.004)
        i = ns(at)
        m = min(ln, n - i)
        out[i:i + m] += g * s[:m]

    thump(0.015, 1.0, 78.0, 34.0, 0.075)
    thump(0.285, 0.62, 66.0, 30.0, 0.06)
    out = soft_clip(out * 1.3, 1.0)
    body = norm(lp(out, 260)) * 0.35
    out = out + body
    st = np.stack([out, out * 0.97], axis=1)
    # tiny crossfade for a clean loop point (tail is silent anyway)
    return xfade_loop(st, n, ns(0.02))


# ============================================================================
#  SFX  -- movement / interaction
# ============================================================================
def gen_step(seed, dur=0.3, splash=1.0, weight=1.0):
    n = ns(dur)
    rng = np.random.default_rng(seed)
    t = tarr(n)
    out = np.zeros(n)

    # low foot thud
    out += weight * pad_to(sweep_sine(150.0, 52.0, 0.16, "exp"), n) * perc(n, 0.055, 0.0015) * 0.9
    out += weight * norm(lp(white(n, rng), 420)) * perc(n, 0.05, 0.002) * 0.7

    # water splash
    sp = norm(band(white(n, rng), 900, 6500)) * perc(n, 0.055, 0.0015)
    out += splash * 0.8 * sp

    # tiny droplet rings
    for _ in range(int(9 * splash)):
        at = rng.uniform(0.004, 0.16)
        ln = ns(rng.uniform(0.012, 0.03))
        if ns(at) + ln >= n:
            continue
        f = rng.uniform(1800, 5200)
        d = norm(np.sin(TWO_PI * f * tarr(ln)) * perc(ln, 0.012, 0.0004))
        out[ns(at):ns(at) + ln] += d * rng.uniform(0.05, 0.16) * splash

    # second, softer scuff
    out += 0.18 * norm(band(white(n, rng), 400, 2200)) * perc(n, 0.04, 0.03)
    out = soft_clip(out * 1.3, 1.0)
    return stereoize(out, wet=0.10, dur=0.35, decay=0.14, damp=5000, seed=seed + 500)


def gen_sfx_jump():
    dur = 0.25
    n = ns(dur)
    rng = np.random.default_rng(120)
    t = tarr(n)
    out = np.zeros(n)

    # cloth / air whoosh rising
    ln = n
    whoosh = band(white(ln, rng), 500, 3000)
    envr = np.minimum(1.0, t / 0.06) * np.exp(-np.maximum(t - 0.06, 0) / 0.09)
    out += 0.55 * norm(whoosh) * envr

    out += 0.45 * pad_to(sweep_sine(220.0, 520.0, 0.18, "exp"), n) * perc(n, 0.06, 0.005)
    out += 0.35 * pad_to(sweep_sine(120.0, 70.0, 0.10, "exp"), n) * perc(n, 0.035, 0.001)
    out = soft_clip(out * 1.2, 0.9)
    return stereoize(out, wet=0.14, dur=0.4, decay=0.16, damp=6000, seed=24)


def gen_sfx_land():
    dur = 0.4
    n = ns(dur)
    rng = np.random.default_rng(121)
    t = tarr(n)
    out = np.zeros(n)

    out += 1.0 * pad_to(sweep_sine(135.0, 40.0, 0.22, "exp"), n) * perc(n, 0.09, 0.001)
    out += 0.8 * norm(lp(white(n, rng), 600)) * perc(n, 0.08, 0.002)
    out += 0.55 * norm(band(white(n, rng), 800, 6000)) * perc(n, 0.06, 0.001)
    out += 0.25 * norm(hp(white(n, rng), 2500)) * perc(n, 0.03, 0.0008)

    for _ in range(6):
        at = rng.uniform(0.02, 0.2)
        ln = ns(rng.uniform(0.01, 0.025))
        if ns(at) + ln >= n:
            continue
        f = rng.uniform(1600, 4500)
        d = norm(np.sin(TWO_PI * f * tarr(ln)) * perc(ln, 0.010, 0.0004))
        out[ns(at):ns(at) + ln] += d * rng.uniform(0.04, 0.12)

    out = soft_clip(out * 1.3, 1.0)
    return stereoize(out, wet=0.15, dur=0.45, decay=0.18, damp=4500, seed=25)


def gen_sfx_ui_hover():
    dur = 0.08
    n = ns(dur)
    t = tarr(n)
    f = 1500.0
    out = np.sin(TWO_PI * f * t) * perc(n, 0.018, 0.0015)
    out += 0.25 * np.sin(TWO_PI * f * 2.0 * t) * perc(n, 0.012, 0.0015)
    out = soft_clip(out * 1.1, 0.8)
    return stereoize(out, wet=0.10, dur=0.12, decay=0.05, damp=12000, seed=26)


def gen_sfx_ui_click():
    dur = 0.15
    n = ns(dur)
    t = tarr(n)
    out = np.sin(TWO_PI * 880.0 * t) * perc(n, 0.022, 0.0012) * 0.8
    i = ns(0.035)
    ln = n - i
    tt_ = tarr(ln)
    out[i:] += np.sin(TWO_PI * 1560.0 * tt_) * perc(ln, 0.03, 0.0012) * 0.75
    out = soft_clip(out * 1.2, 0.9)
    return stereoize(out, wet=0.12, dur=0.2, decay=0.08, damp=12000, seed=27)


def gen_sfx_pickup():
    dur = 0.5
    n = ns(dur)
    rng = np.random.default_rng(122)
    t = tarr(n)
    out = np.zeros(n)

    def bell(at, f, g, dec):
        ln = n - ns(at)
        tt_ = tarr(ln)
        s = np.sin(TWO_PI * f * tt_) * perc(ln, dec, 0.002)
        s += 0.35 * np.sin(TWO_PI * f * 2.01 * tt_) * perc(ln, dec * 0.6, 0.002)
        out[ns(at):] += g * s

    bell(0.0, note(81), 0.7, 0.09)     # A5
    bell(0.085, note(88), 0.75, 0.14)  # E6
    bell(0.17, note(93), 0.55, 0.20)   # A6
    # shimmer
    sh = norm(hp(white(n, rng), 7000)) * perc(n, 0.25, 0.01) * 0.06
    out += sh
    out = soft_clip(out * 1.1, 0.9)
    return stereoize(out, wet=0.30, dur=0.7, decay=0.28, damp=9000, seed=28)


def gen_sfx_upgrade():
    dur = 1.4
    n = ns(dur)
    rng = np.random.default_rng(123)
    out = np.zeros(n)

    # rising bright arpeggio : C5 E5 G5 C6 E6
    seq = [72, 76, 79, 84, 88]
    for k, m in enumerate(seq):
        at = 0.02 + k * 0.085
        ln = n - ns(at)
        tt_ = tarr(ln)
        f = note(m)
        s = np.sin(TWO_PI * f * tt_) + 0.4 * np.sin(TWO_PI * f * 2.0 * tt_) + 0.2 * np.sin(TWO_PI * f * 3.0 * tt_)
        e = perc(ln, 0.25, 0.002)
        out[ns(at):] += 0.30 * s * e

    # sustained C major add9 pad from 0.45 s
    i = ns(0.42)
    ln = n - i
    tt_ = tarr(ln)
    pad = np.zeros(ln)
    for m, a in [(72, 1.0), (76, 0.9), (79, 0.9), (74, 0.5), (84, 0.6)]:
        f = note(m)
        for det in (-0.004, 0.0, 0.004):
            pad += a * osc_saw(f * (1 + det), ln, rng.uniform(0, 1))
    pad = lp(pad / 15.0, 4200, 2)
    pad *= adsr(ln, 0.08, 0.3, 0.65, 0.55)
    out[i:] += 0.8 * pad

    # shimmer
    shimmer = norm(hp(white(n, rng), 6000)) * (0.5 + 0.5 * np.sin(TWO_PI * 7.0 * tarr(n))) * 0.05
    out += shimmer * perc(n, 0.9, 0.05)
    out = soft_clip(out * 1.15, 1.0)
    return stereoize(out, wet=0.35, dur=1.4, decay=0.55, damp=7000, seed=29)


def gen_sfx_wave():
    dur = 2.2
    n = ns(dur)
    rng = np.random.default_rng(124)
    out = np.zeros(n)

    # three descending alarm blasts
    for k, (at, f0, f1) in enumerate([(0.0, 900.0, 640.0), (0.62, 760.0, 540.0), (1.24, 620.0, 430.0)]):
        ln = ns(0.42)
        tt_ = tarr(ln)
        f = f0 * (f1 / f0) ** (tt_ / 0.42)
        ph = TWO_PI * np.cumsum(f) / SR
        s = 0.55 * np.sin(ph) + 0.3 * np.sin(2.0 * ph) + 0.15 * np.sin(3.0 * ph)
        s += 0.2 * osc_saw(f * 0.5, ln)
        e = adsr(ln, 0.02, 0.06, 0.8, 0.22)
        i = ns(at)
        m = min(ln, n - i)
        out[i:i + m] += 0.55 * lp(s[:m], 3200, 2) * e[:m]

    # low bass hit each blast
    for at in [0.0, 0.62, 1.24]:
        b = pad_to(sweep_sine(85.0, 40.0, 0.35, "exp"), n) * perc(n, 0.18, 0.002)
        i = ns(at)
        out[i:] += 0.55 * b[:n - i]

    # noise sweep into the last blast
    nz = band(white(n, rng), 200, 3000) * np.linspace(0.0, 1.0, n) * perc(n, 1.0, 0.3) * 0.08
    out += nz
    out = soft_clip(out * 1.2, 1.0)
    return stereoize(out, wet=0.30, dur=1.6, decay=0.6, damp=4000, seed=30)


def gen_sfx_alarm():
    dur = 2.0
    n = ns(dur)
    period = 1.0  # exact 2 cycles in 2 s
    t = tarr(n)
    # two-tone siren
    ph_t = (t % period) / period
    tri = 1.0 - 4.0 * np.abs(ph_t - 0.5)          # 0..1 triangle
    f = 620.0 + 340.0 * tri
    ph = TWO_PI * np.cumsum(f) / SR
    s = 0.6 * np.sin(ph) + 0.25 * np.sin(2.0 * ph) + 0.12 * np.sin(3.0 * ph)
    s = soft_clip(s * 1.4, 1.0)
    s *= 0.75 + 0.25 * np.sin(TWO_PI * 4.0 * t)
    # low bed
    s += 0.25 * np.sin(TWO_PI * 82.5 * t)
    s = lp(s, 3600, 2)
    st = np.stack([s, s * 0.98], axis=1)
    return xfade_loop(st, n, ns(0.03))


def gen_thunder(seed, dur, decay, bright=0.5):
    n = ns(dur)
    rng = np.random.default_rng(seed)
    t = tarr(n)
    out = np.zeros(n)

    # long rumble
    rumble = norm(lp(white(n, rng), 160, 4))
    rumble *= (0.55 + 0.45 * np.sin(TWO_PI * 0.9 * t + rng.uniform(0, 6)))
    env = np.minimum(1.0, t / 0.25) * np.exp(-np.maximum(t - 0.25, 0) / decay)
    out += 1.0 * rumble * env

    # rolling sub
    out += 0.7 * norm(lp(brown(n, rng), 70, 2)) * env

    # initial crack
    crack = norm(band(white(n, rng), 400, 4500)) * perc(n, 0.09, 0.002)
    out += bright * 0.5 * crack

    # a couple of internal cracks
    for _ in range(4):
        at = rng.uniform(0.15, dur * 0.6)
        ln = ns(rng.uniform(0.05, 0.14))
        if ns(at) + ln >= n:
            continue
        e2 = perc(ln, rng.uniform(0.02, 0.06), 0.003)
        out[ns(at):ns(at) + ln] += norm(band(white(ln, rng), 250, 3500)) * e2 * rng.uniform(0.1, 0.28)
    out = lp(out, 1800, 2)
    out = soft_clip(out * 1.2, 1.0)
    return stereoize(out, wet=0.35, dur=2.5, decay=0.9, damp=2500, seed=seed + 900)


def gen_sfx_victory():
    dur = 5.0
    n = ns(dur)
    rng = np.random.default_rng(130)
    out = np.zeros(n)

    # progression  F -> C (resolution) at 100 bpm (bar = 2.4 s)
    def chord(at, dur_, midis, gain=1.0, cutoff=3200.0):
        ln = ns(dur_)
        tt_ = tarr(ln)
        acc = np.zeros(ln)
        for m in midis:
            f = note(m)
            for det, ph0 in [(-0.005, 0.0), (0.0, 0.33), (0.006, 0.66)]:
                acc += osc_saw(f * (1 + det), ln, ph0)
        acc /= (len(midis) * 3)
        acc = lp(acc, cutoff, 2)
        acc *= adsr(ln, 0.10, 0.30, 0.78, min(0.6, dur_ * 0.45))
        i = ns(at)
        m = min(ln, n - i)
        out[i:i + m] += gain * acc[:m]

    chord(0.0, 2.3, [53, 57, 60, 65], 0.9)          # F major
    chord(2.3, 2.6, [48, 55, 60, 64, 67], 1.0)      # C major add9 (resolve)

    # bass roots
    for at, f in [(0.0, note(41)), (2.3, note(36))]:
        ln = ns(2.2)
        tt_ = tarr(ln)
        b = 0.7 * np.sin(TWO_PI * f * tt_) + 0.4 * osc_saw(f * 2, ln)
        b = lp(b, 500, 2) * adsr(ln, 0.01, 0.2, 0.7, 0.5)
        i = ns(at)
        m = min(ln, n - i)
        out[i:i + m] += 0.5 * b[:m]

    # bell arpeggio
    seq = [(0.05, 77), (0.35, 81), (0.65, 84), (0.95, 89), (1.35, 84), (1.75, 89)]
    for at, m in seq:
        ln = n - ns(at)
        tt_ = tarr(ln)
        f = note(m)
        s = np.sin(TWO_PI * f * tt_) * perc(ln, 0.5, 0.002)
        s += 0.35 * np.sin(TWO_PI * f * 2.005 * tt_) * perc(ln, 0.3, 0.002)
        out[ns(at):] += 0.16 * s

    # final hit + shimmer
    ln = ns(1.6)
    tt_ = tarr(ln)
    hit = np.sin(TWO_PI * 60 * tt_) * perc(ln, 0.5, 0.002) * 0.7
    out[ns(2.3):ns(2.3) + ln] += hit
    shimmer = norm(hp(white(n, rng), 7000)) * np.linspace(0, 1, n) ** 2 * 0.03
    out += shimmer

    # soft ending
    end = ns(0.6)
    out[-end:] *= np.linspace(1, 0, end) ** 1.5
    out = soft_clip(out * 1.2, 1.0)
    return stereoize(out, wet=0.4, dur=3.0, decay=1.1, damp=6000, seed=31)


def gen_sfx_defeat():
    dur = 5.0
    n = ns(dur)
    rng = np.random.default_rng(131)
    out = np.zeros(n)

    # descending minor pads : Dm -> Bb -> Gm -> D low
    events = [(0.0, 1.9, [50, 53, 57, 62], 0.9),
              (1.8, 1.9, [46, 50, 53, 58], 0.85),
              (3.5, 1.5, [43, 46, 50, 55], 0.8)]
    for at, dur_, midis, gain in events:
        ln = ns(dur_)
        acc = np.zeros(ln)
        for m in midis:
            f = note(m)
            for det in (-0.006, 0.0, 0.007):
                acc += osc_saw(f * (1 + det), ln, rng.uniform(0, 1))
        acc = lp(acc / (len(midis) * 3), 1100, 2)
        acc *= adsr(ln, 0.25, 0.4, 0.7, 0.7)
        i = ns(at)
        m = min(ln, n - i)
        out[i:i + m] += gain * acc[:m]

    # low descending drone
    tt_ = tarr(n)
    f = 55.0 * (32.0 / 55.0) ** (tt_ / dur)
    drone = np.sin(TWO_PI * np.cumsum(f) / SR)
    drone = soft_clip(drone * 2.0, 1.2)
    out += 0.55 * drone * adsr(n, 0.3, 1.0, 0.8, 1.6)

    # sparse low piano-like hits
    for at, m in [(0.0, 38), (1.8, 34), (3.5, 31)]:
        ln = min(n - ns(at), ns(2.0))
        tt2 = tarr(ln)
        s = np.sin(TWO_PI * note(m) * tt2) * perc(ln, 0.8, 0.004)
        s += 0.3 * np.sin(TWO_PI * note(m) * 2 * tt2) * perc(ln, 0.4, 0.004)
        out[ns(at):ns(at) + ln] += 0.45 * s

    # dark noise wash
    wash = norm(lp(white(n, rng), 500)) * 0.06 * adsr(n, 0.5, 1.5, 0.8, 2.0)
    out += wash
    end = ns(0.8)
    out[-end:] *= np.linspace(1, 0, end) ** 1.5
    out = soft_clip(out * 1.2, 1.0)
    return stereoize(out, wet=0.35, dur=2.6, decay=1.0, damp=2500, seed=32)


def gen_sfx_drone_hum():
    dur = 2.0
    n = ns(dur)
    rng = np.random.default_rng(132)
    t = tarr(n)

    s = 0.55 * osc_saw(110.0, n) + 0.30 * osc_saw(165.0, n, 0.2) + 0.18 * osc_saw(220.0, n, 0.6)
    s = lp(s, 1800, 2)
    # AM modulation (8.5 Hz -> 17 cycles in 2 s, still crossfaded)
    s *= 0.7 + 0.3 * np.sin(TWO_PI * 8.5 * t)
    # fan noise
    fan = norm(band(white(n, rng), 600, 4000)) * (0.55 + 0.45 * np.sin(TWO_PI * 8.5 * t + 0.6)) * 0.22
    s += fan
    s += 0.20 * np.sin(TWO_PI * 55.0 * t)
    s = soft_clip(s * 1.3, 1.0)
    st = np.stack([s, np.roll(s, 13)], axis=1)
    return xfade_loop(st, n, ns(0.04))


# ============================================================================
#  ambience
# ============================================================================
def _rain_channel(n, rng, seed):
    t = tarr(n)
    # 1. high hiss
    hiss = norm(band(white(n, rng), 1400, 11000, 2))
    hiss *= 0.55 + 0.10 * np.sin(TWO_PI * 0.07 * t) + 0.05 * np.sin(TWO_PI * 0.23 * t + 1.1)
    # 2. mid patter
    pat = norm(band(white(n, rng), 500, 3500, 2))
    mod = lp(white(n, rng), 40)
    mod = 0.6 + 0.4 * norm(mod)
    pat *= mod
    # 3. low rumble
    rum = norm(lp(brown(n, rng), 130, 4))
    rum *= 0.5 + 0.5 * np.sin(TWO_PI * 0.045 * t + 2.0)
    # 4. droplets
    drops = np.zeros(n)
    count = int(28 * n / SR)
    for _ in range(count):
        at = rng.integers(0, n - ns(0.05))
        ln = ns(rng.uniform(0.018, 0.045))
        f = rng.uniform(1600, 6500)
        d = np.sin(TWO_PI * f * tarr(ln) + rng.uniform(0, 6))
        d *= perc(ln, rng.uniform(0.004, 0.014), 0.0003)
        drops[at:at + ln] += d * rng.uniform(0.05, 0.35)
    drops = hp(drops, 900)
    return 0.55 * hiss + 0.35 * pat + 0.55 * rum + 0.5 * norm(drops)


def gen_amb_rain():
    dur = 30.0
    n = ns(dur)
    xf = ns(0.6)
    total = n + xf
    L = _rain_channel(total, np.random.default_rng(201), 201)
    R = _rain_channel(total, np.random.default_rng(202), 202)
    st = np.stack([L, R], axis=1)
    st = st / max(1e-9, np.max(np.abs(st)))
    return xfade_loop(st, n, xf)


def gen_amb_city():
    dur = 30.0
    n = ns(dur)
    xf = ns(0.6)
    total = n + xf
    t = tarr(total)
    rng = np.random.default_rng(203)

    def one(seed_off):
        r = np.random.default_rng(210 + seed_off)
        s = np.zeros(total)
        # mains hum + harmonics (integer cycles over the 30 s loop -> seamless)
        for f, a in [(50.0, 1.0), (100.0, 0.55), (150.0, 0.28), (200.0, 0.15), (250.0, 0.08)]:
            s += a * np.sin(TWO_PI * f * t + r.uniform(0, 6))
        s *= 0.7 + 0.3 * np.sin(TWO_PI * (2.0 / dur) * t + r.uniform(0, 6))
        # electric buzz
        buzz = osc_saw(100.0, total) * 0.10
        buzz *= 0.5 + 0.5 * np.sign(np.sin(TWO_PI * 100.0 * t)) * 0.6
        s += lp(buzz, 1200, 2) * 0.5
        # air / distant traffic
        air = norm(lp(white(total, r), 420, 2)) * 0.5
        air *= 0.6 + 0.4 * np.sin(TWO_PI * 0.03 * t + r.uniform(0, 6))
        s += air
        # very distant siren
        sl = total
        ts = tarr(sl)
        fs = 640.0 + 180.0 * np.sin(TWO_PI * 0.09 * ts + 0.5) + 40 * np.sin(TWO_PI * 0.21 * ts)
        sire = np.sin(TWO_PI * np.cumsum(fs) / SR) * np.clip(np.sin(TWO_PI * 0.055 * ts), 0, 1) ** 2
        sire = lp(sire, 1600, 2)
        s += 0.05 * sire
        return s

    L = one(0)
    R = one(1)
    st = np.stack([L, R], axis=1)
    st = st / max(1e-9, np.max(np.abs(st)))
    return xfade_loop(st, n, xf)


# ============================================================================
#  music
# ============================================================================
def _bass_note(f, dur, rng):
    n = ns(dur)
    t = tarr(n)
    sig = 0.75 * osc_saw(f, n) + 0.35 * osc_saw(f * 1.004, n, 0.3)
    sig += 0.45 * np.sin(TWO_PI * (f * 0.5) * t)
    bright = lp(sig, 1400, 2)
    dark = lp(sig, 320, 2)
    mixenv = np.exp(-t / 0.09)
    sig = bright * mixenv + dark * (1 - mixenv)
    sig = soft_clip(sig * 1.7, 1.1) * 0.7
    return taper(sig * perc(n, 0.26, 0.004), 6.0)


def _pad_chord(midis, dur, rng, cutoff=2300.0):
    n = ns(dur)
    acc = np.zeros(n)
    for m in midis:
        f = note(m)
        for det, ph0 in [(-0.006, 0.0), (0.0, 0.3), (0.0065, 0.66)]:
            acc += osc_saw(f * (1 + det), n, ph0)
    acc /= (len(midis) * 3.0)
    acc = lp(acc, cutoff, 2)
    return acc * adsr(n, 0.35, 0.5, 0.75, 0.55)


def _pluck(f, dur, rng):
    n = ns(dur)
    t = tarr(n)
    sig = 0.55 * np.sin(TWO_PI * f * t) + 0.35 * osc_saw(f * 1.002, n) + 0.18 * np.sin(TWO_PI * f * 2.0 * t)
    sig = lp(sig, 4200, 2)
    sig = soft_clip(sig * 1.2, 0.9)
    return taper(sig * perc(n, 0.15, 0.002), 6.0)


def _kick(rng, dur=0.42, f_hi=120.0, f_lo=46.0, dec=0.22):
    n = ns(dur)
    t = tarr(n)
    f = f_lo + (f_hi - f_lo) * np.exp(-t / 0.032)
    body = np.sin(TWO_PI * np.cumsum(f) / SR) * np.exp(-t / dec)
    click = hp(white(n, rng), 3000) * perc(n, 0.0035, 0.0002)
    return taper(soft_clip((body + 0.5 * click) * 1.15, 0.9), 8.0)


def _snare(rng, dur=0.3, tone_f=190.0, dec=0.11, bright=1800.0):
    n = ns(dur)
    t = tarr(n)
    nz = norm(bp(white(n, rng), bright, 0.9)) * perc(n, dec, 0.0006)
    body = np.sin(TWO_PI * tone_f * t) * perc(n, dec * 0.55, 0.001)
    return taper(soft_clip((0.85 * nz + 0.5 * body) * 1.15, 0.9), 6.0)


def _hat(rng, dur=0.07, dec=0.025, hi=8000.0):
    n = ns(dur)
    return taper(norm(hp(white(n, rng), hi, 4)) * perc(n, dec, 0.0003), 4.0)


def _clang(rng, dur=0.5, base=520.0, dec=0.25, drive=1.3):
    n = ns(dur)
    t = tarr(n)
    s = np.zeros(n)
    for ratio, amp, d in [(1.0, 1.0, 1.0), (1.53, 0.6, 0.7), (2.31, 0.45, 0.55),
                          (3.77, 0.3, 0.4), (5.13, 0.18, 0.3)]:
        f = base * ratio
        s += amp * np.sin(TWO_PI * f * t + rng.uniform(0, 6)) * np.exp(-t / (dec * d))
    s = soft_clip(s * drive, 1.0)
    return taper(norm(s), 8.0)


def _add_buf(buf, send, sig, at, gain=1.0, pan=0.0, snd=0.0):
    i = int(round(at * SR))
    if i < 0 or i >= len(buf):
        return
    m = min(len(sig), len(buf) - i)
    if m <= 0:
        return
    seg = sig[:m] * gain
    l = np.cos((pan + 1.0) * 0.25 * np.pi)
    r = np.sin((pan + 1.0) * 0.25 * np.pi)
    buf[i:i + m, 0] += seg * l
    buf[i:i + m, 1] += seg * r
    if send is not None and snd > 0:
        send[i:i + m, 0] += seg * l * snd
        send[i:i + m, 1] += seg * r * snd


def gen_music_loop():
    BPM = 84.0
    beat = 60.0 / BPM
    bar = 4.0 * beat
    bars = 12
    N = int(round(bars * bar * SR))
    tail = 3.0
    total = N + ns(tail)
    dry = np.zeros((total, 2))
    send = np.zeros((total, 2))
    rng = np.random.default_rng(20261125)

    # Am - F - C - G  (one chord per bar, 3 cycles)
    prog = [
        ([57, 60, 64], 33, [69, 72, 76, 81]),   # Am  : A3 C4 E4 / A1 / arp
        ([53, 57, 60], 29, [65, 69, 72, 77]),   # F   : F3 A3 C4 / F1
        ([48, 52, 55], 36, [60, 64, 67, 72]),   # C   : C3 E3 G3 / C2
        ([55, 59, 62], 31, [67, 71, 74, 79]),   # G   : G3 B3 D4 / G1
    ]

    for b in range(bars):
        t0 = b * bar
        chord, root, arp = prog[b % 4]

        # ---- pad ----
        pad = _pad_chord(chord, bar * 1.05, rng, 2200)
        _add_buf(dry, send, pad, t0, 0.38, 0.0, 0.30)
        pad2 = _pad_chord(chord, bar * 1.05, rng, 1700)
        _add_buf(dry, send, pad2, t0, 0.16, -0.35, 0.25)
        _add_buf(dry, send, pad2, t0, 0.16, 0.35, 0.25)

        # ---- bass : 8th notes ----
        for e in range(8):
            at = t0 + e * (beat * 0.5)
            g = 0.62 if e % 2 == 0 else 0.46
            m = root + (7 if (e == 7 and b % 4 == 3) else 0)
            bs = _bass_note(note(m), beat * 0.48, rng)
            _add_buf(dry, send, bs, at, g, 0.0, 0.06)

        # root sub drone
        sub = np.sin(TWO_PI * note(root - 12) * tarr(ns(bar))) * adsr(ns(bar), 0.2, 0.4, 0.7, 0.4)
        _add_buf(dry, send, sub, t0, 0.10, 0.0, 0.0)

        # ---- arp : 16ths ----
        seq = [0, 1, 2, 3, 2, 1, 2, 3, 1, 2, 3, 2, 0, 1, 2, 1]
        for k in range(16):
            at = t0 + k * (beat * 0.25)
            m = arp[seq[k] % len(arp)]
            p = _pluck(note(m), 0.30, rng)
            pan = -0.45 if k % 2 == 0 else 0.45
            _add_buf(dry, send, p, at, 0.20, pan, 0.18)

        # ---- drums ----
        for k in range(16):
            at = t0 + k * (beat * 0.25)
            if k in (0, 8) or (k == 14 and b % 2 == 1):
                _add_buf(dry, send, _kick(rng), at, 0.85, 0.0, 0.10)
            if k in (4, 12):
                _add_buf(dry, send, _snare(rng), at, 0.52, 0.0, 0.32)
            if k % 2 == 0:
                g = 0.10 if k % 4 == 0 else 0.07
                _add_buf(dry, send, _hat(rng), at, g, 0.25 if k % 4 else -0.2, 0.06)
            elif k in (3, 7, 11, 15) and b % 2 == 0:
                _add_buf(dry, send, _hat(rng, 0.05, 0.014), at, 0.035, 0.4, 0.05)

        # fill on last bar of each 4-bar phrase
        if b % 4 == 3:
            for k in range(12, 16):
                at = t0 + k * (beat * 0.25)
                _add_buf(dry, send, _snare(rng, 0.18, 240, 0.06, 2400), at, 0.22 + 0.03 * (k - 12), 0.0, 0.2)

    # dotted-8th ping-pong delay on the arp send
    d = int(round(0.75 * beat * SR))
    wet = np.zeros_like(send)
    prev = send.copy()
    for k in range(1, 5):
        g = 0.38 ** k
        sh = np.zeros_like(send)
        sh[k * d:, 0] = prev[:-k * d, 0]
        sh[k * d:, 1] = prev[:-k * d, 1]
        if k % 2 == 0:
            sh = sh[:, ::-1]
        wet += g * sh
    send = send + 0.6 * wet

    ir = make_ir(2.6, 0.9, 0.02, 4200, 77)
    m = dry + 0.55 * np.stack([fftconvolve(send[:, 0], ir[:, 0])[:total],
                               fftconvolve(send[:, 1], ir[:, 1])[:total]], axis=1)
    m = wrap_tail(m, N)
    m = cyclic_hp(m, 32.0, 4)
    return m


def gen_music_boss():
    BPM = 140.0
    beat = 60.0 / BPM
    bar = 4.0 * beat
    bars = 18
    N = int(round(bars * bar * SR))
    tail = 2.5
    total = N + ns(tail)
    dry = np.zeros((total, 2))
    send = np.zeros((total, 2))
    rng = np.random.default_rng(777)

    # Dm | Bb | Dm | C   (2 bars each)
    prog = [([50, 53, 57], 26), ([46, 50, 53], 22), ([50, 53, 57], 26), ([48, 52, 55], 24)]

    for b in range(bars):
        t0 = b * bar
        chord, root = prog[(b // 2) % 4]

        # ---- bass : driving 16ths ----
        for k in range(16):
            at = t0 + k * (beat * 0.25)
            f = note(root + (12 if k % 8 == 7 else 0))
            nlen = ns(beat * 0.22)
            t = tarr(nlen)
            sig = osc_saw(f, nlen) + 0.5 * osc_saw(f * 1.006, nlen, 0.4)
            sig = soft_clip(sig * 2.6, 1.8)
            sig = lp(sig, 900, 2)
            sig = sig * perc(nlen, 0.10, 0.002)
            _add_buf(dry, send, sig, at, 0.45 if k % 4 == 0 else 0.34, 0.0, 0.05)

        # ---- sub ----
        sub = np.sin(TWO_PI * note(root - 12) * tarr(ns(bar))) * adsr(ns(bar), 0.05, 0.3, 0.8, 0.2)
        _add_buf(dry, send, sub, t0, 0.30, 0.0, 0.0)

        # ---- pad stab ----
        for at in (t0, t0 + beat * 2):
            stb = _pad_chord(chord, beat * 0.9, rng, 3000)
            stb *= perc(ns(beat * 0.9), 0.22, 0.005) * 2.0
            _add_buf(dry, send, stb, at, 0.20, 0.0, 0.25)

        # ---- drums ----
        for k in range(16):
            at = t0 + k * (beat * 0.25)
            if k % 4 == 0:
                _add_buf(dry, send, _kick(rng, 0.45, 130, 44, 0.26), at, 1.0, 0.0, 0.08)
            if k == 10 and b % 2 == 0:
                _add_buf(dry, send, _kick(rng, 0.3, 150, 55, 0.14), at, 0.55, 0.0, 0.05)
            if k in (4, 12):
                sn = _snare(rng, 0.28, 200, 0.10, 1700)
                _add_buf(dry, send, sn, at, 0.62, 0.0, 0.30)
                _add_buf(dry, send, _clang(rng, 0.35, 780, 0.12), at, 0.14, 0.3, 0.2)
            if k % 2 == 0:
                _add_buf(dry, send, _hat(rng, 0.06, 0.012, 8000), at, 0.11, -0.3, 0.05)
            if k in (3, 11) and b % 2 == 1:
                _add_buf(dry, send, _clang(rng, 0.6, 420, 0.18), at, 0.22, 0.45 if k == 3 else -0.45, 0.28)

        # industrial metallic hits every 2 bars
        if b % 2 == 1:
            _add_buf(dry, send, _clang(rng, 0.9, 180, 0.3, 1.6), t0 + beat * 3.5, 0.20, 0.0, 0.4)

        # siren bed : 2 bars on, 2 bars off
        if (b // 2) % 2 == 0:
            ln = ns(bar * 2)
            tt_ = tarr(ln)
            fs = 520.0 + 260.0 * np.sin(TWO_PI * 0.55 * tt_)
            sir = np.sin(TWO_PI * np.cumsum(fs) / SR) * 0.5
            sir += 0.3 * np.sin(TWO_PI * np.cumsum(fs * 2.01) / SR)
            sir = lp(sir, 2400, 2) * adsr(ln, 0.3, 0.2, 0.8, 0.4)
            _add_buf(dry, send, sir, t0, 0.10, 0.0, 0.4)

        # noise riser into every 8-bar section
        if b % 8 == 7:
            ln = ns(bar)
            tt_ = tarr(ln)
            rz = band(white(ln, rng), 400, 9000) * (tt_ / bar) ** 2.2
            _add_buf(dry, send, norm(rz), t0, 0.16, 0.0, 0.35)

    ir = make_ir(2.2, 0.7, 0.015, 5200, 88)
    m = dry + 0.45 * np.stack([fftconvolve(send[:, 0], ir[:, 0])[:total],
                               fftconvolve(send[:, 1], ir[:, 1])[:total]], axis=1)
    m = wrap_tail(m, N)
    m = cyclic_hp(m, 32.0, 4)
    return m


# ============================================================================
#  finalise / verify / main
# ============================================================================
def finalize(x, peak_db=-3.0, loop=False, fade_in=0.0015, fade_out=0.05, hpf=20.0):
    x = np.asarray(x, dtype=np.float64)
    if x.ndim == 1:
        x = np.stack([x, x], axis=1)
    n = len(x)
    # DC removal
    x = x - np.mean(x, axis=0, keepdims=True)
    # very low rumble cleanup (keeps DC offset out of the 16 bit file)
    if hpf:
        if loop:
            # steady filter state on both ends -> the loop point stays periodic
            x = cyclic_hp(x, hpf, 2)
        else:
            for c in range(x.shape[1]):
                x[:, c] = hp(x[:, c], hpf, 2)
    if not loop:
        nfi = min(ns(fade_in), n // 2)
        nfo = min(ns(fade_out), n // 2)
        if nfi > 1:
            x[:nfi] *= np.linspace(0.0, 1.0, nfi)[:, None]
        if nfo > 1:
            x[n - nfo:] *= np.linspace(1.0, 0.0, nfo)[:, None] ** 1.2
    pk = float(np.max(np.abs(x)))
    if pk > 1e-9:
        x = x * (db2lin(peak_db) / pk)
    return x


def write_wav(path, x):
    pcm = np.clip(np.round(x * 32767.0), -32768, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(x.shape[1])
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def verify(path, is_loop):
    with wave.open(path, "rb") as w:
        nf = w.getnframes()
        ch = w.getnchannels()
        sr = w.getframerate()
        sw = w.getsampwidth()
        raw = w.readframes(nf)
    data = np.frombuffer(raw, dtype="<i2").astype(np.float64) / 32768.0
    data = data.reshape(-1, ch)
    peak = float(np.max(np.abs(data)))
    rms_v = float(np.sqrt(np.mean(data ** 2)))
    step = float(abs(data[0, 0] - data[-1, 0]))
    d = np.abs(np.diff(data[:, 0]))
    maxd = float(np.max(d)) + 1e-12
    # 0 dB = the seam step is no steeper than a normal waveform slope,
    # > ~3.5 dB means a genuine discontinuity (click) at the loop point
    seam_db = 20.0 * np.log10(max(step, 1e-12) / maxd)
    head = data[:ns(0.02)]
    tail = data[-ns(0.02):]
    hr = float(np.sqrt(np.mean(head ** 2)))
    tr = float(np.sqrt(np.mean(tail ** 2)))
    return dict(nf=nf, ch=ch, sr=sr, sw=sw, peak=peak, rms=rms_v,
                seam=seam_db, seam_abs=to_db(step), head=hr, tail=tr,
                dur=nf / float(sr), size=os.path.getsize(path))


MANIFEST = [
    # name                     generator                 peak   loop
    ("amb_rain.wav",           gen_amb_rain,             -3.0,  True),
    ("amb_city.wav",           gen_amb_city,             -3.0,  True),
    ("music_loop.wav",         gen_music_loop,           -6.0,  True),
    ("music_boss.wav",         gen_music_boss,           -6.0,  True),

    ("sfx_rifle.wav",          gen_sfx_rifle,            -3.0,  False),
    ("sfx_shotgun.wav",        gen_sfx_shotgun,          -3.0,  False),
    ("sfx_smg.wav",            gen_sfx_smg,              -3.0,  False),
    ("sfx_rail.wav",           gen_sfx_rail,             -3.0,  False),
    ("sfx_reload.wav",         gen_sfx_reload,           -3.0,  False),
    ("sfx_dry.wav",            gen_sfx_dry,              -3.0,  False),
    ("sfx_hit.wav",            gen_sfx_hit,              -3.0,  False),
    ("sfx_headshot.wav",       gen_sfx_headshot,         -3.0,  False),
    ("sfx_kill.wav",           gen_sfx_kill,             -3.0,  False),
    ("sfx_explosion.wav",      gen_sfx_explosion,        -3.0,  False),
    ("sfx_enemy_shot.wav",     gen_sfx_enemy_shot,       -3.0,  False),
    ("sfx_boss_roar.wav",      gen_sfx_boss_roar,        -3.0,  False),
    ("sfx_hurt.wav",           gen_sfx_hurt,             -3.0,  False),
    ("sfx_heartbeat.wav",      gen_sfx_heartbeat,        -3.0,  True),

    ("sfx_step_wet1.wav",      lambda: gen_step(140),    -3.0,  False),
    ("sfx_step_wet2.wav",      lambda: gen_step(141),    -3.0,  False),
    ("sfx_step_wet3.wav",      lambda: gen_step(142),    -3.0,  False),
    ("sfx_jump.wav",           gen_sfx_jump,             -3.0,  False),
    ("sfx_land.wav",           gen_sfx_land,             -3.0,  False),
    ("sfx_ui_hover.wav",       gen_sfx_ui_hover,         -3.0,  False),
    ("sfx_ui_click.wav",       gen_sfx_ui_click,         -3.0,  False),
    ("sfx_pickup.wav",         gen_sfx_pickup,           -3.0,  False),
    ("sfx_upgrade.wav",        gen_sfx_upgrade,          -3.0,  False),
    ("sfx_wave.wav",           gen_sfx_wave,             -3.0,  False),
    ("sfx_alarm.wav",          gen_sfx_alarm,            -3.0,  True),
    ("sfx_thunder1.wav",       lambda: gen_thunder(150, 3.0, 0.9),  -3.0, False),
    ("sfx_thunder2.wav",       lambda: gen_thunder(151, 2.4, 0.55), -3.0, False),
    ("sfx_victory.wav",        gen_sfx_victory,          -3.0,  False),
    ("sfx_defeat.wav",         gen_sfx_defeat,           -3.0,  False),
    ("sfx_drone_hum.wav",      gen_sfx_drone_hum,        -3.0,  True),
]


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    rows = []
    total_dur = 0.0
    total_size = 0
    print("NEON RAIN :: generating %d audio files" % len(MANIFEST))
    print("-" * 108)
    for name, fn, peak_db, is_loop in MANIFEST:
        raw = fn()
        x = finalize(raw, peak_db=peak_db, loop=is_loop)
        path = os.path.join(OUT_DIR, name)
        write_wav(path, x)
        v = verify(path, is_loop)
        total_dur += v["dur"]
        total_size += v["size"]
        flag = ""
        if v["peak"] < db2lin(-20):
            flag += " LOW-PEAK!"
        if v["rms"] < db2lin(-50):
            flag += " SILENT!"
        if is_loop and v["seam"] > 3.0:
            flag += " SEAM!"
        if is_loop and v["head"] < 1e-5 and v["tail"] < 1e-5:
            flag += " LOOP-GAP"
        if not is_loop and (v["head"] < 1e-6 and v["tail"] < 1e-6 and v["rms"] < db2lin(-40)):
            flag += " QUIET!"
        rows.append((name, v, is_loop, flag))
        print("%-22s %6.2fs %5d %dch pk %6.2f dBFS rms %6.1f dB  loop %7.1f dB%s"
              % (name, v["dur"], v["sr"], v["ch"], to_db(v["peak"]), to_db(v["rms"]),
                 v["seam"] if is_loop else 0.0, flag))

    print("-" * 108)
    print("files: %d   total: %.2f s (%.2f min)   size: %.2f MB"
          % (len(rows), total_dur, total_dur / 60.0, total_size / 1048576.0))
    bad = [r for r in rows if r[3]]
    if bad:
        print("WARNINGS:")
        for n, v, l, f in bad:
            print("   ", n, f)
    else:
        print("all checks passed (peak / rms / loop seam / silence)")


if __name__ == "__main__":
    main()
