"""Synthesizes the placeholder sound effects as 22.05 kHz mono WAVs.

Run:  python tools/audio/make_sfx.py assets/audio

Low sample rate and a little bit-crush on purpose: it matches the PS1 look.
Pure standard library, deterministic (fixed seed).
"""
import math
import os
import random
import struct
import sys
import wave

RATE = 22050
rng = random.Random(93)


def write(path, samples, crush_bits=10):
    step = 2 ** (16 - crush_bits)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        frames = bytearray()
        for s in samples:
            v = int(max(-1.0, min(1.0, s)) * 32767)
            v = (v // step) * step
            frames += struct.pack("<h", v)
        w.writeframes(bytes(frames))
    print(f"{path}: {len(samples) / RATE:.2f} s")


def lowpass(samples, cutoff):
    a = 1.0 - math.exp(-2.0 * math.pi * cutoff / RATE)
    out, y = [], 0.0
    for s in samples:
        y += a * (s - y)
        out.append(y)
    return out


def noise(n):
    return [rng.uniform(-1, 1) for _ in range(n)]


def env(n, attack, decay):
    """Linear attack (s), exponential decay time constant (s)."""
    a = max(1, int(attack * RATE))
    return [(i / a) if i < a else math.exp(-(i - a) / (decay * RATE)) for i in range(n)]


def mix(*tracks):
    n = max(len(t) for t in tracks)
    return [sum(t[i] if i < len(t) else 0.0 for t in tracks) for i in range(n)]


def gunshot():
    n = int(RATE * 1.1)
    crack = [s * e for s, e in zip(noise(n), env(n, 0.0005, 0.035))]
    body = [s * e * 0.9 for s, e in zip(lowpass(noise(n), 1400), env(n, 0.001, 0.12))]
    thump = [math.sin(2 * math.pi * (70 - 30 * i / n) * i / RATE) * e
             for i, e in enumerate(env(n, 0.001, 0.09))]
    tail = [s * e * 0.35 for s, e in zip(lowpass(noise(n), 500), env(n, 0.02, 0.35))]  # room
    return [math.tanh(1.8 * s) for s in mix(crack, body, thump, tail)]


def dry_click():
    n = int(RATE * 0.12)
    a = [s * e for s, e in zip(noise(n), env(n, 0.0002, 0.004))]
    b = [s * e * 0.6 for s, e in zip(lowpass(noise(n), 3000), env(n, 0.0002, 0.012))]
    b = [0.0] * int(RATE * 0.03) + b
    return mix(a, b)


def slash():
    n = int(RATE * 0.32)
    out = []
    raw = noise(n)
    y = 0.0
    for i, s in enumerate(raw):
        t = i / n
        cutoff = 600 + 5000 * math.sin(math.pi * t)          # sweep up then down
        a = 1.0 - math.exp(-2.0 * math.pi * cutoff / RATE)
        y += a * (s - y)
        out.append(y * math.sin(math.pi * t) ** 1.5 * 0.9)
    return out


def thud():
    n = int(RATE * 0.7)
    low = [math.sin(2 * math.pi * (55 - 20 * i / n) * i / RATE) * e
           for i, e in enumerate(env(n, 0.002, 0.15))]
    hit = [s * e * 0.5 for s, e in zip(lowpass(noise(n), 900), env(n, 0.001, 0.05))]
    return [math.tanh(1.5 * s) for s in mix(low, hit)]


def pickup():
    n = int(RATE * 0.35)
    a = [math.sin(2 * math.pi * 1800 * i / RATE) * e * 0.4 for i, e in enumerate(env(n, 0.001, 0.06))]
    b = [math.sin(2 * math.pi * 2650 * i / RATE) * e * 0.3 for i, e in enumerate(env(n, 0.001, 0.09))]
    scrape = [s * e * 0.3 for s, e in zip(lowpass(noise(n), 2500), env(n, 0.01, 0.05))]
    return mix(a, b, scrape)


def glass_smash():
    n = int(RATE * 0.9)
    crack = [s * e for s, e in zip(noise(n), env(n, 0.0003, 0.03))]
    shards = [0.0] * n
    for _ in range(40):                       # many small bright tinkles
        start = int(rng.uniform(0.0, 0.5) * RATE)
        f = rng.uniform(2500, 6500)
        amp = rng.uniform(0.05, 0.2)
        dec = rng.uniform(0.02, 0.08)
        for i in range(start, min(n, start + int(0.25 * RATE))):
            t = (i - start) / RATE
            shards[i] += math.sin(2 * math.pi * f * t) * amp * math.exp(-t / dec)
    hiss = [s * e * 0.3 for s, e in zip(noise(n), env(n, 0.001, 0.15))]
    return [math.tanh(1.4 * s) for s in mix(crack, shards, hiss)]


def can_clatter():
    n = int(RATE * 0.8)
    out = [0.0] * n
    t0 = 0.0
    for k in range(5):                        # bounces, closer together and quieter
        start = int(t0 * RATE)
        amp = 0.7 * (0.6 ** k)
        for f, a in ((820, 1.0), (1370, 0.6), (2210, 0.35)):
            for i in range(start, min(n, start + int(0.12 * RATE))):
                t = (i - start) / RATE
                out[i] += math.sin(2 * math.pi * f * t) * a * amp * math.exp(-t / 0.03)
        t0 += 0.16 * (0.7 ** k)
    tick = [s * e * 0.4 for s, e in zip(noise(n), env(n, 0.0002, 0.01))]
    return [math.tanh(s) for s in mix(out, tick)]


def locker():
    n = int(RATE * 0.6)
    clank = [math.sin(2 * math.pi * 180 * i / RATE) * e * 0.6 for i, e in enumerate(env(n, 0.001, 0.08))]
    ring = [math.sin(2 * math.pi * 640 * i / RATE) * e * 0.25 for i, e in enumerate(env(n, 0.001, 0.12))]
    rattle = [s * e * 0.35 for s, e in zip(lowpass(noise(n), 1800), env(n, 0.002, 0.06))]
    creak = [math.sin(2 * math.pi * (300 + 80 * math.sin(i / 900)) * i / RATE) * 0.12
             * math.sin(math.pi * min(1.0, i / (0.35 * RATE))) for i in range(int(0.35 * RATE))]
    return [math.tanh(1.3 * s) for s in mix(creak, [0.0] * int(0.25 * RATE) + clank,
                                            [0.0] * int(0.25 * RATE) + ring,
                                            [0.0] * int(0.25 * RATE) + rattle)]


def screech():
    """The 3.5 s high-pitched screech from the Blue test log."""
    n = int(RATE * 3.5)
    out = []
    for i in range(n):
        t = i / RATE
        f = 2400 + 600 * math.sin(2 * math.pi * 0.7 * t) + 150 * math.sin(2 * math.pi * 23 * t)
        ph = 2 * math.pi * f * t
        v = math.sin(ph) * 0.5 + math.sin(ph * 1.51) * 0.25 + math.sin(ph * 2.03) * 0.15
        fade = min(1.0, t / 0.08) * min(1.0, (3.5 - t) / 0.15)
        out.append(v * fade)
    grit = [x * 0.2 for x in noise(n)]
    return [math.tanh(1.6 * s) * 0.8 for s in mix(out, grit)]


def wind_loop():
    """8 s of low wind that loops seamlessly (cross-faded ends)."""
    n = int(RATE * 8)
    base = lowpass(noise(n + RATE), 260)
    gust = [0.6 + 0.4 * math.sin(2 * math.pi * i / n * 3 + 1.3) * math.sin(2 * math.pi * i / n * 2) for i in range(n + RATE)]
    raw = [b * g * 2.2 for b, g in zip(base, gust)]
    fade = RATE
    loop = raw[:n]
    for i in range(fade):  # Cross-fade the tail into the head.
        a = i / fade
        loop[i] = raw[n + i] * (1 - a) + raw[i] * a
    return loop


def hum_loop():
    """4 s of low electrical hum with a faint rattle, for the tunnel."""
    n = int(RATE * 4)
    hum = [math.sin(2 * math.pi * 50 * i / RATE) * 0.25 + math.sin(2 * math.pi * 100 * i / RATE) * 0.12
           + math.sin(2 * math.pi * 150 * i / RATE) * 0.05 for i in range(n)]
    air = [x * 0.6 for x in lowpass(noise(n), 400)]
    return mix(hum, air)


def door_open():
    n = int(RATE * 1.3)
    creak = []
    for i in range(n):
        t = i / RATE
        f = 180 + 120 * math.sin(2 * math.pi * 1.6 * t) + 40 * math.sin(2 * math.pi * 9 * t)
        amp = math.sin(math.pi * min(1.0, t / 1.1)) * 0.35
        creak.append((math.sin(2 * math.pi * f * t) + 0.5 * math.sin(4 * math.pi * f * t)) * amp)
    latch = [s * e * 0.6 for s, e in zip(noise(n), env(n, 0.0003, 0.015))]
    return [math.tanh(1.4 * s) for s in mix(latch, creak)]


def door_locked():
    n = int(RATE * 0.5)
    out = [0.0] * n
    for k in range(3):
        start = int(k * 0.12 * RATE)
        for i in range(start, min(n, start + int(0.08 * RATE))):
            t = (i - start) / RATE
            out[i] += (math.sin(2 * math.pi * 210 * t) * 0.5 + rng.uniform(-0.3, 0.3)) * math.exp(-t / 0.025)
    return [math.tanh(1.5 * s) for s in out]


def groan():
    """A distant, enormous groan for the crawler."""
    n = int(RATE * 4.0)
    out = []
    for i in range(n):
        t = i / RATE
        f = 38 + 10 * math.sin(2 * math.pi * 0.25 * t) + 4 * math.sin(2 * math.pi * 3.1 * t)
        amp = math.sin(math.pi * t / 4.0) ** 1.5
        out.append((math.sin(2 * math.pi * f * t) + 0.6 * math.sin(2 * math.pi * f * 2.02 * t)
                    + 0.3 * math.sin(2 * math.pi * f * 3.1 * t)) * amp * 0.45)
    rumble = [x * 0.5 for x in lowpass(noise(n), 120)]
    return [math.tanh(1.3 * s) for s in mix(out, rumble)]


def giant_breath():
    """6 s loop: something with lungs the size of a hall, breathing in and out."""
    n = int(RATE * 6)
    air = lowpass(lowpass(noise(n), 180), 140)
    out = []
    for i in range(n):
        t = i / RATE
        phase = t / 6.0
        swell = 0.5 - 0.5 * math.cos(2 * math.pi * phase)  # one breath per loop, seamless
        rattle = 1.0 + 0.5 * math.sin(2 * math.pi * 11 * t) * max(0.0, swell - 0.6)
        tone = math.sin(2 * math.pi * 31 * t) * 0.25 * swell
        out.append((air[i] * 3.0 * rattle + tone) * (0.15 + 0.85 * swell))
    return [math.tanh(1.5 * s) * 0.9 for s in out]


def giant_rumble():
    """2.6 s: the air pushed ahead of a descending hand."""
    n = int(RATE * 2.6)
    low = lowpass(noise(n), 90)
    whoosh = noise(n)
    out = []
    y = 0.0
    for i in range(n):
        t = i / RATE
        rise = (t / 2.6) ** 2
        c = 0.02 + 0.25 * rise  # filter opens as it falls
        y += c * (whoosh[i] - y)
        out.append(low[i] * 4.0 * (0.3 + rise) + y * 1.2 * rise
                   + math.sin(2 * math.pi * (28 + 20 * rise) * t) * 0.3 * rise)
    return [math.tanh(1.4 * s) * 0.9 for s in out]


def giant_slam():
    """5 s: the hand hits the ground."""
    n = int(RATE * 5.0)
    out = []
    for i in range(n):
        t = i / RATE
        f = 22 + 45 * math.exp(-t / 0.25)
        out.append(math.sin(2 * math.pi * f * t) * math.exp(-t / 1.2) * 1.4)
    crack = [s * e * 1.2 for s, e in zip(noise(n), env(n, 0.001, 0.08))]
    tail = [s * 3.0 * math.exp(-(i / RATE) / 1.8) for i, s in enumerate(lowpass(noise(n), 120))]
    hiss = [s * 0.25 * min(1.0, (i / RATE) / 0.3) * math.exp(-(i / RATE) / 1.5)
            for i, s in enumerate(noise(n))]  # sand raining back down
    return [math.tanh(1.6 * s) for s in mix(mix(out, crack), mix(tail, hiss))]


def sand_wind():
    """8 s of hissing, gusting wind over sand; loops seamlessly."""
    n = int(RATE * 8)
    raw_n = n + RATE
    hiss = noise(raw_n)
    body = lowpass(noise(raw_n), 400)
    raw = []
    y = 0.0
    for i in range(raw_n):
        g = 0.55 + 0.45 * math.sin(2 * math.pi * i / n * 2 + 0.4) * math.sin(2 * math.pi * i / n * 3)
        y += 0.08 * (hiss[i] - y)
        raw.append((y * 0.9 * g + body[i] * 1.6 * g))
    loop = raw[:n]
    for i in range(RATE):
        a = i / RATE
        loop[i] = raw[n + i] * (1 - a) + raw[i] * a
    return loop


def crickets():
    """8 s loop of evening crickets: a few insects chirping out of step."""
    n = int(RATE * 8)
    out = [0.0] * n
    for k in range(7):
        f = rng.uniform(3800, 5200)
        rate = rng.uniform(1.4, 2.6)  # chirps per second
        phase = rng.uniform(0, 1)
        amp = rng.uniform(0.05, 0.12)
        for i in range(n):
            t = i / RATE
            c = (t * rate + phase) % 1.0
            if c < 0.18:  # a chirp: a few fast pulses
                pulse = 0.5 + 0.5 * math.sin(2 * math.pi * 45 * t)
                out[i] += math.sin(2 * math.pi * f * t) * pulse * amp * math.sin(math.pi * c / 0.18)
    bed = [x * 0.15 for x in lowpass(noise(n), 300)]
    return mix(out, bed)


def windmill_creak():
    """6 s loop: a dry metal creak twice a turn, wind in the blades."""
    n = int(RATE * 6)
    out = [0.0] * n
    for start_s in (0.4, 3.4):
        start = int(start_s * RATE)
        dur = int(0.9 * RATE)
        for i in range(dur):
            t = i / RATE
            f = 520 + 140 * math.sin(2 * math.pi * 1.3 * t) + 60 * math.sin(2 * math.pi * 17 * t)
            a = math.sin(math.pi * i / dur) * 0.22
            out[start + i] += (math.sin(2 * math.pi * f * t) + 0.4 * math.sin(2 * math.pi * f * 2.7 * t)) * a
    air = [x * 0.5 for x in lowpass(noise(n), 500)]
    return [math.tanh(1.3 * s) for s in mix(out, air)]


def crowd_shuffle():
    """6 s loop: many feet moving through dry grass at once."""
    n = int(RATE * 6)
    out = [0.0] * n
    for k in range(260):
        start = rng.randrange(0, n - int(0.25 * RATE))
        dur = int(rng.uniform(0.06, 0.2) * RATE)
        amp = rng.uniform(0.05, 0.16)
        for i in range(dur):
            out[start + i] += rng.uniform(-1, 1) * amp * math.sin(math.pi * i / dur)
    soft = lowpass(out, 2200)
    return [math.tanh(2.0 * s) for s in soft]


def engine_loop():
    """2 s loop: an old petrol engine idling; pitch it up in Godot for speed."""
    n = int(RATE * 2)
    out = []
    for i in range(n):
        t = i / RATE
        f = 32.0  # Firing rate: one cycle per beat, so the loop is seamless.
        beat = (t * f) % 1.0
        pulse = math.exp(-beat * 7.0)
        out.append(0.55 * pulse * math.sin(TWO_PI_F(t, 64.0)) + 0.25 * math.sin(TWO_PI_F(t, 32.0)))
    rough = [o + 0.18 * r for o, r in zip(out, lowpass(noise(n), 400))]
    return [math.tanh(1.6 * s) for s in lowpass(rough, 1400)]


def TWO_PI_F(t, f):
    return 2.0 * math.pi * f * t


def car_door():
    """A heavy old car door: a latch click and a thump."""
    n = int(RATE * 0.6)
    click = [s * e for s, e in zip(noise(n), env(n, 0.001, 0.01))]
    thump = [math.sin(TWO_PI_F(i / RATE, 70.0)) * e for i, e in enumerate(env(n, 0.002, 0.08))]
    body = [s * e * 0.5 for s, e in zip(lowpass(noise(n), 600), env(n, 0.002, 0.06))]
    return [math.tanh(1.5 * s) for s in mix([c * 0.4 for c in click], thump, body)]


def lift_ding():
    """One soft chime, two partials, long tail."""
    n = int(RATE * 2.0)
    e = env(n, 0.003, 0.6)
    return [0.45 * e[i] * (math.sin(TWO_PI_F(i / RATE, 880.0)) + 0.5 * math.sin(TWO_PI_F(i / RATE, 1320.0)))
            for i in range(n)]


def lift_motor():
    """4 s loop: cable sheaves turning, a low motor whine, rattling rails."""
    n = int(RATE * 4)
    whine = [0.25 * math.sin(TWO_PI_F(i / RATE, 110.0)) + 0.12 * math.sin(TWO_PI_F(i / RATE, 220.0))
             for i in range(n)]
    rattle = [s * (0.6 + 0.4 * math.sin(TWO_PI_F(i / RATE, 3.0))) for i, s in enumerate(lowpass(noise(n), 900))]
    return [math.tanh(1.4 * s) for s in mix(whine, [r * 0.5 for r in rattle])]


def breaker():
    """A big knife switch thrown: a metal clack, then the mains coming on."""
    n = int(RATE * 1.8)
    clack = [s * e for s, e in zip(noise(n), env(n, 0.0005, 0.02))]
    hum = [0.35 * math.sin(TWO_PI_F(i / RATE, 60.0)) * min(1.0, max(0.0, (i / RATE - 0.15) * 3))
           * math.exp(-max(0.0, i / RATE - 0.6) * 1.5) for i in range(n)]
    return [math.tanh(1.5 * s) for s in mix(clack, hum)]


def power_down():
    """Mains dying: a hum sliding down in pitch to nothing, a last click."""
    n = int(RATE * 2.2)
    out, ph = [], 0.0
    for i in range(n):
        t = i / RATE
        f = 120.0 * math.exp(-t * 1.6)
        ph += 2.0 * math.pi * f / RATE
        out.append(0.5 * math.sin(ph) * math.exp(-t * 1.2))
    click = [0.0] * int(RATE * 2.0) + [s * e for s, e in zip(noise(n), env(n, 0.0005, 0.01))]
    return [math.tanh(1.3 * s) for s in mix(out, click[:n])]


def city_wind():
    """8 s loop: wind between tall buildings, a hollow whistle over it."""
    n = int(RATE * 8)
    base = lowpass(noise(n), 300)
    gust = [0.6 + 0.4 * math.sin(TWO_PI_F(i / RATE, 0.25)) for i in range(n)]
    whistle = [0.06 * math.sin(TWO_PI_F(i / RATE, 520.0 + 30 * math.sin(TWO_PI_F(i / RATE, 0.125))))
               * gust[i] for i in range(n)]
    out = [3.0 * b * g for b, g in zip(base, gust)]
    out = mix(out, whistle)
    fade = int(RATE * 0.5)  # Cross-fade the ends so it loops.
    for i in range(fade):
        w = i / fade
        out[i] = out[i] * w + out[n - fade + i] * (1 - w)
    return [math.tanh(1.5 * s) for s in out[:n - fade]]


def sigh():
    """A long, low exhale, as if something finally put down a weight."""
    n = int(RATE * 2.6)
    breath = lowpass(noise(n), 700)
    out = []
    for i in range(n):
        t = i / RATE
        e = min(1.0, t / 0.25) * math.exp(-max(0.0, t - 0.25) * 1.4)
        tone = 0.12 * math.sin(TWO_PI_F(t, 92.0 - 18.0 * t))
        out.append((2.2 * breath[i] + tone) * e)
    return [math.tanh(1.2 * s) for s in out]


def rail_shot():
    """The Tears revolver: a magnetic snap and a needle's hiss, not a bang."""
    n = int(RATE * 0.5)
    snap = [math.sin(TWO_PI_F(i / RATE, 1800.0 - 2600.0 * i / RATE)) * e
            for i, e in enumerate(env(n, 0.0005, 0.03))]
    hiss = [s * e * 0.35 for s, e in zip(noise(n), env(n, 0.002, 0.12))]
    return [math.tanh(1.4 * s) for s in mix(snap, hiss)]


def safe_open():
    """Tumblers clicking into place, a heavy bolt, a door on stiff hinges."""
    n = int(RATE * 2.0)
    out = [0.0] * n
    for k, t0 in enumerate((0.0, 0.18, 0.36, 0.54)):
        i0 = int(t0 * RATE)
        for i in range(int(0.02 * RATE)):
            out[i0 + i] += rng.uniform(-1, 1) * 0.5 * (1 - i / (0.02 * RATE))
    i0 = int(0.8 * RATE)
    for i in range(int(0.15 * RATE)):
        out[i0 + i] += math.sin(TWO_PI_F(i / RATE, 90.0)) * 0.7 * math.exp(-i / (0.04 * RATE))
    i0 = int(1.05 * RATE)
    for i in range(n - i0):
        t = i / RATE
        out[i0 + i] += 0.25 * math.sin(TWO_PI_F(t, 300.0 + 120.0 * math.sin(TWO_PI_F(t, 3.0)))) * math.exp(-t * 2.5)
    return [math.tanh(1.3 * s) for s in out]


def office_hum():
    """4 s loop: fluorescent tubes buzzing over an empty office."""
    n = int(RATE * 4)
    out = [0.22 * math.sin(TWO_PI_F(i / RATE, 120.0)) + 0.08 * math.sin(TWO_PI_F(i / RATE, 240.0))
           + 0.04 * math.sin(TWO_PI_F(i / RATE, 360.0)) for i in range(n)]
    buzz = lowpass(noise(n), 3000)
    return [math.tanh(1.2 * (o + 0.05 * b)) for o, b in zip(out, buzz)]


def pillar_grind():
    """8 s loop: a stone column the size of a tower turning in its socket."""
    n = int(RATE * 8)
    rumble = lowpass(noise(n), 90)
    grit = lowpass(noise(n), 900)
    out = []
    for i in range(n):
        t = i / RATE
        judder = 0.7 + 0.3 * math.sin(TWO_PI_F(t, 0.5)) * math.sin(TWO_PI_F(t, 1.75))
        out.append(5.0 * rumble[i] * judder + 0.25 * grit[i] * judder ** 3
                   + 0.12 * math.sin(TWO_PI_F(t, 41.0)))
    fade = int(RATE * 0.5)
    for i in range(fade):
        w = i / fade
        out[i] = out[i] * w + out[n - fade + i] * (1 - w)
    return [math.tanh(1.4 * s) for s in out[:n - fade]]


def gate_drone():
    """6 s loop: the chamber's air. Low beating tones, like many people humming far off."""
    n = int(RATE * 6)
    out = []
    for i in range(n):
        t = i / RATE
        v = 0.0
        for f, a in ((55.0, 0.3), (55.5, 0.3), (82.5, 0.18), (110.0, 0.1), (164.5, 0.05)):
            v += a * math.sin(TWO_PI_F(t, f))
        out.append(v * (0.8 + 0.2 * math.sin(TWO_PI_F(t, 1 / 6))))
    return [math.tanh(1.2 * s) for s in out]


def terminal_beep():
    """A CRT terminal accepting a command."""
    n = int(RATE * 0.35)
    a = [0.5 * math.sin(TWO_PI_F(i / RATE, 880.0)) * (1 if i < RATE * 0.12 else 0) for i in range(n)]
    b = [0.5 * math.sin(TWO_PI_F(i / RATE, 660.0)) * (1 if RATE * 0.16 < i < RATE * 0.3 else 0) for i in range(n)]
    return mix(a, b)


def seal_boom():
    """The disc going into the pillar: a deep strike and a long ring."""
    n = int(RATE * 5.0)
    strike = [s * e for s, e in zip(lowpass(noise(n), 400), env(n, 0.002, 0.25))]
    ring = [0.0] * n
    for f, a, d in ((48.0, 0.8, 2.0), (96.5, 0.35, 1.4), (151.0, 0.2, 1.0), (233.0, 0.1, 0.6)):
        for i in range(n):
            ring[i] += a * math.sin(TWO_PI_F(i / RATE, f)) * math.exp(-i / (d * RATE))
    return [math.tanh(1.5 * s) for s in mix([3 * x for x in strike], ring)]


def radio_squelch():
    """A handheld radio keying up: a click and a burst of hiss."""
    n = int(RATE * 0.28)
    click = [s * e for s, e in zip(noise(n), env(n, 0.0003, 0.004))]
    hiss = [s * 0.45 * (1 if i < RATE * 0.2 else math.exp(-(i - RATE * 0.2) / (RATE * 0.02)))
            for i, s in enumerate(lowpass(noise(n), 4500))]
    tone = [0.15 * math.sin(TWO_PI_F(i / RATE, 1150.0)) * (1 if i < RATE * 0.05 else 0) for i in range(n)]
    return mix(click, hiss, tone)


def radio_static():
    """4 s loop: an open radio channel, hiss with a slow wobble and crackles."""
    n = int(RATE * 4)
    hiss = lowpass(noise(n), 3500)
    out = [0.25 * h * (0.75 + 0.25 * math.sin(TWO_PI_F(i / RATE, 0.5))) for i, h in enumerate(hiss)]
    for _ in range(30):
        i0 = rng.randrange(0, n - 200)
        for i in range(rng.randrange(20, 160)):
            out[i0 + i] += rng.uniform(-0.5, 0.5)
    fade = int(RATE * 0.2)
    for i in range(fade):
        w = i / fade
        out[i] = out[i] * w + out[n - fade + i] * (1 - w)
    return out[:n - fade]


def generator_loop():
    """4 s loop: a diesel generator for the floodlights, thudding and rattling."""
    n = int(RATE * 4)
    out = []
    rattle = lowpass(noise(n), 1500)
    for i in range(n):
        t = i / RATE
        pulse = max(0.0, math.sin(TWO_PI_F(t, 25.0))) ** 4
        out.append(0.5 * pulse + 0.15 * math.sin(TWO_PI_F(t, 50.0)) + 0.12 * rattle[i] * pulse)
    return [math.tanh(1.5 * (o - 0.1)) for o in out]


def winch_loop():
    """3 s loop: an electric winch paying out or hauling in: motor whine, gears, drum."""
    n = int(RATE * 3)
    out = []
    grit = lowpass(noise(n), 2000)
    for i in range(n):
        t = i / RATE
        out.append(0.18 * math.sin(TWO_PI_F(t, 310.0)) + 0.1 * math.sin(TWO_PI_F(t, 620.0))
                   + 0.2 * math.sin(TWO_PI_F(t, 46.0)) * (0.6 + 0.4 * math.sin(TWO_PI_F(t, 4.0)))
                   + 0.15 * grit[i])
    return [math.tanh(1.3 * o) for o in out]


def harness_clip():
    """A carabiner snapping shut on a harness."""
    n = int(RATE * 0.35)
    a = [s * e for s, e in zip(noise(n), env(n, 0.0002, 0.006))]
    ring = [0.4 * math.sin(TWO_PI_F(i / RATE, 2900.0)) * math.exp(-i / (RATE * 0.05)) for i in range(n)]
    b = [0.0] * int(RATE * 0.06) + [s * e * 0.6 for s, e in zip(noise(n), env(n, 0.0002, 0.008))]
    return mix(a, ring, b[:n])


def rope_creak():
    """A taut rope creaking under weight."""
    n = int(RATE * 0.9)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / RATE
        f = 140.0 + 60.0 * math.sin(math.pi * t / 0.9)
        ph += 2.0 * math.pi * f / RATE
        e = math.sin(math.pi * t / 0.9) ** 2
        buzz = 1.0 if math.sin(ph) > 0.6 else -0.3
        out.append(0.35 * buzz * e)
    return lowpass(out, 1800)


def flare_strike():
    """A road flare struck: a scrape on the cap, then it catches with a whoosh."""
    n = int(RATE * 1.1)
    scrape_n = int(RATE * 0.18)
    scrape = [s * 0.7 * (0.5 + 0.5 * math.sin(TWO_PI_F(i / RATE, 60.0))) for i, s in enumerate(noise(scrape_n))]
    out = scrape + [0.0] * (n - scrape_n)
    hiss = lowpass(noise(n), 5000)
    for i in range(scrape_n, n):
        t = (i - scrape_n) / RATE
        e = min(1.0, t / 0.05) * (0.45 + 0.55 * math.exp(-t / 0.15))
        out[i] += hiss[i] * e * 0.8 + rng.uniform(-1, 1) * 0.3 * math.exp(-t / 0.03)
    return out


def flare_loop():
    """3 s loop: a flare burning: a fierce hiss full of pops and spits."""
    n = int(RATE * 3)
    hiss = lowpass(noise(n), 6000)
    out = [0.35 * h * (0.85 + 0.15 * math.sin(TWO_PI_F(i / RATE, 7.0))) for i, h in enumerate(hiss)]
    for _ in range(70):
        i0 = rng.randrange(0, n - 400)
        amp = rng.uniform(0.2, 0.6)
        for i in range(rng.randrange(30, 300)):
            out[i0 + i] += amp * rng.uniform(-1, 1) * math.exp(-i / 80.0)
    fade = int(RATE * 0.15)
    for i in range(fade):
        w = i / fade
        out[i] = out[i] * w + out[n - fade + i] * (1 - w)
    return out[:n - fade]


def rope_cut():
    """A knife sawing through a loaded rope: fibres popping, then it parts."""
    n = int(RATE * 1.4)
    out = [0.0] * n
    for k in range(18):
        i0 = int(RATE * (0.05 + k * 0.05 + rng.uniform(0, 0.03)))
        amp = 0.25 + 0.03 * k
        for i in range(int(RATE * 0.02)):
            if i0 + i < n:
                out[i0 + i] += amp * rng.uniform(-1, 1) * math.exp(-i / (RATE * 0.004))
    part = int(RATE * 1.0)
    twang = [0.6 * math.sin(TWO_PI_F(i / RATE, 95.0 - 40.0 * i / RATE)) * math.exp(-i / (RATE * 0.12)) for i in range(n - part)]
    snap = [s * e for s, e in zip(noise(n - part), env(n - part, 0.001, 0.03))]
    for i in range(n - part):
        out[part + i] += twang[i] + snap[i]
    return lowpass(out, 7000)


def radio_voice():
    """6 s loop: a voice through a cheap radio, too muffled to make out:
    syllables of band-limited buzz and breath, with pauses between phrases."""
    n = int(RATE * 6)
    out = [0.0] * n
    breath = lowpass(noise(n), 2500)
    i = 0
    while i < n - RATE // 3:
        words = rng.randrange(3, 9)
        for _ in range(words):
            syl = int(RATE * rng.uniform(0.09, 0.22))
            f0 = rng.uniform(95, 140)
            formant = rng.uniform(500, 1400)
            ph = 0.0
            for k in range(syl):
                if i + k >= n:
                    break
                e = math.sin(math.pi * k / syl) ** 1.5
                ph += 2 * math.pi * f0 / RATE
                buzz = (1.0 if math.sin(ph) > 0.2 else -0.4)
                out[i + k] += e * (0.35 * buzz * math.sin(2 * math.pi * formant * k / RATE) + 0.25 * breath[i + k])
            i += syl + int(RATE * rng.uniform(0.01, 0.06))
        i += int(RATE * rng.uniform(0.25, 0.6))
    # The radio: narrow band, clipped.
    band = lowpass(out, 2800)
    low = lowpass(band, 350)
    return [math.tanh(2.2 * (b - l)) * 0.6 for b, l in zip(band, low)]


def rope_tug():
    """The line jerked hard from below: a deep thrum and a creak of the harness."""
    n = int(RATE * 1.2)
    out = []
    for i in range(n):
        t = i / RATE
        f = 62.0 + 30.0 * math.exp(-t / 0.08)
        out.append(0.7 * math.sin(2 * math.pi * f * t) * math.exp(-t / 0.35)
                   + 0.25 * math.sin(2 * math.pi * 2.03 * f * t) * math.exp(-t / 0.2))
    hit = [s * e for s, e in zip(lowpass(noise(n), 1200), env(n, 0.002, 0.05))]
    creak = [0.0] * int(RATE * 0.25) + [0.3 * math.sin(2 * math.pi * (180 + 40 * math.sin(30 * k / RATE)) * k / RATE)
                                         * math.sin(math.pi * k / (RATE * 0.5)) for k in range(int(RATE * 0.5))]
    return [math.tanh(1.4 * v) for v in mix(out, hit, creak)[:n]]


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "."
    os.makedirs(out, exist_ok=True)
    for name, fn in [("gunshot", gunshot), ("dry_click", dry_click), ("slash", slash),
                     ("thud", thud), ("pickup", pickup),
                     ("glass_smash", glass_smash), ("can_clatter", can_clatter), ("locker", locker),
                     ("screech", screech), ("wind_loop", wind_loop), ("hum_loop", hum_loop),
                     ("door_open", door_open), ("door_locked", door_locked), ("groan", groan),
                     ("giant_breath", giant_breath), ("giant_rumble", giant_rumble),
                     ("giant_slam", giant_slam), ("sand_wind", sand_wind),
                     ("crickets", crickets), ("windmill_creak", windmill_creak),
                     ("crowd_shuffle", crowd_shuffle),
                     ("engine_loop", engine_loop), ("car_door", car_door), ("lift_ding", lift_ding),
                     ("lift_motor", lift_motor), ("breaker", breaker), ("power_down", power_down),
                     ("city_wind", city_wind), ("sigh", sigh), ("rail_shot", rail_shot),
                     ("safe_open", safe_open), ("office_hum", office_hum),
                     ("pillar_grind", pillar_grind), ("gate_drone", gate_drone),
                     ("terminal_beep", terminal_beep), ("seal_boom", seal_boom),
                     ("radio_squelch", radio_squelch), ("radio_static", radio_static),
                     ("generator_loop", generator_loop), ("winch_loop", winch_loop),
                     ("harness_clip", harness_clip), ("rope_creak", rope_creak),
                     ("flare_strike", flare_strike), ("flare_loop", flare_loop), ("rope_cut", rope_cut),
                     ("radio_voice", radio_voice), ("rope_tug", rope_tug)]:
        write(os.path.join(out, f"{name}.wav"), fn())
