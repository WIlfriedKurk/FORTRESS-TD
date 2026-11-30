"""Synthesizes every sound effect into assets/sfx (16-bit mono WAV, 22050 Hz), "acoustic" style:
modal synthesis for wood and metal, band-passed noise for whooshes and impacts, plucked strings,
filtered brass and a small room reverb. No square-wave chiptune. Music lives in tools/gen_music.py.

Run:  python -I tools/gen_sfx.py <project_dir>      (standard library only)
"""
import math
import os
import random
import struct
import sys
import wave

ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sfx")
SR = 22050
rnd = random.Random(42)


def n(dur):
    return int(dur * SR)


def mix(*parts):
    """parts: (samples, offset_seconds, gain)."""
    length = max(int(p[1] * SR) + len(p[0]) for p in parts)
    out = [0.0] * length
    for s, off, g in parts:
        o = int(off * SR)
        for i, v in enumerate(s):
            out[o + i] += v * g
    return out


def modal(freqs, decays, dur, amps=None, strike=0.002):
    """Sum of decaying sine modes: wood, stone, metal, bells."""
    amps = amps or [1.0] * len(freqs)
    out = [0.0] * n(dur)
    for f, d, a in zip(freqs, decays, amps):
        w = 2 * math.pi * f / SR
        for i in range(len(out)):
            t = i / SR
            out[i] += a * math.sin(w * i) * math.exp(-t / d) * min(1.0, t / strike)
    return out


def biquad_bp(x, f0, q):
    w0 = 2 * math.pi * f0 / SR
    alpha = math.sin(w0) / (2 * q)
    b0, b2 = alpha, -alpha
    a0, a1, a2 = 1 + alpha, -2 * math.cos(w0), 1 - alpha
    y = []
    x1 = x2 = y1 = y2 = 0.0
    for v in x:
        o = (b0 * v + b2 * x2 - a1 * y1 - a2 * y2) / a0
        x2, x1 = x1, v
        y2, y1 = y1, o
        y.append(o)
    return y


def noise_bp(dur, f_start, f_end, q=2.0, attack=0.005, curve=2.0):
    """Band-passed noise whose centre frequency sweeps (whooshes, swishes, roars)."""
    total = n(dur)
    out = []
    x1 = x2 = y1 = y2 = 0.0
    for i in range(total):
        t = i / max(1, total)
        f0 = f_start * (f_end / f_start) ** t
        w0 = 2 * math.pi * f0 / SR
        alpha = math.sin(w0) / (2 * q)
        a0, a1, a2 = 1 + alpha, -2 * math.cos(w0), 1 - alpha
        v = rnd.uniform(-1, 1)
        o = (alpha * v - alpha * x2 - a1 * y1 - a2 * y2) / a0
        x2, x1 = x1, v
        y2, y1 = y1, o
        env = min(1.0, (i / SR) / attack) * (1 - t) ** curve
        out.append(o * env * 3.0)
    return out


def noise_lp(dur, cutoff=0.2, curve=3.0):
    out = []
    lp = 0.0
    total = n(dur)
    for i in range(total):
        lp += cutoff * (rnd.uniform(-1, 1) - lp)
        out.append(lp * (1 - i / total) ** curve)
    return out


def thump(dur, f0, f1, curve=2.5):
    out = []
    ph = 0.0
    total = n(dur)
    for i in range(total):
        t = i / total
        ph += f0 * (f1 / f0) ** t / SR
        out.append(math.sin(2 * math.pi * ph) * (1 - t) ** curve)
    return out


def pluck(f, dur, decay=0.996):
    period = max(2, int(SR / f))
    ring = [rnd.uniform(-1, 1) for _ in range(period)]
    ring = [(ring[i] + ring[i - 1]) * 0.5 for i in range(period)]
    out = []
    idx = 0
    for i in range(n(dur)):
        a = ring[idx]
        ring[idx] = (a + ring[(idx + 1) % period]) * 0.5 * decay
        out.append(a)
        idx = (idx + 1) % period
    return out


def brass(f, dur, bright=0.14):
    out = []
    ph = 0.0
    lp = 0.0
    total = n(dur)
    for i in range(total):
        t = i / SR
        ph = (ph + f * (1 + 0.006 * math.sin(2 * math.pi * 5.5 * t)) / SR) % 1.0
        s = 2 * ph - 1
        cut = 0.03 + bright * min(1.0, t / 0.06)
        lp += cut * (s - lp)
        env = min(1.0, t / 0.03) * min(1.0, (total - i) / (0.08 * SR))
        out.append(lp * env * 1.8)
    return out


def reverb(buf, mix_amt=0.25, size=1.0):
    tail = n(0.5 * size)
    x = buf + [0.0] * tail
    wet = [0.0] * len(x)
    for delay, fb in ((1116, 0.75), (1188, 0.74), (1277, 0.72), (1356, 0.7)):
        d = int(delay * size * SR / 44100)
        line = [0.0] * d
        idx = 0
        for i in range(len(x)):
            y = line[idx]
            line[idx] = x[i] + y * fb
            idx = (idx + 1) % d
            wet[i] += y
    return [x[i] * (1 - mix_amt) + wet[i] * mix_amt * 0.3 for i in range(len(x))]


def save(name, s, gain=0.8):
    peak = max(1e-6, max(abs(v) for v in s))
    k = gain / peak
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v * k)) * 32767)) for v in s))


def semis(base, steps):
    return base * 2 ** (steps / 12.0)


def effects():
    wood = ([520, 1180, 2050], [0.03, 0.018, 0.01])
    # UI: wooden tap, soft paper swish, small wooden tick.
    save("click", mix((modal(*wood, 0.09, [1.0, 0.6, 0.3]), 0, 1.0), (noise_bp(0.02, 3000, 2000, 1.5), 0, 0.3)), 0.6)
    save("hover", noise_bp(0.06, 5000, 3000, 1.2, 0.01, 1.5), 0.25)
    save("tick", modal([1800, 2900], [0.012, 0.008], 0.05), 0.4)
    save("place", mix((modal([180, 420, 760], [0.06, 0.04, 0.02], 0.2), 0, 1.0), (noise_lp(0.06, 0.3), 0, 0.4)), 0.7)
    save("remove", mix((modal([260, 600], [0.04, 0.02], 0.14), 0, 1.0), (noise_bp(0.08, 2500, 1200, 1.5), 0, 0.3)), 0.55)
    save("error", mix((modal([150, 310], [0.05, 0.03], 0.15), 0, 1.0), (modal([140, 290], [0.05, 0.03], 0.18), 0.11, 1.0)), 0.5)
    # Coins: little metal discs, two clinks.
    coin = ([2350, 3720, 5100], [0.09, 0.05, 0.03])
    save("coin", reverb(mix((modal(*coin, 0.25, [1, 0.6, 0.3]), 0, 1.0),
                            (modal([2600, 4100, 5600], [0.08, 0.05, 0.03], 0.25, [1, 0.6, 0.3]), 0.06, 0.8)), 0.2, 0.5), 0.55)
    # Combat.
    save("hit", mix((thump(0.12, 160, 60), 0, 1.0), (noise_lp(0.1, 0.35, 3), 0, 0.8), (noise_bp(0.05, 1800, 900, 1.0), 0, 0.4)), 0.75)
    save("arrow", mix((noise_bp(0.22, 3200, 700, 3.0, 0.01, 1.2), 0, 1.0), (pluck(196, 0.12, 0.99), 0, 0.4)), 0.6)
    save("magic", reverb(mix(*[(modal([semis(880, s), semis(1760, s)], [0.25, 0.15], 0.35), i * 0.05, 1.0)
                               for i, s in enumerate([0, 4, 7, 12])], (noise_bp(0.4, 6000, 3000, 2.0, 0.05, 1.0), 0, 0.3)),
                        0.35, 0.8), 0.55)
    roar = noise_bp(0.6, 300, 900, 0.8, 0.05, 1.2)
    crackle = [0.0] * n(0.6)
    for _ in range(40):
        i = rnd.randint(0, len(crackle) - 20)
        for j in range(15):
            crackle[i + j] += rnd.uniform(-1, 1) * (1 - j / 15)
    save("fireball", reverb(mix((roar, 0, 1.0), (crackle, 0, 0.4), (thump(0.4, 90, 40), 0, 0.8)), 0.2), 0.85)
    save("slash", mix((noise_bp(0.2, 5000, 1400, 2.5, 0.005, 1.5), 0, 1.0),
                      (modal([1250, 2730, 4100], [0.12, 0.06, 0.03], 0.3, [0.5, 0.3, 0.2]), 0.04, 0.6)), 0.7)
    save("die", reverb(mix((thump(0.25, 220, 70, 2), 0, 0.8), (noise_lp(0.25, 0.15, 2), 0, 0.9)), 0.2, 0.6), 0.6)
    save("gate", reverb(mix((modal([95, 210, 380, 640], [0.25, 0.15, 0.08, 0.05], 0.6, [1, 0.6, 0.4, 0.2]), 0, 1.0),
                            (noise_lp(0.15, 0.2, 3), 0, 0.8)), 0.25), 0.9)
    save("ko", reverb(mix((modal([330, 392, 660], [0.5, 0.4, 0.2], 0.9, [1, 0.6, 0.3]), 0, 0.6),
                          (thump(0.3, 140, 50), 0, 0.7)), 0.3), 0.55)
    save("pickaxe", mix((noise_bp(0.06, 2500, 1500, 1.5), 0, 0.8), (modal([1100, 1870, 2950], [0.08, 0.05, 0.03], 0.2), 0, 1.0)), 0.6)
    save("anvil", reverb(mix((modal([820, 1270, 2130, 2890, 3650], [0.6, 0.45, 0.3, 0.2, 0.12], 1.0, [1, 0.7, 0.5, 0.35, 0.2]), 0, 1.0),
                             (noise_bp(0.03, 4000, 3000, 1.0), 0, 0.6)), 0.25), 0.6)
    # Horns, fanfares, chimes.
    save("horn", reverb(mix((brass(392, 0.3), 0, 1.0), (brass(523.3, 0.6), 0.25, 1.0), (brass(261.6, 0.85), 0, 0.5)), 0.3, 1.2), 0.6)
    fan = mix((brass(523.3, 0.18), 0, 1.0), (brass(659.3, 0.18), 0.16, 1.0), (brass(784, 0.18), 0.32, 1.0),
              (brass(1046.5, 0.7), 0.48, 1.0), (brass(523.3, 0.7), 0.48, 0.6), (brass(659.3, 0.7), 0.48, 0.5),
              (thump(0.5, 110, 55), 0.48, 0.9))
    save("victory", reverb(fan, 0.3, 1.3), 0.7)
    save("defeat", reverb(mix((brass(440, 0.4, 0.08), 0, 1.0), (brass(349.2, 0.4, 0.08), 0.35, 1.0),
                              (brass(293.7, 0.4, 0.08), 0.7, 1.0), (brass(277.2, 1.1, 0.06), 1.05, 1.0),
                              (thump(0.8, 70, 35), 1.05, 1.0)), 0.35, 1.4), 0.7)
    bell = lambda f, d=0.8: modal([f, f * 2.0, f * 2.76, f * 5.4], [d, d * 0.6, d * 0.4, d * 0.2], d * 1.4, [1, 0.5, 0.35, 0.15])
    save("reveal", reverb(mix(*[(bell(semis(784, s), 0.6), i * 0.07, 1.0) for i, s in enumerate([0, 4, 7, 12])],
                              (noise_bp(0.5, 7000, 4000, 2.0, 0.1, 1.0), 0, 0.25)), 0.35, 1.0), 0.55)
    save("rare", reverb(mix(*[(bell(semis(659, s), 0.9), i * 0.08, 1.0) for i, s in enumerate([0, 4, 7, 12, 16, 19])],
                            (brass(329.6, 1.2, 0.05), 0.2, 0.5), (brass(493.9, 1.2, 0.05), 0.2, 0.4)), 0.4, 1.3), 0.6)
    save("upgrade", reverb(mix(*[(pluck(semis(392, s), 0.6, 0.997), i * 0.07, 1.0) for i, s in enumerate([0, 4, 7, 12, 16])]),
                           0.3, 1.0), 0.6)
    save("talent", reverb(mix(*[(bell(semis(1046.5, s), 0.5), i * 0.06, 1.0) for i, s in enumerate([0, 7, 12])],
                              (noise_bp(0.6, 3000, 8000, 2.0, 0.1, 1.2), 0, 0.3)), 0.35, 1.0), 0.55)


if __name__ == "__main__":
    effects()
    print("sound effects generated in", OUT)
