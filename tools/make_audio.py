#!/usr/bin/env python3
"""Synthesizes every sound effect and both (original) music loops into unused/audio/. Pure stdlib.
usage: make_audio.py [name ...]"""
import math, os, random, struct, sys, wave

R = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'unused', 'audio')
rnd = random.Random(1)
TAU = 2 * math.pi


def save(name, s, peak=0.85):
    m = max(1e-9, max(abs(v) for v in s))
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes(struct.pack('<%dh' % len(s), *(int(v / m * peak * 32767) for v in s)))


def tone(dur, f0, f1=None, shape='sin', decay=6.0, attack=0.003, vib=0.0):
    f1 = f1 or f0
    out, ph = [], 0.0
    n = int(dur * R)
    for i in range(n):
        t = i / R
        ph += f0 * (f1 / f0) ** (i / n) * (1 + vib * math.sin(TAU * 6 * t)) / R
        p = ph % 1.0
        v = math.sin(TAU * p) if shape == 'sin' else (1.0 if p < 0.5 else -1.0) if shape == 'sq' else 4 * abs(p - 0.5) - 1 if shape == 'tri' else 2 * p - 1
        out.append(v * min(1, t / attack) * math.exp(-decay * t) * min(1, (n - i) / 200))
    return out


def noise(dur, c0, c1=None, decay=8.0, attack=0.002):  # low-passed noise, cutoff sweeps c0 to c1
    c1 = c1 or c0
    out, y = [], 0.0
    n = int(dur * R)
    for i in range(n):
        t = i / R
        a = 1 - math.exp(-TAU * c0 * (c1 / c0) ** (i / n) / R)
        y += a * (rnd.uniform(-1, 1) - y)
        out.append(y * min(1, t / attack) * math.exp(-decay * t) * min(1, (n - i) / 200))
    return out


def mix(*parts):  # (samples, gain, start seconds)
    out = [0.0] * max(int(s * R) + len(p) for p, _, s in parts)
    for p, g, s in parts:
        o = int(s * R)
        for i, v in enumerate(p):
            out[o + i] += v * g
    return out


def seq(notes, step, dur, **k):
    return mix(*((tone(dur, f, **k), 1.0, i * step) for i, f in enumerate(notes)))


SFX = {
    'hit': lambda: mix((noise(.14, 5000, 700, 25), 1.5, 0), (tone(.14, 220, 90, decay=22), .8, 0)),
    'heavy': lambda: mix((noise(.3, 4000, 250, 13), 1.6, 0), (tone(.35, 150, 42, decay=10), 1.1, 0)),
    'block': lambda: mix((tone(.16, 900, 700, 'tri', 25), .6, 0), (noise(.09, 6000, 2500, 40), .8, 0)),
    'break': lambda: mix((noise(.5, 9000, 900, 8), 1.4, 0), (tone(.5, 1400, 300, 'tri', 7), .6, 0)),
    'whoosh': lambda: [v * .5 for v in noise(.17, 700, 3000, 10, .05)],
    'jump': lambda: tone(.16, 260, 620, 'tri', 9),
    'land': lambda: noise(.1, 900, 200, 30),
    'throw': lambda: mix((noise(.25, 600, 3000, 9, .06), 1, 0), (tone(.25, 400, 800, 'tri', 9), .3, 0)),
    'splash': lambda: mix((noise(.45, 3500, 500, 9), 1.2, 0), (tone(.12, 500, 1100, decay=18), .4, .04), (tone(.12, 380, 900, decay=18), .4, .12)),
    'fire': lambda: noise(.8, 900, 2600, 2.2, .1),
    'cube': lambda: mix((tone(.25, 90, 240, 'sq', 9), .5, 0), (noise(.3, 2500, 300, 12), 1, 0)),
    'blink': lambda: mix((tone(.2, 1800, 500, 'tri', 10), .6, 0), (tone(.2, 500, 2000, 'tri', 10), .6, .09)),
    'undo': lambda: seq([1320, 1100, 880, 660, 550, 440], .055, .16, shape='tri', decay=14),
    'bell': lambda: mix((tone(1.2, 523, decay=3.5), 1, 0), (tone(1.0, 1319, decay=5), .4, 0), (tone(.8, 2210, decay=8), .2, 0)),
    'chant1': lambda: mix((tone(.5, 392, decay=6), 1, 0), (tone(.5, 784, decay=8), .5, 0)),
    'chant2': lambda: mix((tone(.5, 494, decay=6), 1, 0), (tone(.5, 988, decay=8), .5, 0)),
    'chant3': lambda: mix((tone(.8, 587, decay=4), 1, 0), (tone(.8, 1175, decay=5), .5, 0), (tone(.8, 784, decay=4), .7, 0)),
    'fizzle': lambda: tone(.45, 420, 110, 'tri', 5, vib=.06),
    'summon': lambda: mix((tone(1.1, 1400, 260, 'tri', .6, .1), .5, 0), (noise(1.1, 300, 1500, .4, .5), .8, 0)),
    'boom': lambda: mix((tone(1.2, 95, 28, decay=3.5), 1.4, 0), (noise(1.1, 2500, 90, 4), 1.9, 0), (noise(.12, 9000, 3000, 20), .8, 0)),
    'fall': lambda: tone(.6, 700, 120, 'tri', 3),
    'ko': lambda: mix((tone(1.3, 130, 38, decay=3), 1.2, 0), (noise(.8, 5000, 150, 6), 1.4, 0), (tone(1.2, 98, decay=2.5, shape='saw'), .25, .1)),
    'go': lambda: mix((tone(.5, 523, shape='sq', decay=5), .3, 0), (tone(.5, 784, shape='sq', decay=5), .3, 0), (tone(.6, 1047, shape='tri', decay=4), .5, 0)),
    'error': lambda: seq([330, 330, 330], .11, .1, shape='sq', decay=9),
    'move': lambda: tone(.06, 660, shape='tri', decay=25),
    'ok': lambda: seq([660, 990], .06, .15, shape='tri', decay=14),
    'back': lambda: seq([660, 440], .06, .13, shape='tri', decay=14),
}

N = lambda m: 440 * 2 ** ((m - 69) / 12)


def song(bpm, bars, chords, arp, lead, drums, soft):
    beat = 60 / bpm
    total = int(bars * 4 * beat * R)
    out = [0.0] * total

    def put(s, gain, at):
        o = int(at * R)
        for i, v in enumerate(s):
            out[(o + i) % total] += v * gain   # tails wrap round, so the loop is seamless
    cache = {}

    def note(key, make):
        if key not in cache:
            cache[key] = make()
        return cache[key]
    for bar in range(bars):
        root, kind = chords[bar % len(chords)]
        tri = [0, 3 if kind == 'm' else 4, 7, 12]
        t0 = bar * 4 * beat
        for e in range(8):
            if not soft or e in (0, 3, 6):
                m = root - 24 + (12 if e % 4 == 3 and not soft else 0)
                put(note(('b', m), lambda: tone(beat * .48, N(m), shape='saw' if not soft else 'tri', decay=5)), .30, t0 + e * beat / 2)
        for s in range(16):
            if arp[s % len(arp)] is not None and (not soft or s % 2 == 0):
                m = root + tri[arp[s % len(arp)]]
                put(note(('a', m), lambda: tone(.28, N(m), shape='tri', decay=11)), .17, t0 + s * beat / 4)
        for m in [root + x for x in tri[:3]]:
            put(note(('p', m), lambda: tone(beat * 4, N(m), decay=.5, attack=.25)), .055, t0)
        if drums:
            for b in range(4):
                put(note('k', lambda: tone(.22, 140, 42, decay=14)), .62, t0 + b * beat)
                if b % 2:
                    put(note('s', lambda: noise(.17, 5000, 1800, 20)), .55, t0 + b * beat)
                for h in (0, .5):
                    put(note('h', lambda: noise(.04, 10000, decay=70)), .16, t0 + (b + h) * beat)
            if bar % 4 == 3:
                for q in range(4):
                    put(note('s', lambda: None), .3, t0 + (3 + q / 4) * beat)
    for at, m, length in lead:
        put(tone(length * beat * .95, N(m), shape='sq' if not soft else 'sin', decay=1.8, attack=.015, vib=.004), .10 if not soft else .16, at * beat)
    return out


def fight():
    ch = [(57, 'm'), (57, 'm'), (53, 'M'), (55, 'M'), (57, 'm'), (60, 'M'), (53, 'M'), (52, 'M')]
    a = [(0, 76, 1.5), (1.5, 74, .5), (2, 72, 1), (3, 69, 1), (4.5, 72, .5), (5, 74, 1), (6, 76, 2), (8, 77, 1.5), (9.5, 76, .5), (10, 72, 2),
         (12, 74, 1), (13, 79, 1), (14, 74, 2), (16, 81, 1.5), (17.5, 79, .5), (18, 76, 2), (20, 79, 1), (21, 76, 1), (22, 72, 2),
         (24, 69, .5), (24.5, 72, .5), (25, 77, 1.5), (26.5, 76, .5), (27, 74, 1), (28, 76, 1), (29, 80, 1), (30, 83, 2)]
    return song(148, 16, ch, [0, 2, 1, 2, 3, 2, 1, 2], [(t + 32, m, l) for t, m, l in a], True, False)


def menu():
    ch = [(60, 'M'), (57, 'm'), (53, 'M'), (55, 'M')]
    a = [(2, 79, 1.5), (3.5, 76, .5), (4, 74, 1), (5, 72, 3), (9, 69, 1), (10, 72, 1), (11, 77, 1), (12, 74, 4), (18, 76, 1), (19, 79, 1), (20, 84, 2), (22, 81, 2), (24, 77, 3), (27, 76, 1), (28, 74, 4)]
    return song(92, 8, ch, [0, 1, 2, 3, 2, 1, 0, 2], a, False, True)


SFX['music_fight'] = fight
SFX['music_menu'] = menu

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for name in sys.argv[1:] or SFX:
        save(name, SFX[name]())
    print('wrote', len(sys.argv[1:] or SFX), 'sounds')
