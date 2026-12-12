"""Procedural audio for Flora Magica (numpy only).

* music_lofi.wav  - chill lo-fi loop (Rhodes-like chords, soft drums, bass, vinyl crackle)
* ambience_shop.wav - distant murmur of people chatting inside a flower shop + door chime
* sfx_*.wav       - small UI / gameplay sounds

Usage:  python tools/gen_audio.py   (run from the project root)
"""
import os
import wave

import numpy as np

SR = 22050
OUT = os.path.join("assets", "audio")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(42)


def write(name, x, sr=SR):
    x = np.asarray(x, dtype=np.float64)
    peak = np.max(np.abs(x)) or 1.0
    x = x / peak * 0.89
    data = (x * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(data.tobytes())


def lowpass(x, cutoff, sr=SR, soft=0.15):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / sr)
    mask = 1 / (1 + (f / cutoff) ** 4)
    return np.fft.irfft(X * mask, len(x))


def bandpass(x, lo, hi, sr=SR):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / sr)
    mask = (1 / (1 + (lo / np.maximum(f, 1)) ** 4)) * (1 / (1 + (f / hi) ** 4))
    return np.fft.irfft(X * mask, len(x))


def reverb(x, seconds=1.6, mix=0.25, sr=SR):
    n = int(seconds * sr)
    t = np.arange(n) / sr
    ir = rng.standard_normal(n) * np.exp(-t * 4.5 / seconds)
    ir[0] = 0
    ir = lowpass(ir, 3500)
    L = len(x) + n
    y = np.fft.irfft(np.fft.rfft(x, L) * np.fft.rfft(ir, L), L)
    # circular wrap so the loop tail flows into its beginning
    wet = y[: len(x)].copy()
    wet[: n] += y[len(x):len(x) + n][: len(x)]
    wet /= np.max(np.abs(wet)) + 1e-9
    return x * (1 - mix) + wet * mix * np.max(np.abs(x))


def env_adsr(n, a, d, s, r, sr=SR):
    a, d, r = int(a * sr), int(d * sr), int(r * sr)
    e = np.ones(n) * s
    e[:a] = np.linspace(0, 1, a, endpoint=False) if a else e[:a]
    e[a:a + d] = np.linspace(1, s, max(0, min(d, n - a)))[: len(e[a:a + d])]
    if r:
        e[-r:] *= np.linspace(1, 0, r)
    return e


def midi(m):
    return 440.0 * 2 ** ((m - 69) / 12)


# --------------------------------------------------------------------------------------
# MUSIC
# --------------------------------------------------------------------------------------
def rhodes(freq, dur, vel=0.5):
    n = int(dur * SR)
    t = np.arange(n) / SR
    wob = 1 + 0.0025 * np.sin(2 * np.pi * 0.6 * t)  # tape wow
    x = (np.sin(2 * np.pi * freq * wob * t) * 1.0 + np.sin(2 * np.pi * 2 * freq * t) * 0.35 * np.exp(-t * 3)
         + np.sin(2 * np.pi * 3 * freq * t) * 0.12 * np.exp(-t * 6) + np.sin(2 * np.pi * 7 * freq * t) * 0.05 * np.exp(-t * 18))
    return x * np.exp(-t * 0.9) * env_adsr(n, 0.008, 0.2, 0.9, min(0.4, dur * 0.4)) * vel


def kick(vel=1.0):
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    f = 50 + 70 * np.exp(-t * 30)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-t * 9) * vel


def snare(vel=1.0):
    n = int(0.25 * SR)
    t = np.arange(n) / SR
    noise = bandpass(rng.standard_normal(n), 900, 5000)
    body = np.sin(2 * np.pi * 190 * t) * np.exp(-t * 25)
    return (noise * np.exp(-t * 16) * 0.6 + body * 0.5) * vel


def hat(vel=1.0, open_=False):
    n = int((0.18 if open_ else 0.05) * SR)
    t = np.arange(n) / SR
    noise = bandpass(rng.standard_normal(n), 6000, 10000)
    return noise * np.exp(-t * (18 if open_ else 70)) * vel


def place(buf, sig, pos):
    """Add sig into buf at pos, wrapping around the end (seamless loops)."""
    n = len(buf)
    pos = int(pos) % n
    end = min(n, pos + len(sig))
    buf[pos:end] += sig[: end - pos]
    rest = sig[end - pos:]
    if len(rest):
        place(buf, rest, 0)


def music():
    bpm = 78
    beat = 60 / bpm
    bars = 16
    total = int(bars * 4 * beat * SR)
    keys = np.zeros(total)
    bass = np.zeros(total)
    drums = np.zeros(total)
    melody = np.zeros(total)
    # Fmaj9 - Em7 - Dm9 - Cmaj7(add9)  : warm and cozy
    prog = [
        [53, 57, 60, 64, 67],
        [52, 55, 59, 62, 66],
        [50, 53, 57, 60, 64],
        [48, 52, 55, 59, 62],
    ]
    bass_notes = [41, 40, 38, 36]
    swing = 0.12 * beat
    for bar in range(bars):
        ch = prog[bar % 4]
        t0 = bar * 4 * beat
        # chords: strum on 1 and a lazy push on the "and" of 2
        for hit, dur, vel in ((0.0, 2.4, 0.55), (2.5, 1.4, 0.35)):
            for i, m in enumerate(ch):
                place(keys, rhodes(midi(m), dur * beat, vel * (0.9 if i else 1.0)), (t0 + hit * beat + i * 0.012) * SR)
        # bass
        for hit, dur in ((0, 1.5), (2.5, 1.0), (3.5, 0.5)):
            n = int(dur * beat * SR)
            t = np.arange(n) / SR
            f = midi(bass_notes[bar % 4] + (7 if hit == 3.5 else 0))
            sig = (np.sin(2 * np.pi * f * t) + 0.25 * np.sin(4 * np.pi * f * t)) * env_adsr(n, 0.01, 0.1, 0.8, 0.08)
            place(bass, sig * 0.55, (t0 + hit * beat) * SR)
        # drums (boom-bap, swung 8ths)
        if bar >= 1:
            for b in range(4):
                tb = t0 + b * beat
                if b in (0,):
                    place(drums, kick(1.0), tb * SR)
                if b == 2:
                    place(drums, kick(0.7), (tb + 0.5 * beat + swing) * SR)
                if b in (1, 3):
                    place(drums, snare(0.55), tb * SR)
                place(drums, hat(0.25), tb * SR)
                place(drums, hat(0.15, open_=(b == 3 and bar % 2)), (tb + 0.5 * beat + swing) * SR)
        # little pentatonic melody on even bars (after the intro)
        if bar >= 4 and bar % 2 == 0:
            scale = [72, 74, 76, 79, 81, 84]
            mrng = np.random.default_rng(bar)
            for k in range(5):
                note = scale[mrng.integers(0, len(scale))]
                st = t0 + (k * 0.75 + mrng.uniform(0, 0.2)) * beat
                place(melody, rhodes(midi(note), 0.9 * beat, 0.22), st * SR)
    keys = lowpass(keys, 2600)
    melody = lowpass(melody, 3200)
    mix = keys * 0.7 + bass * 0.6 + drums * 0.45 + melody * 0.5
    mix = reverb(mix, 1.4, 0.18)
    # vinyl crackle + hiss
    crackle = np.zeros(total)
    idx = rng.integers(0, total, total // 900)
    crackle[idx] = rng.uniform(-1, 1, len(idx))
    crackle = lowpass(crackle, 4000) * 2.0
    hiss = lowpass(rng.standard_normal(total), 6000) * 0.012
    mix = mix / np.max(np.abs(mix)) + crackle * 0.08 + hiss
    mix = lowpass(mix, 7000)
    write("music_lofi", mix)


# --------------------------------------------------------------------------------------
# AMBIENCE: indistinct chatter in a flower shop (formant-synthesised "walla")
# --------------------------------------------------------------------------------------
VOWELS = [(730, 1090, 2440), (270, 2290, 3010), (530, 1840, 2480), (570, 840, 2410), (300, 870, 2240),
          (660, 1720, 2410), (490, 1350, 1690)]


def syllable(f0, dur, vowel, sr=SR):
    n = int(dur * sr)
    t = np.arange(n) / sr
    # gentle intonation contour
    f0c = f0 * (1 + 0.08 * np.sin(np.pi * t / dur) - 0.05 * t / dur)
    phase = 2 * np.pi * np.cumsum(f0c) / sr
    x = np.zeros(n)
    nh = int(3500 // f0)
    for k in range(1, nh + 1):
        fk = k * f0
        amp = 0.0
        for j, F in enumerate(vowel):
            bw = 90 + 40 * j
            amp += (1.0 / (j + 1)) * np.exp(-((fk - F) ** 2) / (2 * bw ** 2))
        amp += 0.02 / k
        x += amp * np.sin(k * phase)
    e = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 0.7
    return x * e


def voice(seconds, f0, seed):
    r = np.random.default_rng(seed)
    n = int(seconds * SR)
    out = np.zeros(n)
    pos = r.uniform(0, 2)
    while pos < seconds - 1:
        # a phrase of a few syllables, then a pause
        for _ in range(r.integers(3, 10)):
            d = r.uniform(0.09, 0.22)
            s = syllable(f0 * r.uniform(0.9, 1.15), d, VOWELS[r.integers(0, len(VOWELS))])
            # consonant-ish noise burst
            if r.random() < 0.5:
                m = int(0.03 * SR)
                s[:m] += bandpass(r.standard_normal(m), 2500, 7000) * 0.15
            place(out, s * r.uniform(0.6, 1.0), pos * SR)
            pos += d + r.uniform(0.0, 0.05)
        pos += r.uniform(0.6, 2.5)
        # occasional soft laugh
        if r.random() < 0.12:
            for _ in range(4):
                place(out, syllable(f0 * 1.3, 0.09, VOWELS[0]) * 0.6, pos * SR)
                pos += 0.13
            pos += 0.8
    return out


def chime():
    n = int(2.5 * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for i, f in enumerate((1568, 1976, 2349, 2637)):
        d = int(i * 0.09 * SR)
        tt = t[: n - d]
        x[d:] += np.sin(2 * np.pi * f * tt) * np.exp(-tt * 2.2) * (0.6 - i * 0.08)
    return x


def ambience():
    seconds = 48
    n = int(seconds * SR)
    mix = np.zeros(n)
    speakers = [(115, 1), (210, 2), (180, 3), (98, 4), (240, 5), (140, 6)]
    for i, (f0, seed) in enumerate(speakers):
        v = voice(seconds, f0, seed)
        mix += v * (0.5 if i < 2 else 0.35)
    mix = bandpass(mix, 180, 2200)  # muffled, other side of the shop
    mix = reverb(mix, 1.8, 0.45)
    room = lowpass(rng.standard_normal(n), 500) * 0.05
    mix = mix / (np.max(np.abs(mix)) + 1e-9) + room
    # door chime twice per loop, birds outside
    place(mix, chime() * 0.25, 9 * SR)
    place(mix, chime() * 0.2, 33 * SR)
    for bt in (4.0, 21.5, 40.0):
        for k in range(3):
            nn = int(0.12 * SR)
            tt = np.arange(nn) / SR
            f = 3200 + 900 * np.sin(np.pi * tt / 0.12)
            place(mix, np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * tt / 0.12) * 0.07, (bt + k * 0.18) * SR)
    write("ambience_shop", mix)


# --------------------------------------------------------------------------------------
# SFX
# --------------------------------------------------------------------------------------
def tone(f0, f1, dur, decay=8.0, harm=0.2):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = np.geomspace(f0, f1, n)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return (np.sin(ph) + harm * np.sin(2 * ph)) * np.exp(-t * decay)


def add(*xs):
    n = max(len(x) for x in xs)
    out = np.zeros(n)
    for x in xs:
        out[: len(x)] += x
    return out


def sfx():
    # water drop "bloop"
    write("sfx_water", add(tone(1400, 380, 0.16, 18), 0.3 * tone(2600, 900, 0.08, 30)))
    # harvest: coin sparkle
    x = np.zeros(int(0.6 * SR))
    for i, f in enumerate((1318, 1760, 2637)):
        place(x, tone(f, f, 0.45, 9, 0.1) * (1 - i * 0.2), i * 0.06 * SR)
    write("sfx_harvest", x)
    # buy / pop
    write("sfx_buy", add(tone(500, 900, 0.12, 20, 0.4), 0.5 * tone(900, 1300, 0.1, 25)))
    # plant (soft thump + rustle)
    n = int(0.25 * SR)
    t = np.arange(n) / SR
    write("sfx_plant", tone(160, 80, 0.25, 18) + bandpass(rng.standard_normal(n), 1500, 6000) * np.exp(-t * 25) * 0.3)
    # error
    write("sfx_error", tone(220, 180, 0.18, 12, 0.5))
    # event appear (magic shimmer)
    x = np.zeros(int(0.9 * SR))
    for i, f in enumerate((880, 1109, 1319, 1760, 2217)):
        place(x, tone(f, f * 1.01, 0.5, 7, 0.05) * 0.6, i * 0.07 * SR)
    write("sfx_event", x)
    # pest squish
    n = int(0.2 * SR)
    t = np.arange(n) / SR
    write("sfx_squish", bandpass(rng.standard_normal(n), 200, 1800) * np.exp(-t * 20) + tone(300, 90, 0.2, 15) * 0.6)
    # prestige / level up arpeggio
    x = np.zeros(int(1.8 * SR))
    for i, m in enumerate((60, 64, 67, 72, 76, 79, 84)):
        place(x, rhodes(midi(m), 1.0, 0.5), i * 0.11 * SR)
    write("sfx_prestige", reverb(x, 1.2, 0.3))
    # ui click
    write("sfx_click", tone(1800, 1200, 0.05, 60, 0.0))
    # order complete (cash register-ish ding)
    x = np.zeros(int(1.0 * SR))
    place(x, tone(2093, 2093, 0.9, 5, 0.1), 0)
    place(x, tone(2637, 2637, 0.9, 5, 0.1) * 0.7, 0.08 * SR)
    write("sfx_order", x)


if __name__ == "__main__":
    sfx()
    ambience()
    music()
    print("audio written to", OUT)
