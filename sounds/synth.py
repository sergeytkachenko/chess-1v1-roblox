# Makes simple versions of the nine game sounds in code, without ElevenLabs: py sounds/synth.py
# Careful: it overwrites the ElevenLabs versions, which have the same file names.
# Writes mono 44.1 kHz wav files next to this script. Only the standard library is needed.
import array
import math
import random
import sys
import wave
from pathlib import Path

RATE = 44100
TAU = 2 * math.pi


class Track:
    def __init__(self, seconds):
        self.data = [0.0] * int(seconds * RATE)

    def add(self, start, samples, gain=1.0):
        offset = int(start * RATE)
        for i, value in enumerate(samples):
            if offset + i >= len(self.data):
                break
            self.data[offset + i] += value * gain

    def room(self, amount):
        """A few fading echoes, so that the sound is not completely dry."""
        dry = list(self.data)
        for delay, gain in ((0.031, 0.5), (0.047, 0.4), (0.071, 0.3), (0.103, 0.2)):
            shift = int(delay * RATE)
            for i in range(shift, len(dry)):
                self.data[i] += dry[i - shift] * gain * amount

    def save(self, path):
        fade = int(0.03 * RATE)
        for i in range(fade):
            self.data[-1 - i] *= i / fade
        peak = max(abs(v) for v in self.data)
        pcm = array.array("h", (int(v / peak * 0.85 * 32767) for v in self.data))
        if sys.byteorder == "big":
            pcm.byteswap()
        with wave.open(str(path), "wb") as out:
            out.setnchannels(1)
            out.setsampwidth(2)
            out.setframerate(RATE)
            out.writeframes(pcm.tobytes())


def note(name):
    names = {"C": 0, "Db": 1, "D": 2, "Eb": 3, "E": 4, "F": 5, "Gb": 6, "G": 7, "Ab": 8, "A": 9, "Bb": 10, "B": 11}
    return 440 * 2 ** ((names[name[:-1]] - 9) / 12 + int(name[-1]) - 4)


def modes(freq, seconds, partials):
    """Struck object: partials are (ratio, gain, decay per second)."""
    return [
        min(1, i / 40) * sum(g * math.exp(-d * i / RATE) * math.sin(TAU * freq * r * i / RATE) for r, g, d in partials)
        for i in range(int(seconds * RATE))
    ]


def wood(freq, seconds=0.25):
    body = modes(freq, seconds, ((1, 1, 28), (2.57, 0.6, 45), (4.3, 0.35, 70), (6.9, 0.2, 110)))
    for i in range(int(0.006 * RATE)):
        body[i] += random.uniform(-0.8, 0.8) * (1 - i / (0.006 * RATE))
    return body


def marimba(freq, seconds=0.7):
    return modes(freq, seconds, ((1, 1, 6), (3.93, 0.3, 16), (9.2, 0.12, 35)))


def bell(freq, seconds=0.5):
    return modes(freq, seconds, ((1, 1, 8), (2.01, 0.4, 11), (3.02, 0.2, 16)))


def brass(freq, seconds, bright=1.0, vibrato=0.0, wah=False, bend=0.0):
    out, phase = [], 0.0
    count = int(seconds * RATE)
    top = min(14, int(RATE * 0.4 / freq))
    for i in range(count):
        t = i / RATE
        shift = vibrato * min(1, t * 3) * math.sin(TAU * 5.5 * t) - bend * (i / count) ** 2
        phase += TAU * freq * 2 ** (shift / 12) / RATE
        level = min(1, t / 0.025) * min(1, (count - i) / (0.05 * RATE))
        tone = bright * (0.35 + 0.65 * min(1, t / 0.06))
        if wah:
            tone *= 0.35 + 0.65 * math.sin(math.pi * min(1, t / min(seconds, 0.4)))
        rolloff = 0.45 + 0.42 * min(1, tone)
        out.append(level * sum(rolloff ** (h - 1) * math.sin(h * phase) for h in range(1, top + 1)) * 0.5)
    return out


def band_noise(seconds, freq, width, envelope):
    """Noise through a moving band-pass filter; freq and envelope take progress from 0 to 1."""
    out, low, band = [], 0.0, 0.0
    count = int(seconds * RATE)
    for i in range(count):
        p = i / count
        f = 2 * math.sin(math.pi * freq(p) / RATE)
        low += f * band
        band += f * (random.uniform(-1, 1) - low - width * band)
        out.append(band * envelope(p))
    return out


def glide(start, end, seconds, decay):
    out, phase = [], 0.0
    count = int(seconds * RATE)
    for i in range(count):
        phase += TAU * start * (end / start) ** (i / count) / RATE
        out.append(min(1, i / 60) * math.exp(-decay * i / RATE) * math.sin(phase))
    return out


def ha(freq, seconds=0.13):
    """One syllable of an evil chuckle: a buzzy voice shaped by two vowel resonances, with some breath."""
    voice = [0.0] * int(seconds * RATE)
    for h in range(1, 25):
        f = freq * h
        gain = 1 / (1 + ((f - 650) / 140) ** 2) + 0.6 / (1 + ((f - 1150) / 180) ** 2) + 0.04
        for i in range(len(voice)):
            voice[i] += gain * math.sin(TAU * f * (1 - 0.12 * i / len(voice)) * i / RATE)
    breath = band_noise(seconds, lambda p: 1400, 0.7, lambda p: 0.25 * (1 - p))
    return [math.sin(math.pi * (i / len(voice)) ** 0.6) * (v + b) for i, (v, b) in enumerate(zip(voice, breath))]


def move():
    t = Track(0.35)
    t.add(0, wood(430))
    t.add(0.035, wood(610, 0.1), 0.25)
    return t


def capture():
    t = Track(0.8)
    t.add(0, band_noise(0.2, lambda p: 500 + 3500 * p, 0.5, lambda p: p ** 2), 0.5)
    t.add(0.18, wood(230, 0.35), 1.1)
    t.add(0.2, glide(720, 210, 0.35, 9), 0.9)
    for i in range(5):
        t.add(0.3 + i * 0.055, wood(random.uniform(500, 900), 0.1), 0.25 - i * 0.04)
    t.room(0.25)
    return t


def check():
    t = Track(0.95)
    for start, seconds in ((0, 0.16), (0.24, 0.42)):
        for name in ("A2", "C3", "Eb3", "A3"):
            t.add(start, brass(note(name), seconds), 0.5)
    t.room(0.5)
    return t


def choose():
    t = Track(1.1)
    t.add(0, band_noise(0.6, lambda p: 1800 + 1300 * math.sin(p * 9), 0.25, lambda p: math.sin(math.pi * p) ** 2), 0.25)
    for i, name in enumerate(("E6", "G6", "Bb6", "E7")):
        t.add(0.42 + i * 0.07, bell(note(name)), 0.35)
    t.room(0.6)
    return t


def betrayal():
    t = Track(3.0)
    t.add(0, band_noise(0.3, lambda p: 3000 + 5000 * p, 0.15, lambda p: p * (1 - p) * 4), 0.4)
    t.add(0.16, modes(2350, 0.7, ((1, 1, 6), (1.41, 0.8, 7), (1.93, 0.6, 8), (2.74, 0.5, 10))), 0.3)
    for start, seconds, chord in (
        (0.5, 0.2, ("D2", "D3", "F3")),
        (0.78, 0.2, ("D2", "D3", "F3")),
        (1.08, 1.0, ("Ab1", "Ab2", "D3", "F3", "B3")),
    ):
        for name in chord:
            t.add(start, brass(note(name), seconds, vibrato=0.15), 0.6)
        t.add(start, glide(110, 45, 0.4, 9), 1.4)
    for i, freq in enumerate((205, 190, 176, 160, 142)):
        t.add(2.08 + i * 0.16, ha(freq), 0.42)
    t.room(0.5)
    return t


def start():
    t = Track(1.4)
    for begin, seconds, name in ((0, 0.12, "C5"), (0.15, 0.12, "C5"), (0.3, 0.12, "C5"), (0.45, 0.6, "G5")):
        t.add(begin, brass(note(name), seconds, vibrato=0.25))
    t.add(0.45, brass(note("E5"), 0.6, vibrato=0.25), 0.7)
    t.add(0.45, brass(note("C4"), 0.6), 0.6)
    t.room(0.5)
    return t


def win():
    t = Track(2.6)
    for begin, seconds, name in ((0, 0.14, "G4"), (0.16, 0.14, "C5"), (0.32, 0.14, "E5"), (0.48, 0.28, "G5"), (0.8, 0.14, "E5")):
        t.add(begin, brass(note(name), seconds))
    for name in ("C4", "G4", "C5", "E5", "G5"):
        t.add(0.98, brass(note(name), 1.1, vibrato=0.2), 0.55)
    for i, name in enumerate(("C6", "E6", "G6", "C7", "E7")):
        t.add(1.0 + i * 0.08, bell(note(name)), 0.3)
    for _ in range(16):
        pop = random.uniform(1200, 3000)
        t.add(random.uniform(1.0, 2.2), band_noise(0.05, lambda p: pop, 0.4, lambda p: (1 - p) ** 3), 0.6)
    t.room(0.5)
    return t


def lose():
    t = Track(3.0)
    for begin, seconds, name in ((0, 0.34, "D4"), (0.38, 0.34, "Db4"), (0.76, 0.34, "C4")):
        t.add(begin, brass(note(name), seconds, wah=True))
    t.add(1.14, brass(note("B3"), 1.0, vibrato=0.6, wah=True, bend=2.0))
    t.add(2.15, wood(210, 0.35), 0.9)
    begin, gap = 2.3, 0.12
    for i in range(8):
        t.add(begin, wood(330 + 25 * (i % 2), 0.12), 0.4 - i * 0.045)
        begin += gap
        gap *= 0.82
    t.room(0.35)
    return t


def draw():
    t = Track(1.3)
    t.add(0, marimba(note("G4")))
    t.add(0.24, marimba(note("Gb4")))
    boing, phase = [], 0.0
    for i in range(int(0.7 * RATE)):
        s = i / RATE
        phase += TAU * (190 + 130 * s + 90 * math.exp(-3 * s) * math.sin(TAU * 13 * s)) / RATE
        boing.append(min(1, i / 60) * math.exp(-5 * s) * (math.sin(phase) + 0.4 * math.sin(2 * phase)))
    t.add(0.52, boing, 0.9)
    t.room(0.3)
    return t


if __name__ == "__main__":
    for make in (move, capture, check, choose, betrayal, start, win, lose, draw):
        random.seed(make.__name__)
        track = make()
        track.save(Path(__file__).with_name(make.__name__ + ".wav"))
        print(f"{make.__name__}: {len(track.data) / RATE:.2f} s")
