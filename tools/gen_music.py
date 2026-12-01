"""Composes the two music loops with "acoustic" synthesis (no chiptune):
plucked lute/harp (Karplus-Strong), breathy flute with vibrato, string pads, frame drums, and a reverb.

Run:  python -I tools/gen_music.py <project_dir>      (standard library only, ~1 min)
Writes assets/sfx/music_town.wav, music_town2.wav (market), music_battle.wav, music_battle2.wav (assault)
and music_tower.wav (22050 Hz, 16-bit mono). Optional extra args choose which ones: town battle market assault tower.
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
rnd = random.Random(7)
NOTE = {"C": 0, "C#": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "Bb": 10, "B": 11}


def nf(s):
    name, octave = s[:-1], int(s[-1])
    return 440.0 * 2 ** ((12 * (octave + 1) + NOTE[name] - 69) / 12.0)


class Track:
    def __init__(self, seconds):
        self.buf = [0.0] * int(seconds * SR)

    def add(self, samples, t, gain=1.0):
        o = int(t * SR)
        b = self.buf
        n = len(b)
        for i, v in enumerate(samples):
            j = o + i
            if j >= n:
                j -= n  # wrap around: the loop stays seamless
            b[j] += v * gain


def pluck(f, dur, bright=0.5, decay=0.996):
    """Karplus-Strong plucked string (lute / harp)."""
    period = max(2, int(SR / f))
    ring = [rnd.uniform(-1, 1) for _ in range(period)]
    # Soften the excitation for a warmer, nylon-like tone.
    for _ in range(int((1 - bright) * 3)):
        ring = [(ring[i] + ring[i - 1]) * 0.5 for i in range(period)]
    out = []
    n = int(dur * SR)
    idx = 0
    for i in range(n):
        a = ring[idx]
        b = ring[(idx + 1) % period]
        ring[idx] = (a + b) * 0.5 * decay
        out.append(a)
        idx = (idx + 1) % period
    fade = int(0.03 * SR)
    for i in range(min(fade, n)):
        out[n - 1 - i] *= i / fade
    return out


def flute(f, dur, vib=0.006):
    out = []
    n = int(dur * SR)
    ph = 0.0
    att, rel = int(0.07 * SR), int(0.12 * SR)
    lp = 0.0
    for i in range(n):
        t = i / SR
        fr = f * (1 + vib * math.sin(2 * math.pi * 5.2 * t) * min(1.0, t / 0.25))
        ph += fr / SR
        s = math.sin(2 * math.pi * ph) + 0.18 * math.sin(4 * math.pi * ph) + 0.06 * math.sin(6 * math.pi * ph)
        lp += 0.08 * (rnd.uniform(-1, 1) - lp)
        s += lp * 0.25  # breath
        env = min(1.0, i / att) * min(1.0, (n - i) / rel)
        out.append(s * env)
    return out


def pad(freqs, dur, cutoff=0.06):
    """Soft string pad: detuned saws through a low-pass, slow attack and release."""
    out = []
    n = int(dur * SR)
    phs = [rnd.random() for _ in range(len(freqs) * 3)]
    lp = 0.0
    att, rel = int(0.5 * SR), int(0.6 * SR)
    for i in range(n):
        s = 0.0
        k = 0
        for f in freqs:
            for d in (0.997, 1.0, 1.004):
                phs[k] = (phs[k] + f * d / SR) % 1.0
                s += 2 * phs[k] - 1
                k += 1
        s /= len(phs)
        lp += cutoff * (s - lp)
        env = min(1.0, i / att) * min(1.0, (n - i) / rel)
        out.append(lp * env * 3.0)
    return out


def brass(f, dur):
    out = []
    n = int(dur * SR)
    ph = 0.0
    lp = 0.0
    for i in range(n):
        t = i / SR
        ph = (ph + f * (1 + 0.004 * math.sin(2 * math.pi * 5 * t)) / SR) % 1.0
        s = 2 * ph - 1
        cut = 0.05 + 0.12 * min(1.0, t / 0.08)
        lp += cut * (s - lp)
        env = min(1.0, t / 0.04) * min(1.0, (n - i) / (0.1 * SR))
        out.append(lp * env * 1.6)
    return out


def drum(dur=0.35, f0=110, f1=48, noise=0.25):
    out = []
    n = int(dur * SR)
    ph = 0.0
    lp = 0.0
    for i in range(n):
        t = i / n
        f = f0 * (f1 / f0) ** t
        ph += f / SR
        lp += 0.3 * (rnd.uniform(-1, 1) - lp)
        out.append((math.sin(2 * math.pi * ph) + lp * noise) * (1 - t) ** 2.2)
    return out


def shaker(dur=0.07):
    out = []
    n = int(dur * SR)
    hp_prev = 0.0
    for i in range(n):
        x = rnd.uniform(-1, 1)
        out.append((x - hp_prev) * (1 - i / n) ** 2)
        hp_prev = x
    return out


def reverb(buf, mix=0.28):
    """Small Schroeder reverb (4 combs + 2 allpasses), computed circularly so the loop stays seamless."""
    n = len(buf)
    wet = [0.0] * n
    for delay, fb in ((1116, 0.78), (1188, 0.77), (1277, 0.76), (1356, 0.75)):
        d = int(delay * SR / 44100)
        line = [0.0] * d
        idx = 0
        for rep in range(2):  # second pass lets the tail wrap into the start
            for i in range(n):
                y = line[idx]
                line[idx] = buf[i] + y * fb
                idx = (idx + 1) % d
                if rep == 1:
                    wet[i] += y
    for delay, g in ((556, 0.5), (441, 0.5)):
        d = int(delay * SR / 44100)
        line = [0.0] * d
        idx = 0
        out = [0.0] * n
        for i in range(n):
            bv = line[idx]
            y = -g * wet[i] + bv
            line[idx] = wet[i] + g * y
            idx = (idx + 1) % d
            out[i] = y
        wet = out
    return [buf[i] * (1 - mix) + wet[i] * mix * 0.35 for i in range(n)]


def save(name, buf, gain=0.9):
    peak = max(1e-6, max(abs(v) for v in buf))
    k = gain / peak
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v * k)) * 32767)) for v in buf))


def town():
    beat = 60 / 84.0
    bars = 8
    tr = Track(bars * 4 * beat)
    chords = [["D3", "A3", "D4", "F4"], ["C3", "G3", "C4", "E4"], ["Bb2", "F3", "Bb3", "D4"], ["A2", "E3", "A3", "C#4"],
              ["D3", "A3", "D4", "F4"], ["G2", "D3", "G3", "Bb3"], ["C3", "G3", "C4", "E4"], ["A2", "E3", "A3", "C#4"]]
    for b, ch in enumerate(chords):
        t0 = b * 4 * beat
        tr.add(pad([nf(n) for n in ch[1:]], 4 * beat + 0.3, 0.035), t0, 0.18)
        # Lute arpeggio in eighths.
        pattern = [0, 1, 2, 3, 2, 1, 2, 3]
        for i, p in enumerate(pattern):
            tr.add(pluck(nf(ch[p]) * (2 if p > 1 else 1), beat * 1.6, 0.4), t0 + i * beat / 2, 0.32)
        tr.add(pluck(nf(ch[0]) / 2, beat * 3.5, 0.2, 0.998), t0, 0.5)
    melody = [("A4", 1), ("D5", 1), ("E5", 1), ("F5", 1), ("E5", 2), ("D5", 1), ("C5", 1),
              ("D5", 1.5), ("Bb4", 0.5), ("A4", 1), ("G4", 1), ("A4", 4),
              ("D5", 1), ("F5", 1), ("A5", 1.5), ("G5", 0.5), ("F5", 2), ("E5", 1), ("D5", 1),
              ("C5", 1), ("E5", 1), ("D5", 1), ("C#5", 1), ("D5", 4)]
    t = 0.0
    for n, d in melody:
        tr.add(flute(nf(n), d * beat * 0.95), t, 0.22)
        t += d * beat
    return reverb(tr.buf, 0.32)


def battle():
    beat = 60 / 132.0
    bars = 8
    tr = Track(bars * 4 * beat)
    roots = ["A2", "A2", "F2", "G2", "A2", "A2", "D3", "E2"]
    chords = [["A3", "C4", "E4"], ["A3", "C4", "E4"], ["F3", "A3", "C4"], ["G3", "B3", "D4"],
              ["A3", "C4", "E4"], ["A3", "C4", "E4"], ["D4", "F4", "A4"], ["E3", "G#3", "B3"]]
    for b in range(bars):
        t0 = b * 4 * beat
        tr.add(pad([nf(n) for n in chords[b]], 4 * beat + 0.2, 0.05), t0, 0.2)
        # Driving low strings ostinato (plucked, muted).
        for i in range(8):
            f = nf(roots[b]) * (2 if i % 4 == 2 else 1)
            tr.add(pluck(f, beat * 0.6, 0.6, 0.99), t0 + i * beat / 2, 0.42)
        # War drums: big hits on 1 and 3, smaller on the offbeats.
        for i in range(4):
            tr.add(drum(0.4, 95, 42, 0.3), t0 + i * beat, 0.9 if i % 2 == 0 else 0.55)
            tr.add(shaker(), t0 + i * beat + beat / 2, 0.18)
        tr.add(drum(0.25, 160, 70, 0.6), t0 + 3.5 * beat, 0.35)
    melody = [("E4", 1), ("A4", 1), ("C5", 1.5), ("B4", 0.5), ("A4", 2), ("E4", 2),
              ("F4", 1), ("A4", 1), ("C5", 1), ("E5", 1), ("D5", 3), ("B4", 1),
              ("C5", 1), ("B4", 1), ("A4", 1), ("C5", 1), ("E5", 2), ("D5", 1), ("C5", 1),
              ("B4", 1), ("A4", 1), ("G#4", 1), ("B4", 1), ("A4", 4)]
    t = 0.0
    for n, d in melody:
        tr.add(brass(nf(n), d * beat * 0.92), t, 0.16)
        t += d * beat
    return reverb(tr.buf, 0.22)


def market():
    """Second town theme: a lighter dance in G (lute arpeggios, harp, flute and a frame drum)."""
    beat = 60 / 100.0
    bars = 8
    tr = Track(bars * 4 * beat)
    chords = [["G2", "D3", "G3", "B3"], ["E2", "B2", "E3", "G3"], ["C3", "G3", "C4", "E4"], ["D3", "A3", "D4", "F#4"],
              ["G2", "D3", "G3", "B3"], ["C3", "G3", "C4", "E4"], ["A2", "E3", "A3", "C4"], ["D3", "A3", "D4", "F#4"]]
    for b, ch in enumerate(chords):
        t0 = b * 4 * beat
        tr.add(pad([nf(n) for n in ch[1:]], 4 * beat + 0.3, 0.03), t0, 0.12)
        for i, p in enumerate([0, 2, 1, 3, 2, 1, 3, 2]):
            tr.add(pluck(nf(ch[p]) * 2, beat * 1.2, 0.55), t0 + i * beat / 2, 0.26)
        tr.add(pluck(nf(ch[0]), beat * 3, 0.25, 0.997), t0, 0.45)
        for i in range(4):
            tr.add(drum(0.25, 140, 80, 0.4), t0 + i * beat, 0.25 if i % 2 == 0 else 0.12)
    melody = [("B4", 1), ("D5", 1), ("G5", 1), ("F#5", 0.5), ("E5", 0.5), ("D5", 2), ("B4", 1), ("G4", 1),
              ("C5", 1), ("E5", 1), ("D5", 1), ("C5", 1), ("A4", 2), ("D5", 2),
              ("B4", 1), ("G5", 1), ("F#5", 1), ("E5", 1), ("C5", 1.5), ("D5", 0.5), ("E5", 1), ("C5", 1),
              ("A4", 1), ("C5", 1), ("B4", 1), ("A4", 1), ("G4", 4)]
    t = 0.0
    for n, d in melody:
        tr.add(flute(nf(n), d * beat * 0.9), t, 0.2)
        t += d * beat
    return reverb(tr.buf, 0.3)


def assault():
    """Second battle theme in D minor: faster ostinato, heavier drums, brass call."""
    beat = 60 / 144.0
    bars = 8
    tr = Track(bars * 4 * beat)
    roots = ["D2", "D2", "Bb1", "C2", "D2", "F2", "G2", "A1"]
    chords = [["D3", "F3", "A3"], ["D3", "F3", "A3"], ["Bb2", "D3", "F3"], ["C3", "E3", "G3"],
              ["D3", "F3", "A3"], ["F3", "A3", "C4"], ["G3", "Bb3", "D4"], ["A2", "C#3", "E3"]]
    for b in range(bars):
        t0 = b * 4 * beat
        tr.add(pad([nf(n) for n in chords[b]], 4 * beat + 0.2, 0.06), t0, 0.22)
        for i in range(8):
            f = nf(roots[b]) * (2 if i % 2 == 1 else 1)
            tr.add(pluck(f, beat * 0.45, 0.7, 0.985), t0 + i * beat / 2, 0.45)
        for i in range(4):
            tr.add(drum(0.45, 85, 38, 0.3), t0 + i * beat, 1.0 if i % 2 == 0 else 0.6)
            tr.add(shaker(), t0 + i * beat + beat / 2, 0.2)
            tr.add(shaker(), t0 + i * beat + beat * 0.75, 0.1)
        tr.add(drum(0.3, 180, 80, 0.7), t0 + 3.5 * beat, 0.45)
        tr.add(drum(0.3, 180, 80, 0.7), t0 + 3.75 * beat, 0.35)
    melody = [("D4", 1), ("A4", 1), ("D5", 2), ("C5", 1), ("Bb4", 1), ("A4", 2),
              ("Bb4", 1), ("D5", 1), ("F5", 1.5), ("E5", 0.5), ("D5", 2), ("C5", 2),
              ("D5", 1), ("F5", 1), ("A5", 2), ("G5", 1), ("F5", 1), ("D5", 2),
              ("E5", 1), ("C#5", 1), ("A4", 1), ("C#5", 1), ("D5", 4)]
    t = 0.0
    for n, d in melody:
        tr.add(brass(nf(n), d * beat * 0.9), t, 0.17)
        t += d * beat
    return reverb(tr.buf, 0.24)


def tower():
    """The tower: slow and uneasy, E phrygian. Low drones, harp arpeggios in the dark, distant drum."""
    beat = 60 / 76.0
    bars = 8
    tr = Track(bars * 4 * beat)
    chords = [["E2", "B2", "E3", "G3"], ["F2", "C3", "F3", "A3"], ["E2", "B2", "E3", "G3"], ["D2", "A2", "D3", "F3"],
              ["C2", "G2", "C3", "E3"], ["F2", "C3", "F3", "A3"], ["G2", "D3", "G3", "B3"], ["E2", "B2", "E3", "G#3"]]
    for b, ch in enumerate(chords):
        t0 = b * 4 * beat
        tr.add(pad([nf(n) for n in ch], 4 * beat + 0.5, 0.025), t0, 0.26)
        for i, p in enumerate([1, 2, 3, 2, 3, 2, 1, 2]):
            tr.add(pluck(nf(ch[p]) * 2, beat * 2.0, 0.3, 0.998), t0 + i * beat / 2, 0.2)
        tr.add(drum(0.8, 60, 30, 0.15), t0, 0.7)
        tr.add(drum(0.5, 70, 35, 0.15), t0 + 2.5 * beat, 0.35)
    melody = [("E5", 2), ("F5", 1), ("E5", 1), ("D5", 2), ("C5", 2),
              ("B4", 1), ("C5", 1), ("D5", 1), ("C5", 1), ("B4", 4),
              ("G4", 1), ("A4", 1), ("B4", 1), ("C5", 1), ("D5", 2), ("F5", 2),
              ("E5", 1), ("D5", 1), ("C5", 1), ("B4", 1), ("E5", 4)]
    t = 0.0
    for n, d in melody:
        tr.add(flute(nf(n), d * beat * 0.95, 0.009), t, 0.16)
        t += d * beat
    return reverb(tr.buf, 0.42)


if __name__ == "__main__":
    only = sys.argv[2:] if len(sys.argv) > 2 else ["town", "battle", "market", "assault", "tower"]
    if "town" in only:
        save("music_town", town(), 0.8)
    if "battle" in only:
        save("music_battle", battle(), 0.85)
    if "market" in only:
        save("music_town2", market(), 0.8)
    if "assault" in only:
        save("music_battle2", assault(), 0.85)
    if "tower" in only:
        save("music_tower", tower(), 0.85)
    print("music generated in", OUT, only)
