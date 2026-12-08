"""Synthesize NannyBasics' bundled alert sounds as small mono WAV files beside this script.

All are made here from sine tones and noise, so they carry no third-party licence.
Run:  python basics/sounds/make_sounds.py
"""
import math
import os
import random
import struct
import wave

RATE = 22050
here = os.path.dirname(os.path.abspath(__file__))


def tone(freq, secs, decay, partials=((1, 1.0),), attack=0.004):
    out = []
    for i in range(int(secs * RATE)):
        t = i / RATE
        env = min(1.0, t / attack) * math.exp(-t / decay)
        out.append(env * sum(a * math.sin(2 * math.pi * freq * m * t) for m, a in partials))
    return out


def noise(secs, decay, seed=7):
    rnd = random.Random(seed)
    return [rnd.uniform(-1, 1) * math.exp(-(i / RATE) / decay) for i in range(int(secs * RATE))]


def mix(*parts):
    """parts: (start_secs, samples)"""
    n = max(int(s * RATE) + len(p) for s, p in parts)
    out = [0.0] * n
    for s, p in parts:
        o = int(s * RATE)
        for i, v in enumerate(p):
            out[o + i] += v
    return out


def lowpass(x, a):
    y, prev = [], 0.0
    for v in x:
        prev += a * (v - prev)
        y.append(prev)
    return y


def save(name, x, peak=0.7):
    m = max(abs(v) for v in x) or 1.0
    with wave.open(os.path.join(here, name + '.wav'), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b''.join(struct.pack('<h', int(32767 * peak * v / m)) for v in x))


save('ping', tone(1320, 0.35, 0.09, ((1, 1.0), (2, 0.15))))
save('chime', mix((0.0, tone(880, 0.5, 0.16, ((1, 1.0), (3, 0.08)))),
                  (0.13, tone(1318.5, 0.6, 0.2, ((1, 1.0), (3, 0.08))))))
save('bell', tone(660, 1.4, 0.45, ((1, 1.0), (2.76, 0.45), (5.4, 0.2), (8.93, 0.08))))
thud = [a + 0.35 * b for a, b in zip(tone(170, 0.12, 0.03, attack=0.001), lowpass(noise(0.12, 0.015), 0.25))]
save('knock', mix((0.0, thud), (0.16, thud)))
beep = [math.copysign(min(1.0, abs(v) * 1.6), v) for v in tone(990, 0.09, 1.0, attack=0.003)]
beep = [v * min(1.0, (len(beep) - i) / 200) for i, v in enumerate(beep)]
save('alarm', mix((0.0, beep), (0.15, beep), (0.30, beep)), peak=0.55)
drop = []
for i in range(int(0.16 * RATE)):
    t = i / RATE
    drop.append(math.exp(-t / 0.05) * min(1.0, t / 0.003) * math.sin(2 * math.pi * (600 * t + 2500 * t * t)))
save('drop', drop)
