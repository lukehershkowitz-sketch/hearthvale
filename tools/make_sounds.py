"""Synthesizes Hearthvale's music, ambience and sound effects into assets/audio/*.ogg.

Everything is generated from code (plucked strings, filtered noise, sine chirps),
so the sounds are original and can be re-made: python3 tools/make_sounds.py
Needs numpy and ffmpeg (with libvorbis).
"""
import os
import subprocess
import tempfile
import wave

import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(1220)


def pluck(freq, dur, bright=0.5, decay=0.996):
    """Karplus-Strong plucked string."""
    n = int(SR * dur)
    period = max(2, int(SR / freq))
    buf = rng.uniform(-1, 1, period)
    # soften the excitation for a warmer, lute-like tone
    for _ in range(int((1 - bright) * 4)):
        buf = 0.5 * (buf + np.roll(buf, 1))
    out = np.zeros(n)
    for i in range(n):
        j = i % period
        out[i] = buf[j]
        buf[j] = decay * 0.5 * (buf[j] + buf[(j + 1) % period])
    env = np.minimum(1.0, np.arange(n) / (0.004 * SR))
    return out * env


def sine(freq, dur, amp=1.0):
    t = np.arange(int(SR * dur)) / SR
    return amp * np.sin(2 * np.pi * freq * t)


def lowpass(x, a):
    """One-pole low-pass; a near 1 = darker."""
    y = np.zeros_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = a * acc + (1 - a) * v
        y[i] = acc
    return y


def adsr(n, a=0.01, r=0.2):
    env = np.ones(n)
    na, nr = int(a * SR), int(r * SR)
    if na:
        env[:na] = np.linspace(0, 1, na)
    if nr and nr < n:
        env[-nr:] *= np.linspace(1, 0, nr)
    return env


def place(track, sound, t):
    i = int(t * SR)
    end = min(len(track), i + len(sound))
    track[i:end] += sound[: end - i]


def loopify(track, length):
    """Fold the tail past `length` seconds back onto the start so the loop is seamless."""
    n = int(length * SR)
    out = track[:n].copy()
    tail = track[n:]
    out[: len(tail)] += tail[: n]
    return out


def save(name, x, peak=0.8):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    data = (x * 32767).astype(np.int16)
    os.makedirs(OUT, exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as f:
        tmp = f.name
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    dst = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "3", dst], check=True)
    os.remove(tmp)
    print(name, f"{len(x) / SR:.1f}s", os.path.getsize(dst), "bytes")


def note(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def music():
    """A calm lute-and-pad tune in D major pentatonic, 4 chords x 4 bars, looping."""
    bpm = 80
    beat = 60 / bpm
    bars = 16
    length = bars * 4 * beat
    track = np.zeros(int((length + 4) * SR))
    chords = [(50, [62, 66, 69]), (47, [59, 62, 66]), (43, [59, 62, 67]), (45, [61, 64, 69])]  # D Bm G A
    scale = [62, 64, 66, 69, 71, 74, 76, 78, 81]
    pos = 3
    for bar in range(bars):
        root, triad = chords[(bar // 2) % 4]
        t0 = bar * 4 * beat
        # bass on beats 1 and 3
        place(track, 0.55 * pluck(note(root - 12), 2.0, 0.2, 0.997), t0)
        place(track, 0.35 * pluck(note(root - 5), 1.6, 0.2, 0.996), t0 + 2 * beat)
        # soft pad
        n = int(4 * beat * SR)
        pad = sum(sine(note(m), 4 * beat, 0.05) + sine(note(m) * 1.003, 4 * beat, 0.03) for m in triad)
        pad *= adsr(n, 0.8, 0.9)
        place(track, pad, t0)
        # arpeggio on the off-beats, gentle
        for k, m in enumerate([triad[0], triad[1], triad[2], triad[1]]):
            place(track, 0.18 * pluck(note(m), 1.0, 0.4), t0 + (k + 0.5) * beat)
        # melody: a slow random walk, resting now and then; phrase ends land on chord tones
        for e in range(8):
            if rng.random() < 0.3 and e % 4 != 0:
                continue
            pos = int(np.clip(pos + rng.choice([-2, -1, -1, 0, 1, 1, 2]), 0, len(scale) - 1))
            m = scale[pos]
            if e == 7 and bar % 2 == 1:
                m = min(triad, key=lambda c: abs(c + 12 - m)) + 12
            place(track, 0.42 * pluck(note(m), 1.4, 0.65), t0 + e * beat / 2)
    out = loopify(track, length)
    save("music", lowpass(out, 0.25), 0.7)


def wind(length, strength):
    n = int(length * SR)
    noise = rng.uniform(-1, 1, n)
    w = lowpass(lowpass(noise, 0.985), 0.97)
    t = np.arange(n) / SR
    swell = 0.6 + 0.4 * np.sin(2 * np.pi * t / length * 2) * np.sin(2 * np.pi * t / length * 3 + 1)
    return w * swell * strength


def bird_chirp(f0, f1, dur):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = np.linspace(f0, f1, n) + 120 * np.sin(2 * np.pi * 38 * t)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.sin(np.pi * np.arange(n) / n) ** 2


def day_ambience():
    length = 32
    track = np.zeros(int((length + 2) * SR))
    track[: int(length * SR)] += wind(length, 1.0) * 0.5
    t = 0.5
    while t < length:
        kind = rng.integers(0, 3)
        base = rng.uniform(2600, 4200)
        if kind == 0:  # a run of quick chirps
            for i in range(rng.integers(3, 7)):
                place(track, 0.25 * bird_chirp(base, base * 1.25, 0.06), t + i * 0.09)
        elif kind == 1:  # a two-note call
            place(track, 0.25 * bird_chirp(base, base * 0.8, 0.18), t)
            place(track, 0.22 * bird_chirp(base * 1.2, base * 0.9, 0.2), t + 0.28)
        else:  # a trill
            place(track, 0.18 * bird_chirp(base * 0.9, base * 1.1, 0.5), t)
        t += rng.uniform(1.2, 3.5)
    save("ambience_day", loopify(track, length), 0.55)


def night_ambience():
    length = 32
    track = np.zeros(int((length + 2) * SR))
    track[: int(length * SR)] += wind(length, 1.0) * 0.35
    for freq, rate, gap, amp in [(4400, 32, 0.9, 0.1), (3900, 28, 1.3, 0.07)]:
        t = rng.uniform(0, 0.5)
        while t < length:
            for p in range(3):
                place(track, sine(freq, 0.022, amp) * np.hanning(int(0.022 * SR)), t + p / rate)
            t += gap + rng.uniform(-0.1, 0.1)
    for t in [6.0, 19.5]:  # a distant owl
        for k, d in enumerate([0.35, 0.6]):
            n = int(d * SR)
            tt = np.arange(n) / SR
            hoot = np.sin(2 * np.pi * (390 - 30 * tt / d) * tt) * np.sin(np.pi * np.arange(n) / n) ** 1.5
            place(track, 0.12 * hoot, t + k * 0.55)
    save("ambience_night", loopify(track, length), 0.5)


def sfx():
    # place: a wooden knock
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    knock = np.sin(2 * np.pi * (140 - 60 * t) * t) * np.exp(-t * 18)
    knock += 0.4 * lowpass(rng.uniform(-1, 1, n), 0.6) * np.exp(-t * 60)
    save("place", np.concatenate([knock, 0.6 * pluck(note(57), 0.4, 0.3)[: n]]) , 0.8)
    # road: a soft scrape of dirt
    n = int(0.18 * SR)
    scrape = lowpass(rng.uniform(-1, 1, n), 0.8) * np.sin(np.pi * np.arange(n) / n)
    save("road", scrape, 0.5)
    # demolish: a crumble
    track = np.zeros(int(0.6 * SR))
    for i in range(6):
        m = int(rng.uniform(0.05, 0.15) * SR)
        burst = lowpass(rng.uniform(-1, 1, m), 0.85) * np.exp(-np.arange(m) / m * 4)
        place(track, burst * (1 - i * 0.12), i * 0.07)
    save("demolish", track, 0.75)
    # coin: two bright pings
    track = np.zeros(int(0.5 * SR))
    for k, f in enumerate([1318.5, 1760.0]):
        n = int(0.3 * SR)
        tt = np.arange(n) / SR
        place(track, np.sin(2 * np.pi * f * tt) * np.exp(-tt * 14), k * 0.07)
    save("coin", track, 0.5)
    # unlock: a rising arpeggio
    track = np.zeros(int(1.6 * SR))
    for k, m in enumerate([62, 66, 69, 74]):
        place(track, pluck(note(m), 1.0, 0.7), k * 0.11)
    save("unlock", track, 0.7)
    # upgrade: arpeggio and a held chord
    track = np.zeros(int(2.2 * SR))
    for k, m in enumerate([62, 66, 69, 74, 78]):
        place(track, pluck(note(m), 1.2, 0.7), k * 0.09)
    for m in [62, 66, 69, 74]:
        place(track, 0.6 * pluck(note(m), 1.6, 0.5), 0.5)
    save("upgrade", track, 0.75)
    # click: a tiny wooden tick
    n = int(0.05 * SR)
    tt = np.arange(n) / SR
    save("click", np.sin(2 * np.pi * 900 * tt) * np.exp(-tt * 120), 0.4)


if __name__ == "__main__":
    sfx()
    day_ambience()
    night_ambience()
    music()
