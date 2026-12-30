#!/usr/bin/env python3
"""Procedural audio generator for Shinobi Storm.

Synthesises every sound effect and the three music loops from scratch with
numpy (no samples, no external assets) and writes 16-bit WAV files.

Usage:  python3 tools/gen_audio.py [output_dir] [--only=name,name,music_battle]
Default output_dir is <project>/assets/audio.
"""
import os
import struct
import sys
import wave

import numpy as np

SR = 32000
rng = np.random.default_rng(20261213)


# ---------------------------------------------------------------------------
# dsp helpers
# ---------------------------------------------------------------------------
def sec(d):
    return int(round(d * SR))


def tt(d):
    return np.arange(sec(d)) / SR


def filt(x, lo=None, hi=None, order=3):
    n = len(x)
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    H = np.ones_like(f)
    if lo is not None and lo > 0:
        H *= 1.0 / np.sqrt(1.0 + (lo / np.maximum(f, 1e-3)) ** (2 * order))
    if hi is not None and hi > 0:
        H *= 1.0 / np.sqrt(1.0 + (f / hi) ** (2 * order))
    return np.fft.irfft(X * H, n)


def sweep(x, lo_a, hi_a, lo_b, hi_b, order=3, curve=1.5):
    a = filt(x, lo_a, hi_a, order)
    b = filt(x, lo_b, hi_b, order)
    r = np.linspace(0.0, 1.0, len(x)) ** curve
    return a * (1.0 - r) + b * r


def noise(d):
    return rng.uniform(-1.0, 1.0, sec(d))


def tone(f0, f1, d, shape="sine"):
    n = sec(d)
    if f1 != f0:
        f = f0 * (f1 / f0) ** (np.arange(n) / max(1, n - 1))
    else:
        f = np.full(n, float(f0))
    ph = 2 * np.pi * np.cumsum(f) / SR
    if shape == "sine":
        return np.sin(ph)
    if shape == "tri":
        return 2 / np.pi * np.arcsin(np.sin(ph))
    if shape == "saw":
        return 2 * ((ph / (2 * np.pi)) % 1.0) - 1
    if shape == "square":
        return np.sign(np.sin(ph))
    raise ValueError(shape)


def env(d, attack=0.004, decay=None, hold=0.0):
    n = sec(d)
    t = np.arange(n) / SR
    e = np.ones(n)
    if attack > 0:
        e *= np.minimum(1.0, t / attack)
    if decay:
        e *= np.exp(-np.maximum(0.0, t - attack - hold) * decay)
    fade = min(n, sec(0.012))
    e[-fade:] *= np.linspace(1.0, 0.0, fade)
    return e


def mix(*parts):
    n = max(sec(off) + len(s) for s, off, g in parts)
    out = np.zeros(n)
    for s, off, g in parts:
        i = sec(off)
        out[i:i + len(s)] += s * g
    return out


def norm(x, peak=0.9):
    m = np.max(np.abs(x))
    return x * (peak / m) if m > 0 else x


def soft(x, drive=1.5):
    return np.tanh(x * drive) / np.tanh(drive)


def make_ir(dur=1.3, decay=3.6, hi=4800):
    n = sec(dur)
    t = np.arange(n) / SR
    ir = rng.normal(0.0, 1.0, n) * np.exp(-t * decay)
    ir = filt(ir, 180, hi)
    ir[:sec(0.01)] *= np.linspace(0.0, 1.0, sec(0.01))
    return ir / np.sqrt(np.sum(ir ** 2))


IR = make_ir()


def reverb(x, wet=0.2):
    n = len(x) + len(IR) - 1
    N = 1 << (n - 1).bit_length()
    y = np.fft.irfft(np.fft.rfft(x, N) * np.fft.rfft(IR, N), N)[:n]
    out = np.zeros(n)
    out[:len(x)] = x
    return out + wet * y


def reverb_loop(x, wet=0.18):
    """Circular reverb so a looped track wraps its tail seamlessly."""
    n = len(x)
    y = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(IR, n), n)
    return x + wet * y


def write_wav(path, x, loop=False):
    x = np.asarray(x, dtype=np.float64)
    if x.ndim == 1:
        x = x[:, None]
    pcm = (np.clip(x, -1.0, 1.0) * 32767.0).astype("<i2")
    channels = pcm.shape[1]
    data = pcm.tobytes()
    fmt = struct.pack("<HHIIHH", 1, channels, SR, SR * channels * 2, channels * 2, 16)
    chunks = b"fmt " + struct.pack("<I", len(fmt)) + fmt
    if loop:
        smpl = struct.pack("<9I", 0, 0, int(1e9 / SR), 60, 0, 0, 0, 1, 0)
        smpl += struct.pack("<6I", 0, 0, 0, len(pcm), 0, 0)
        chunks += b"smpl" + struct.pack("<I", len(smpl)) + smpl
    chunks += b"data" + struct.pack("<I", len(data)) + data
    if len(data) % 2:
        chunks += b"\0"
    with open(path, "wb") as f:
        f.write(b"RIFF" + struct.pack("<I", 4 + len(chunks)) + b"WAVE" + chunks)


# ---------------------------------------------------------------------------
# sound effects
# ---------------------------------------------------------------------------
def sfx_swing(pitch=1.0):
    d = 0.17
    s = sweep(noise(d), 500 * pitch, 1800 * pitch, 2200 * pitch, 7000 * pitch)
    return s * env(d, 0.02, 16.0)


def sfx_hit():
    d = 0.16
    return mix((filt(noise(d), None, 1900) * env(d, 0.001, 34.0), 0.0, 1.0),
               (tone(190, 70, d) * env(d, 0.001, 26.0), 0.0, 0.9),
               (filt(noise(0.02), 2500, None) * env(0.02, 0.0005, 120.0), 0.0, 0.6))


def sfx_heavy():
    d = 0.36
    return mix((sweep(noise(d), None, 1400, None, 260) * env(d, 0.001, 11.0), 0.0, 1.0),
               (tone(130, 42, d) * env(d, 0.001, 10.0), 0.0, 1.1),
               (tone(320, 90, 0.12, "tri") * env(0.12, 0.001, 28.0), 0.0, 0.5))


def sfx_kunai():
    d = 0.11
    return mix((sweep(noise(d), 2500, 5000, 6000, 11000) * env(d, 0.01, 26.0), 0.0, 1.0),
               (tone(1500, 2600, 0.05, "tri") * env(0.05, 0.002, 50.0), 0.0, 0.25))


def sfx_deflect():
    d = 0.3
    s = sum(np.sin(2 * np.pi * f * tt(d)) * np.exp(-tt(d) * (16 + i * 5)) * a
            for i, (f, a) in enumerate([(2380, 1.0), (3170, 0.7), (4130, 0.5), (5290, 0.35)]))
    return mix((s, 0.0, 1.0), (filt(noise(0.03), 4000, None) * env(0.03, 0.0005, 110.0), 0.0, 0.8))


def sfx_jump():
    d = 0.14
    return tone(270, 620, d, "tri") * env(d, 0.006, 15.0)


def sfx_land():
    d = 0.1
    return mix((filt(noise(d), None, 500) * env(d, 0.001, 40.0), 0.0, 1.0),
               (tone(95, 50, d) * env(d, 0.001, 34.0), 0.0, 0.8))


def sfx_dash():
    d = 0.24
    s = sweep(noise(d), 500, 1500, 1500, 5200, curve=0.7)
    return s * env(d, 0.03, 11.0)


def sfx_poof():
    d = 0.38
    return sweep(noise(d), None, 2400, None, 380) * env(d, 0.025, 9.0)


def sfx_orb():
    d = 0.6
    trem = 0.75 + 0.25 * np.sin(2 * np.pi * 26 * tt(d))
    return mix((tone(170, 940, d, "saw") * env(d, 0.02, 3.5) * trem, 0.0, 0.45),
               (sweep(noise(d), 400, 1200, 2200, 6500) * env(d, 0.03, 4.0), 0.0, 0.9),
               (tone(1200, 2400, d) * env(d, 0.05, 5.0) * trem, 0.0, 0.2))


def sfx_boom():
    d = 0.85
    return mix((sweep(noise(d), None, 1500, None, 110, order=2) * env(d, 0.002, 5.0), 0.0, 1.0),
               (tone(84, 27, 0.65) * env(0.65, 0.002, 5.0), 0.0, 1.2),
               (filt(noise(0.04), 1500, None) * env(0.04, 0.0005, 70.0), 0.0, 0.7))


def sfx_hurt():
    d = 0.22
    return mix((tone(240, 88, d, "square") * env(d, 0.002, 14.0), 0.0, 0.45),
               (filt(noise(0.12), None, 900) * env(0.12, 0.001, 26.0), 0.0, 0.9))


def sfx_pickup():
    parts = [(tone(f, f, 0.14, "tri") * env(0.14, 0.003, 20.0), i * 0.06, 0.8) for i, f in enumerate([660, 880, 1320])]
    return mix(*parts)


def sfx_fail():
    d = 0.13
    return tone(165, 118, d, "square") * env(d, 0.003, 16.0) * 0.6


def sfx_charge():
    d = 0.17
    return tone(115, 265, d) * env(d, 0.02, 10.0)


def crackle(d, density=220.0):
    n = sec(d)
    imp = (rng.uniform(0, 1, n) < density / SR).astype(float) * rng.uniform(-1, 1, n)
    return filt(imp, 2200, None) * 3.0


def sfx_mantle():
    d = 1.3
    return mix((tone(98, 40, d, "saw") * env(d, 0.01, 2.6), 0.0, 0.7),
               (filt(noise(d), None, 420) * env(d, 0.02, 2.4), 0.0, 1.0),
               (tone(220, 1500, d, "saw") * env(d, 0.25, 2.2) * (0.6 + 0.4 * np.sin(2 * np.pi * 31 * tt(d))), 0.0, 0.22),
               (crackle(d, 500) * env(d, 0.05, 2.5), 0.0, 0.6),
               (filt(noise(0.3), None, 900) * env(0.3, 0.001, 10.0), 0.0, 1.0))


def sfx_swap():
    d = 0.34
    return mix((filt(noise(0.05), 800, 2400) * env(0.05, 0.0005, 80.0), 0.0, 1.0),
               (tone(420, 260, 0.07) * env(0.07, 0.001, 40.0), 0.0, 0.8),
               (sweep(noise(d), None, 2000, None, 350) * env(d, 0.02, 9.0), 0.03, 0.8))


def sfx_clones():
    d = 0.4
    return mix((sweep(noise(d), None, 2200, None, 380) * env(d, 0.02, 9.0), 0.0, 0.8),
               (tone(520, 190, 0.12) * env(0.12, 0.003, 22.0), 0.0, 0.7),
               (tone(700, 240, 0.12) * env(0.12, 0.003, 22.0), 0.1, 0.6))


def sfx_ult():
    rise = tone(180, 1300, 0.5, "saw") * env(0.5, 0.05, 0.5) * (0.6 + 0.4 * np.sin(2 * np.pi * (10 + 30 * tt(0.5)) * tt(0.5)))
    parts = [(rise, 0.0, 0.5), (filt(noise(0.5), 600, 5000) * env(0.5, 0.3, 1.0), 0.0, 0.5)]
    for i in range(11):
        s = sweep(noise(0.09), 900, 2600, 3000, 9000) * env(0.09, 0.006, 26.0)
        parts.append((s, 0.5 + i * 0.073, 0.75))
    parts.append((sfx_boom(), 1.3, 1.0))
    parts.append((tone(880, 1760, 0.5) * env(0.5, 0.01, 6.0), 1.3, 0.2))
    return mix(*parts)


def sfx_zap():
    d = 0.17
    return mix((filt(noise(d), 2500, None) * (rng.uniform(0, 1, sec(d)) > 0.45) * env(d, 0.001, 12.0), 0.0, 0.9),
               (tone(950, 190, d, "saw") * env(d, 0.001, 16.0), 0.0, 0.5))


def sfx_thunder():
    d = 1.7
    t = tt(d)
    rumble = filt(noise(d), None, 170, order=2) * (0.5 + 0.5 * np.sin(2 * np.pi * 2.3 * t + 1.0) ** 2) * env(d, 0.03, 1.7)
    return mix((rumble, 0.0, 1.0), (filt(noise(0.22), 900, None) * env(0.22, 0.001, 14.0), 0.0, 0.8),
               (tone(60, 32, 0.9) * env(0.9, 0.01, 3.0), 0.0, 0.9))


def sfx_fire():
    d = 0.85
    return mix((sweep(noise(d), 300, 1500, None, 300) * env(d, 0.03, 3.6), 0.0, 1.0),
               (tone(160, 66, d, "saw") * env(d, 0.03, 4.0), 0.0, 0.35))


def sfx_slam():
    d = 0.55
    return mix((sweep(noise(d), None, 700, None, 70, order=2) * env(d, 0.001, 7.0), 0.0, 1.0),
               (tone(66, 28, 0.45) * env(0.45, 0.001, 7.0), 0.0, 1.3))


def sfx_fuse():
    d = 0.6
    t = tt(d)
    return filt(noise(d), 3800, None) * (0.55 + 0.45 * np.sin(2 * np.pi * 38 * t)) * np.linspace(0.3, 1.0, sec(d)) * env(d, 0.01, 1.0)


def sfx_block():
    d = 0.24
    s = sum(np.sin(2 * np.pi * f * tt(d)) * np.exp(-tt(d) * (20 + i * 6)) * a
            for i, (f, a) in enumerate([(520, 1.0), (1340, 0.7), (2210, 0.45)]))
    return mix((s, 0.0, 1.0), (filt(noise(0.025), 3000, None) * env(0.025, 0.0005, 130.0), 0.0, 0.7))


def sfx_guard_break():
    d = 0.42
    return mix((filt(noise(0.08), 1800, None) * env(0.08, 0.0005, 40.0), 0.0, 1.0),
               (tone(330, 110, d, "tri") * env(d, 0.001, 10.0), 0.0, 0.9),
               (crackle(d, 700) * env(d, 0.001, 9.0), 0.0, 0.7),
               (tone(70, 38, 0.3) * env(0.3, 0.001, 10.0), 0.0, 0.9))


def sfx_blink():
    d = 0.26
    e = np.linspace(0.0, 1.0, sec(d)) ** 2.5
    e[-sec(0.015):] *= np.linspace(1.0, 0.0, sec(0.015))
    return mix((sweep(noise(d), 700, 1800, 2600, 8000) * e, 0.0, 1.0), (tone(300, 1100, d) * e, 0.0, 0.4))


def sfx_seal():
    d = 0.05
    f = rng.uniform(1100, 1400)
    return tone(f, f, d, "square") * env(d, 0.001, 50.0) * 0.5


def sfx_roar():
    d = 1.0
    t = tt(d)
    vib = 1.0 + 0.05 * np.sin(2 * np.pi * 23 * t)
    s = np.sin(2 * np.pi * np.cumsum(110 * (1.0 - 0.5 * t / d) * vib) / SR)
    saw = 2 * ((np.cumsum(110 * (1.0 - 0.5 * t / d) * vib) / SR) % 1.0) - 1
    return soft((s * 0.6 + saw * 0.5 + filt(noise(d), None, 380) * 0.9) * env(d, 0.03, 2.6), 2.2)


def taiko(f=92.0, d=0.6, drive=1.6):
    t = tt(d)
    fr = f * (1.0 + 1.4 * np.exp(-t * 45.0))
    body = np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.exp(-t * 6.5)
    click = filt(noise(d), None, 1400) * np.exp(-t * 70.0) * 0.6
    return soft((body + click) * drive, 1.2)


def sfx_wave_start():
    return mix((taiko(88, 0.6), 0.0, 1.0), (taiko(120, 0.4), 0.16, 0.6),
               (tone(523.25, 523.25, 0.4, "tri") * env(0.4, 0.01, 7.0), 0.05, 0.25),
               (tone(784, 784, 0.5, "tri") * env(0.5, 0.01, 6.0), 0.2, 0.25))


def sfx_wave_clear():
    parts = [(tone(f, f, 0.34, "tri") * env(0.34, 0.004, 9.0), i * 0.09, 0.7) for i, f in enumerate([523.25, 659.25, 783.99, 1046.5])]
    parts.append((tone(1318.5, 1318.5, 0.6) * env(0.6, 0.01, 5.0), 0.36, 0.35))
    return mix(*parts)


def sfx_boss_warning():
    d = 1.9
    t = tt(d)
    drone = (np.sin(2 * np.pi * 55 * t) + np.sin(2 * np.pi * 58.3 * t) + 0.5 * np.sin(2 * np.pi * 110 * t)) * env(d, 0.2, 0.8)
    minor = (tone(220, 220, d, "saw") + tone(233.1, 233.1, d, "saw")) * 0.5
    minor = filt(minor, None, 1300) * env(d, 0.3, 1.0)
    return mix((drone, 0.0, 0.7), (minor, 0.0, 0.35), (taiko(70, 0.7), 0.0, 1.0), (taiko(70, 0.7), 0.42, 0.9), (taiko(62, 0.9), 0.84, 1.0))


def sfx_game_over():
    d = 2.2
    parts = [(tone(f, f, 0.7, "tri") * env(0.7, 0.01, 4.0), i * 0.26, 0.7) for i, f in enumerate([392.0, 329.6, 261.6, 196.0])]
    parts.append((tone(73.4, 55, d) * env(d, 0.1, 1.2), 0.0, 0.6))
    return mix(*parts)


def sfx_ui_move():
    return tone(880, 880, 0.045, "tri") * env(0.045, 0.002, 50.0)


def sfx_ui_select():
    return mix((tone(660, 660, 0.07, "tri") * env(0.07, 0.002, 22.0), 0.0, 0.8), (tone(990, 990, 0.1, "tri") * env(0.1, 0.002, 18.0), 0.055, 0.8))


def sfx_ui_back():
    return mix((tone(520, 520, 0.07, "tri") * env(0.07, 0.002, 22.0), 0.0, 0.8), (tone(390, 390, 0.1, "tri") * env(0.1, 0.002, 18.0), 0.055, 0.8))


def sfx_perfect():
    """Bright rising chime for a perfect dodge."""
    parts = [(filt(noise(0.25), 5000, None) * env(0.25, 0.001, 16.0), 0.0, 0.25)]
    for i, m in enumerate([81, 88, 93]):
        parts.append((tone(mtof(m), mtof(m), 0.5) * env(0.5, 0.002, 7.0), i * 0.045, 0.5))
    return mix(*parts)


def sfx_counter():
    """Sharp metallic clang for a counter hit."""
    return mix((tone(1900, 1500, 0.3, "tri") * env(0.3, 0.001, 14.0), 0.0, 0.7),
               (tone(2850, 2300, 0.25) * env(0.25, 0.001, 18.0), 0.0, 0.5),
               (filt(noise(0.06), 2500, None) * env(0.06, 0.001, 60.0), 0.0, 0.6))


def sfx_finish():
    """Heavy impact with a rising ring for the last enemy of a wave."""
    return mix((tone(140, 38, 0.9) * env(0.9, 0.002, 4.5), 0.0, 1.0),
               (filt(noise(0.5), 200, 3000) * env(0.5, 0.001, 9.0), 0.0, 0.7),
               (tone(880, 1760, 0.5, "tri") * env(0.5, 0.01, 6.0), 0.05, 0.3))


def sfx_mission():
    """Three-note fanfare for a completed mission."""
    parts = []
    for st, m in [(0.0, 76), (0.11, 81), (0.22, 88)]:
        parts.append((tone(mtof(m), mtof(m), 0.45, "tri") * env(0.45, 0.003, 6.0), st, 0.6))
        parts.append((tone(mtof(m + 12), mtof(m + 12), 0.4) * env(0.4, 0.003, 8.0), st, 0.25))
    return mix(*parts)


def sfx_buy():
    return mix((tone(660, 990, 0.16, "tri") * env(0.16, 0.002, 14.0), 0.0, 0.7),
               (tone(1320, 1320, 0.25) * env(0.25, 0.002, 10.0), 0.09, 0.5),
               (shaker(0.08), 0.0, 0.3))


def sfx_rank():
    """Stamp and sparkle for a wave rank."""
    return mix((tone(220, 110, 0.2) * env(0.2, 0.001, 18.0), 0.0, 0.8),
               (filt(noise(0.08), 800, 6000) * env(0.08, 0.001, 40.0), 0.0, 0.5),
               (tone(1568, 2093, 0.4) * env(0.4, 0.004, 8.0), 0.04, 0.4))


def sfx_tstep():
    """Lightning crack and whoosh for the Thunder Step."""
    return mix((filt(noise(0.05), 3000, None) * env(0.05, 0.0005, 70.0), 0.0, 1.0),
               (sweep(noise(0.3), 400, 1500, 2000, 9000) * env(0.3, 0.01, 9.0), 0.0, 0.7),
               (tone(1800, 400, 0.22, "saw") * env(0.22, 0.001, 14.0), 0.0, 0.35))


SFX = {
    "swing": (sfx_swing, 0.55, 0.0), "swing2": (lambda: sfx_swing(1.25), 0.5, 0.0),
    "hit": (sfx_hit, 0.85, 0.0), "heavy": (sfx_heavy, 0.95, 0.05), "kunai": (sfx_kunai, 0.5, 0.0),
    "deflect": (sfx_deflect, 0.6, 0.1), "jump": (sfx_jump, 0.45, 0.0), "land": (sfx_land, 0.5, 0.0),
    "dash": (sfx_dash, 0.6, 0.0), "poof": (sfx_poof, 0.7, 0.05), "orb": (sfx_orb, 0.8, 0.08),
    "boom": (sfx_boom, 1.0, 0.1), "hurt": (sfx_hurt, 0.8, 0.0), "pickup": (sfx_pickup, 0.6, 0.12),
    "fail": (sfx_fail, 0.5, 0.0), "charge": (sfx_charge, 0.3, 0.0), "mantle": (sfx_mantle, 1.0, 0.15),
    "swap": (sfx_swap, 0.75, 0.05), "clones": (sfx_clones, 0.75, 0.08), "ult": (sfx_ult, 1.0, 0.1),
    "zap": (sfx_zap, 0.6, 0.0), "thunder": (sfx_thunder, 0.9, 0.2), "fire": (sfx_fire, 0.8, 0.05),
    "slam": (sfx_slam, 1.0, 0.08), "fuse": (sfx_fuse, 0.5, 0.0), "block": (sfx_block, 0.7, 0.08),
    "guard_break": (sfx_guard_break, 0.9, 0.1), "blink": (sfx_blink, 0.6, 0.05), "seal": (sfx_seal, 0.35, 0.0),
    "roar": (sfx_roar, 0.95, 0.15), "wave_start": (sfx_wave_start, 0.85, 0.15), "wave_clear": (sfx_wave_clear, 0.7, 0.25),
    "boss_warning": (sfx_boss_warning, 0.95, 0.25), "game_over": (sfx_game_over, 0.8, 0.3),
    "ui_move": (sfx_ui_move, 0.35, 0.0), "ui_select": (sfx_ui_select, 0.5, 0.0), "ui_back": (sfx_ui_back, 0.5, 0.0),
    "perfect": (sfx_perfect, 0.8, 0.2), "counter": (sfx_counter, 0.85, 0.08), "finish": (sfx_finish, 1.0, 0.2),
    "mission": (sfx_mission, 0.8, 0.2), "buy": (sfx_buy, 0.7, 0.1), "rank": (sfx_rank, 0.8, 0.12),
    "tstep": (sfx_tstep, 0.9, 0.1),
}


# ---------------------------------------------------------------------------
# instruments
# ---------------------------------------------------------------------------
def mtof(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


def pluck(freq, dur, bright=0.6, decay=0.996, amp=1.0):
    n = max(2, int(round(SR / freq)))
    buf = rng.uniform(-1.0, 1.0, n)
    for _ in range(int((1.0 - bright) * 6)):
        buf = 0.5 * (buf + np.roll(buf, 1))
    buf -= buf.mean()
    periods = int(dur * SR / n) + 3
    out = np.empty(periods * n)
    for i in range(periods):
        out[i * n:(i + 1) * n] = buf
        buf = decay * 0.5 * (buf + np.roll(buf, 1))
    ratio = (SR / freq) / n
    out_len = sec(dur)
    idx = np.arange(out_len) / ratio
    y = np.interp(idx, np.arange(len(out)), out)
    fade = min(out_len, sec(0.02))
    y[-fade:] *= np.linspace(1.0, 0.0, fade)
    return y * amp


def shime(d=0.12):
    t = tt(d)
    return (tone(520, 330, d) * np.exp(-t * 38) + filt(noise(d), 1200, 5200) * np.exp(-t * 55) * 0.7)


def shaker(d=0.05):
    return filt(noise(d), 6000, None) * np.exp(-tt(d) * 90)


def bass(freq, d):
    s = tone(freq, freq, d, "tri") * 0.8 + tone(freq, freq, d, "saw") * 0.25
    return filt(s, None, 420) * env(d, 0.006, 3.0)


def flute(freq, d, vib=0.012):
    t = tt(d)
    scoop = 1.0 - 0.035 * np.exp(-t * 28.0)
    vibr = 1.0 + vib * np.minimum(1.0, t / 0.25) * np.sin(2 * np.pi * 5.6 * t)
    ph = 2 * np.pi * np.cumsum(freq * scoop * vibr) / SR
    s = np.sin(ph) + 0.22 * np.sin(2 * ph) + 0.08 * np.sin(3 * ph)
    breath = filt(noise(d), 1800, 6000) * 0.07
    e = np.minimum(1.0, t / 0.07) * np.clip((d - t) / 0.09, 0.0, 1.0)
    return (s + breath) * e


def pad(freqs, d):
    t = tt(d)
    s = sum(tone(f * 1.004, f * 1.004, d, "saw") + tone(f * 0.996, f * 0.996, d, "saw") for f in freqs) / (2 * len(freqs))
    s = filt(s, None, 900)
    return s * np.minimum(1.0, t / 0.9) * np.clip((d - t) / 0.9, 0.0, 1.0)


def stab(freqs, d=0.35):
    s = sum(tone(f, f, d, "saw") for f in freqs) / len(freqs)
    return filt(s, None, 2400) * env(d, 0.004, 9.0)


class Track:
    """A stereo loop buffer with wrapped (seamless) placement of notes."""

    def __init__(self, length):
        self.n = length
        self.buf = np.zeros((length, 2))

    def add(self, sig, start, gain=1.0, pan=0.0):
        i0 = int(round(start)) % self.n
        th = (pan + 1.0) * np.pi / 4.0
        gl, gr = np.cos(th) * gain * 1.414, np.sin(th) * gain * 1.414
        idx = (i0 + np.arange(len(sig))) % self.n
        np.add.at(self.buf[:, 0], idx, sig * gl)
        np.add.at(self.buf[:, 1], idx, sig * gr)

    def seq(self, inst, notes, beat, gain=1.0, pan=0.0, **kw):
        for start, dur, midi in notes:
            self.add(inst(mtof(midi), dur * beat, **kw), start * beat, gain, pan)

    def finish(self, wet=0.18, peak=0.86):
        out = np.stack([reverb_loop(self.buf[:, 0], wet), reverb_loop(self.buf[:, 1], wet)], axis=1)
        out = np.tanh(out * 1.15) / np.tanh(1.15)
        return out * (peak / np.max(np.abs(out)))


# ---------------------------------------------------------------------------
# music
# ---------------------------------------------------------------------------
BATTLE_MELODY = [
    (0, 1.5, 74), (1.5, 0.5, 75), (2, 2, 79),
    (4, 1, 81), (5, 0.5, 79), (5.5, 0.5, 75), (6, 2, 74),
    (8, 1.5, 70), (9.5, 0.5, 74), (10, 2, 75),
    (12, 1, 79), (13, 1, 75), (14, 1, 74), (15, 1, 70),
    (16, 1.5, 67), (17.5, 0.5, 70), (18, 2, 74),
    (20, 1, 79), (21, 0.5, 81), (21.5, 0.5, 79), (22, 2, 74),
    (24, 1, 81), (25, 1, 82), (26, 1.5, 81), (27.5, 0.5, 79),
    (28, 3, 81), (31, 1, 79),
    (32, 1.5, 86), (33.5, 0.5, 82), (34, 2, 81),
    (36, 1, 79), (37, 0.5, 81), (37.5, 0.5, 79), (38, 2, 75),
    (40, 1.5, 75), (41.5, 0.5, 79), (42, 1, 82), (43, 1, 81),
    (44, 2, 79), (46, 1, 75), (47, 1, 74),
    (48, 1, 74), (49, 1, 79), (50, 1, 82), (51, 1, 86),
    (52, 1.5, 82), (53.5, 0.5, 81), (54, 2, 79),
    (56, 1, 81), (57, 1, 79), (58, 1, 75), (59, 1, 74),
    (60, 3, 74), (63, 0.5, 75), (63.5, 0.5, 74),
]

BOSS_MELODY = [
    (0, 0.5, 74), (0.5, 0.5, 75), (1, 0.5, 74), (1.5, 0.5, 72), (2, 1, 74), (3, 1, 69),
    (4, 0.5, 70), (4.5, 0.5, 72), (5, 0.5, 74), (5.5, 0.5, 75), (6, 2, 74),
    (8, 0.5, 77), (8.5, 0.5, 75), (9, 0.5, 74), (9.5, 0.5, 72), (10, 1, 74), (11, 1, 79),
    (12, 1, 77), (13, 1, 75), (14, 2, 74),
    (16, 0.5, 74), (16.5, 0.5, 75), (17, 0.5, 77), (17.5, 0.5, 79), (18, 1, 81), (19, 1, 79),
    (20, 0.5, 77), (20.5, 0.5, 75), (21, 0.5, 74), (21.5, 0.5, 72), (22, 2, 74),
    (24, 1, 70), (25, 1, 74), (26, 1, 75), (27, 1, 79),
    (28, 1.5, 77), (29.5, 0.5, 75), (30, 2, 74),
    (32, 0.5, 81), (32.5, 0.5, 79), (33, 0.5, 77), (33.5, 0.5, 75), (34, 1, 74), (35, 1, 81),
    (36, 0.5, 82), (36.5, 0.5, 81), (37, 0.5, 79), (37.5, 0.5, 77), (38, 2, 79),
    (40, 0.5, 77), (40.5, 0.5, 75), (41, 0.5, 74), (41.5, 0.5, 72), (42, 1, 74), (43, 1, 79),
    (44, 1, 77), (45, 1, 79), (46, 1, 81), (47, 1, 82),
    (48, 0.5, 86), (48.5, 0.5, 82), (49, 0.5, 81), (49.5, 0.5, 79), (50, 1, 77), (51, 1, 79),
    (52, 0.5, 81), (52.5, 0.5, 79), (53, 0.5, 77), (53.5, 0.5, 75), (54, 2, 74),
    (56, 0.5, 75), (56.5, 0.5, 77), (57, 0.5, 79), (57.5, 0.5, 81), (58, 1, 82), (59, 1, 81),
    (60, 2, 79), (62, 2, 74),
]

TITLE_MELODY = [
    (0, 3, 69), (3, 1, 70), (4, 2, 67), (6, 2, 69),
    (8, 3, 74), (11, 1, 75), (12, 4, 74),
    (16, 3, 79), (19, 1, 81), (20, 2, 82), (22, 2, 81),
    (24, 3, 79), (27, 1, 75), (28, 4, 74),
    (32, 3, 69), (35, 1, 70), (36, 2, 74), (38, 2, 75),
    (40, 3, 79), (43, 1, 75), (44, 4, 74),
]

ARP = {
    "d": [0, 7, 12, 13, 19, 13, 12, 7],
    "bb": [0, 7, 12, 15, 19, 15, 12, 7],
    "g": [0, 7, 12, 15, 19, 15, 12, 7],
    "a": [0, 5, 10, 12, 17, 12, 10, 5],
    "eb": [0, 7, 12, 15, 19, 15, 12, 7],
}


def music_battle():
    bpm = 138.0
    beat = 60.0 / bpm
    bars = 16
    tr = Track(sec(bars * 4 * beat))
    step = beat / 4.0
    roots = ["d", "d", "bb", "bb", "g", "g", "a", "a", "d", "d", "eb", "eb", "g", "g", "a", "a"]
    root_midi = {"d": 38, "bb": 34, "g": 43, "a": 45, "eb": 39}
    for bar in range(bars):
        b0 = bar * 4 * beat
        r = root_midi[roots[bar]]
        late = bar >= 8
        for s, g in [(0, 1.0), (8, 0.95), (4, 0.6), (12, 0.65)]:
            tr.add(taiko(88, 0.55), b0 + s * step, 0.9 * g, -0.1)
        for s in ([3, 6, 10, 14] if not late else [2, 3, 6, 7, 10, 11, 14, 15]):
            tr.add(taiko(128, 0.3, 1.2), b0 + s * step, 0.38, 0.25)
        if bar % 4 == 3:
            for i, s in enumerate([12, 13, 14, 15]):
                tr.add(taiko(100, 0.3), b0 + s * step, 0.5 + i * 0.12, 0.0)
        for s in [2, 6, 10, 14]:
            tr.add(shime(), b0 + s * step, 0.3, 0.35)
        for s in range(0, 16, 2 if not late else 1):
            tr.add(shaker(), b0 + s * step, 0.11 if s % 4 == 0 else 0.07, -0.4)
        for s in range(0, 16, 2):
            m = r + (12 if s in (6, 14) else 0)
            tr.add(bass(mtof(m), beat * 0.48), b0 + s * step, 0.5, 0.0)
        for i, iv in enumerate(ARP[roots[bar]]):
            tr.add(pluck(mtof(r + 24 + iv), beat * 0.9, bright=0.75, decay=0.9955), b0 + i * 2 * step, 0.3 if i % 2 == 0 else 0.22, -0.35)
        if late:
            riff = [0, 12, 7, 12, 13, 12, 7, 12, 0, 12, 7, 12, 15, 12, 10, 7]
            for i, iv in enumerate(riff):
                tr.add(pluck(mtof(r + 36 + iv), beat * 0.3, bright=0.9, decay=0.992), b0 + i * step, 0.17, 0.45)
    tr.seq(flute, BATTLE_MELODY, beat, 0.42, 0.1)
    return tr.finish(0.2)


def music_boss():
    bpm = 152.0
    beat = 60.0 / bpm
    bars = 16
    tr = Track(sec(bars * 4 * beat))
    step = beat / 4.0
    roots = ["d", "d", "eb", "d", "d", "d", "bb", "a", "d", "d", "eb", "d", "g", "eb", "a", "d"]
    root_midi = {"d": 38, "bb": 34, "g": 43, "a": 45, "eb": 39}
    for bar in range(bars):
        b0 = bar * 4 * beat
        r = root_midi[roots[bar]]
        for s, g in [(0, 1.0), (6, 0.8), (8, 0.95), (11, 0.7), (14, 0.8)]:
            tr.add(taiko(78, 0.5, 2.0), b0 + s * step, 0.95 * g, -0.05)
        for s in range(16):
            if s % 2 == 1 or bar >= 8:
                tr.add(taiko(150, 0.18, 1.2), b0 + s * step, 0.22, 0.3)
        for s in [4, 12]:
            tr.add(shime(0.14), b0 + s * step, 0.38, 0.3)
        for s in range(16):
            tr.add(shaker(0.04), b0 + s * step, 0.09 if s % 2 else 0.06, -0.45)
        riff = [0, 0, 12, 0, 1, 0, 12, 0, 0, 0, 12, 0, 3, 0, 1, 0]
        for i, iv in enumerate(riff):
            tr.add(bass(mtof(r + iv), step * 0.9), b0 + i * step, 0.42, 0.0)
        if bar % 2 == 0:
            tr.add(stab([mtof(r + 24), mtof(r + 31), mtof(r + 36)], 0.4), b0, 0.22, 0.2)
        for i, iv in enumerate(ARP["d" if roots[bar] == "d" else roots[bar]]):
            tr.add(pluck(mtof(r + 24 + iv), beat * 0.6, bright=0.85, decay=0.994), b0 + i * 2 * step, 0.24, -0.4)
        if bar >= 4:
            run = [0, 12, 15, 12, 19, 12, 15, 12, 24, 19, 15, 12, 15, 12, 7, 12]
            for i, iv in enumerate(run):
                tr.add(pluck(mtof(r + 36 + iv), step * 0.9, bright=0.92, decay=0.991), b0 + i * step, 0.15, 0.5)
    tr.seq(flute, BOSS_MELODY, beat, 0.4, 0.1)
    tr.seq(lambda f, d: flute(f, d, 0.02), [(s, d, m - 12) for s, d, m in BOSS_MELODY], beat, 0.2, -0.2)
    return tr.finish(0.16)


def music_title():
    bpm = 72.0
    beat = 60.0 / bpm
    bars = 12
    tr = Track(sec(bars * 4 * beat))
    chords = [("d", 38, [50, 57, 62, 63]), ("bb", 34, [46, 55, 58, 62]), ("g", 43, [43, 55, 58, 62]), ("a", 45, [45, 50, 55, 57])]
    prog = [0, 1, 2, 3, 0, 1, 2, 3, 0, 1, 2, 3]
    for bar in range(bars):
        b0 = bar * 4 * beat
        name, r, pad_notes = chords[prog[bar]]
        tr.add(pad([mtof(m) for m in pad_notes], beat * 4.2), b0, 0.34, 0.0)
        for i, iv in enumerate(ARP[name]):
            tr.add(pluck(mtof(r + 24 + iv), beat * 1.6, bright=0.55, decay=0.9972), b0 + i * beat * 0.5, 0.3 if i % 2 == 0 else 0.2, -0.3 if i % 2 == 0 else 0.3)
        if bar % 2 == 0:
            tr.add(taiko(70, 0.9, 1.2), b0, 0.5, 0.0)
            tr.add(taiko(70, 0.7, 1.0), b0 + beat * 2.5, 0.28, 0.1)
        wind = filt(noise(beat * 4.0), 300, 1400) * np.sin(np.pi * np.arange(sec(beat * 4.0)) / sec(beat * 4.0)) ** 2
        tr.add(wind, b0, 0.1, 0.5 if bar % 2 else -0.5)
    tr.seq(flute, TITLE_MELODY, beat, 0.36, 0.1)
    return tr.finish(0.3, 0.8)


# Moonlit Bamboo Grove: the "in" scale (A B C E F) over a nimble taiko groove.
NIGHT_MELODY = [
    (0, 1, 69), (1, 0.5, 71), (1.5, 0.5, 72), (2, 2, 76),
    (4, 1, 77), (5, 0.5, 76), (5.5, 0.5, 72), (6, 2, 71),
    (8, 1, 69), (9, 0.5, 72), (9.5, 0.5, 76), (10, 2, 81),
    (12, 1, 77), (13, 1, 76), (14, 1, 72), (15, 1, 71),
    (16, 1.5, 69), (17.5, 0.5, 71), (18, 2, 72),
    (20, 1, 76), (21, 0.5, 77), (21.5, 0.5, 81), (22, 2, 76),
    (24, 1, 77), (25, 1, 76), (26, 1, 72), (27, 1, 69),
    (28, 2, 71), (30, 1, 72), (31, 1, 71),
    (32, 1, 69), (33, 0.5, 71), (33.5, 0.5, 72), (34, 2, 76),
    (36, 1, 81), (37, 0.5, 77), (37.5, 0.5, 76), (38, 2, 72),
    (40, 1, 76), (41, 1, 77), (42, 1, 81), (43, 1, 84),
    (44, 3, 81), (47, 1, 76),
]

# Stormkeep Rooftops: relentless, with a high line that climbs and falls.
STORM_MELODY = [
    (0, 0.5, 74), (0.5, 0.5, 77), (1, 1, 81), (2, 0.5, 79), (2.5, 0.5, 77), (3, 1, 74),
    (4, 0.5, 77), (4.5, 0.5, 81), (5, 1, 86), (6, 2, 84),
    (8, 0.5, 82), (8.5, 0.5, 81), (9, 1, 79), (10, 0.5, 77), (10.5, 0.5, 76), (11, 1, 74),
    (12, 2, 73), (14, 1, 76), (15, 1, 79),
    (16, 0.5, 81), (16.5, 0.5, 82), (17, 1, 81), (18, 0.5, 79), (18.5, 0.5, 77), (19, 1, 74),
    (20, 0.5, 77), (20.5, 0.5, 81), (21, 1, 86), (22, 2, 88),
    (24, 1, 86), (25, 1, 84), (26, 1, 82), (27, 1, 81),
    (28, 2, 79), (30, 1, 77), (31, 1, 74),
    (32, 0.5, 74), (32.5, 0.5, 77), (33, 1, 81), (34, 0.5, 86), (34.5, 0.5, 84), (35, 1, 81),
    (36, 0.5, 82), (36.5, 0.5, 81), (37, 1, 79), (38, 2, 77),
    (40, 0.5, 76), (40.5, 0.5, 79), (41, 1, 82), (42, 1, 81), (43, 1, 79),
    (44, 3, 74), (47, 1, 73),
]

ARP.update({"f": [0, 7, 12, 15, 19, 15, 12, 7], "c": [0, 7, 12, 16, 19, 16, 12, 7], "e": [0, 7, 12, 15, 19, 15, 12, 7]})


def music_night():
    bpm = 150.0
    beat = 60.0 / bpm
    bars = 12
    tr = Track(sec(bars * 4 * beat))
    step = beat / 4.0
    roots = ["a", "a", "f", "g", "a", "a", "f", "g", "a", "c", "f", "g"]
    root_midi = {"a": 45, "f": 41, "g": 43, "c": 48}
    for bar in range(bars):
        b0 = bar * 4 * beat
        r = root_midi[roots[bar]]
        late = bar >= 6
        for s, g in [(0, 1.0), (6, 0.7), (8, 0.9), (14, 0.6)]:
            tr.add(taiko(96, 0.45), b0 + s * step, 0.8 * g, -0.1)
        for s in ([3, 10, 11] if not late else [2, 3, 6, 7, 10, 11, 14, 15]):
            tr.add(taiko(140, 0.25, 1.2), b0 + s * step, 0.34, 0.3)
        for s in [2, 6, 10, 14]:
            tr.add(shime(0.1), b0 + s * step, 0.32, 0.35)
        for s in range(0, 16, 2):
            tr.add(shaker(0.04), b0 + s * step, 0.1 if s % 4 == 0 else 0.06, -0.4)
        for s in range(0, 16, 2):
            m = r + (12 if s in (6, 14) else 0)
            tr.add(bass(mtof(m), beat * 0.45), b0 + s * step, 0.5, 0.0)
        for i, iv in enumerate(ARP[roots[bar]]):
            tr.add(pluck(mtof(r + 24 + iv), beat * 0.8, bright=0.8, decay=0.995), b0 + i * 2 * step, 0.3 if i % 2 == 0 else 0.2, -0.35)
        if late:
            riff = [0, 12, 7, 12, 10, 12, 7, 12, 0, 12, 7, 12, 15, 12, 10, 7]
            for i, iv in enumerate(riff):
                tr.add(pluck(mtof(r + 36 + iv), beat * 0.3, bright=0.92, decay=0.992), b0 + i * step, 0.16, 0.45)
    tr.seq(flute, NIGHT_MELODY, beat, 0.4, 0.1)
    return tr.finish(0.22)


def music_storm():
    bpm = 162.0
    beat = 60.0 / bpm
    bars = 12
    tr = Track(sec(bars * 4 * beat))
    step = beat / 4.0
    roots = ["d", "d", "bb", "c", "d", "d", "bb", "c", "d", "f", "g", "a"]
    root_midi = {"d": 38, "bb": 34, "c": 36, "f": 41, "g": 43, "a": 45}
    for bar in range(bars):
        b0 = bar * 4 * beat
        r = root_midi[roots[bar]]
        late = bar >= 4
        for s in range(0, 16, 4):
            tr.add(taiko(80, 0.5, 2.0), b0 + s * step, 0.95, -0.05)
        for s in [2, 6, 10, 14]:
            tr.add(taiko(110, 0.3, 1.5), b0 + s * step, 0.6, 0.1)
        if late:
            for s in [3, 7, 11, 15]:
                tr.add(taiko(150, 0.18, 1.2), b0 + s * step, 0.3, 0.3)
        for s in [4, 12]:
            tr.add(shime(0.14), b0 + s * step, 0.4, 0.3)
        for s in range(16):
            tr.add(shaker(0.04), b0 + s * step, 0.09 if s % 2 else 0.06, -0.45)
        for s in range(0, 16, 2):
            m = r + (12 if s in (4, 12) else 0)
            tr.add(bass(mtof(m), step * 1.7), b0 + s * step, 0.44, 0.0)
        if bar % 2 == 0:
            tr.add(stab([mtof(r + 24), mtof(r + 31), mtof(r + 36)], 0.4), b0, 0.2, 0.2)
        for i, iv in enumerate(ARP[roots[bar]]):
            tr.add(pluck(mtof(r + 24 + iv), beat * 0.6, bright=0.88, decay=0.993), b0 + i * 2 * step, 0.24, -0.4)
        if late:
            run = [0, 12, 15, 12, 19, 12, 15, 12, 24, 19, 15, 12, 15, 12, 7, 12]
            for i, iv in enumerate(run):
                tr.add(pluck(mtof(r + 36 + iv), step * 0.9, bright=0.93, decay=0.991), b0 + i * step, 0.15, 0.5)
    tr.seq(flute, STORM_MELODY, beat, 0.38, 0.1)
    tr.seq(lambda f, d: flute(f, d, 0.02), [(s, d, m - 12) for s, d, m in STORM_MELODY], beat, 0.18, -0.2)
    return tr.finish(0.16)


MUSIC = {"battle": music_battle, "boss": music_boss, "title": music_title, "night": music_night, "storm": music_storm}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--only=")]
    only = None
    for a in sys.argv[1:]:
        if a.startswith("--only="):
            only = set(a[7:].split(","))
    out = args[0] if args else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
    out = os.path.abspath(out)
    os.makedirs(out, exist_ok=True)
    for name, (fn, peak, wet) in SFX.items():
        if only and name not in only:
            continue
        x = norm(fn(), peak)
        if wet > 0.0:
            x = norm(reverb(x, wet), peak)
        write_wav(os.path.join(out, name + ".wav"), x)
    for name, fn in MUSIC.items():
        if only and ("music_" + name) not in only:
            continue
        x = fn()
        write_wav(os.path.join(out, "music_" + name + ".wav"), x, loop=True)
        print("music_%s.wav  %.1fs  peak %.2f" % (name, len(x) / SR, np.max(np.abs(x))))
    print("wrote %d files to %s" % (len(SFX) + len(MUSIC), out))


if __name__ == "__main__":
    main()
