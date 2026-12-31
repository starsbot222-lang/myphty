"""Plays "Happy Birthday to You", a tune free for anyone to use, on a made-up
music box, and again as a merry waltz. Writes the two files of web/music that
web/party.js plays. Needs numpy and PyAV.

    python tool/birthday_music.py web/music
"""
import sys
from pathlib import Path

import av
import numpy as np

RATE = 44100
rnd = np.random.default_rng(4)

# (note above middle C, beats); it starts on the third beat of a bar.
TUNE = [(0, .75), (0, .25), (2, 1), (0, 1), (5, 1), (4, 2),
        (0, .75), (0, .25), (2, 1), (0, 1), (7, 1), (5, 2),
        (0, .75), (0, .25), (12, 1), (9, 1), (5, 1), (4, 1), (2, 2),
        (10, .75), (10, .25), (9, 1), (5, 1), (7, 1), (5, 2)]
# A third or so below, where it sounds well.
BELOW = [None, None, -3, -3, 0, 0, None, None, -1, -3, 4, 0, None, None, 9, 5, 0, 0, -2, 7, 7, 5, 0, 4, 0]
F, C, B = (-7, 5, 9, 12), (-12, 4, 7, 10), (-14, 5, 10, 14)  # bass, then the chord above it
BARS = [(F, F, F), (C, C, C), (C, C, C), (F, F, F), (F, F, F), (B, B, B), (F, F, C), (F, F, F)]


def hertz(note):
    return 261.626 * 2 ** (note / 12)


def tone(freq, length, partials, attack=.002):
    t = np.arange(int(length * RATE)) / RATE
    out = sum(a * np.exp(-t / d) * np.sin(2 * np.pi * freq * k * t) for k, a, d in partials if freq * k < 16000)
    return out * np.minimum(1, t / attack) * np.minimum(1, (length - t) / .02)


def box(freq):  # a tine of a music box
    d = min(1.6, 700 / freq)
    return tone(freq, 3.2, [(1, 1, d), (2, .22, d * .6), (3.01, .12, d * .3), (5.4, .1, d * .09), (8.2, .05, .03)], .001)


def bell(freq):
    return tone(freq, 1.8, [(1, 1, .5), (2.76, .3, .16), (5.4, .16, .06), (2, .15, .3)], .001)


def pluck(freq):
    return tone(freq, .7, [(k, .8 / k ** 1.3, .34 / k ** .5) for k in range(1, 9)])


def horn(freq, length):
    t = np.arange(int(length * RATE)) / RATE
    swell = np.minimum(1, t / .04) * np.minimum(1, (length - t) / .12)
    return sum(np.sin(2 * np.pi * freq * k * t + .006 * k * np.sin(31 * t)) * swell ** (1 + k * .25) / k ** 1.5 for k in range(1, 8))


def noise(length, decay, bright):
    x = rnd.normal(size=int(length * RATE))
    if bright:
        x = np.diff(x, prepend=0)
    return x * np.exp(-np.arange(len(x)) / RATE / decay)


class Tape:
    def __init__(self, seconds):
        self.dry, self.wet = np.zeros((2, 2, int((seconds + 5) * RATE)))
        self.seconds = seconds

    def put(self, at, sound, loud, pan=0., echo=.3):
        i = int(at * RATE)
        sides = np.array([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)])[:, None] * sound * loud
        self.dry[:, i:i + len(sound)] += sides
        self.wet[:, i:i + len(sound)] += sides * echo

    def save(self, path, peak):
        n = int(1.8 * RATE)
        room = rnd.normal(size=(2, n)) * np.exp(-np.arange(n) / RATE / .42)
        room[:, :int(.012 * RATE)] = 0
        room /= np.sqrt((room ** 2).sum(axis=1, keepdims=True))
        size = self.wet.shape[1] + n
        ring = np.fft.irfft(np.fft.rfft(self.wet, size) * np.fft.rfft(room, size), size)[:, :self.wet.shape[1]]
        out = self.dry + ring
        # What rings on past the end is heard at the start, so that it repeats unnoticed.
        end = int(self.seconds * RATE)
        tail = out[:, end:]
        out = out[:, :end]
        out[:, :tail.shape[1]] += tail
        out = np.tanh(out / np.abs(out).max() * 1.25)
        out = (out / np.abs(out).max() * peak).astype(np.float32)
        file = av.open(str(path), "w", format="mp4", options={"movflags": "faststart"})
        stream = file.add_stream("aac", rate=RATE)
        stream.bit_rate, stream.layout = 112000, "stereo"
        for i in range(0, out.shape[1], 1024):
            frame = av.AudioFrame.from_ndarray(np.ascontiguousarray(out[:, i:i + 1024]), format="fltp", layout="stereo")
            frame.rate, frame.pts = RATE, i
            file.mux(stream.encode(frame))
        file.mux(stream.encode(None))
        file.close()
        print(f"{path}: {self.seconds:.1f} s, {path.stat().st_size / 1e6:.2f} MB")


def quiet(path):
    beat = 60 / 92
    tape = Tape(beat * 3 * 20)
    bars = [(F, F, F)] * 2 + BARS + [(F, F, F), (C, C, C)] + BARS
    for i, bar in enumerate(bars):
        for j, chord in enumerate(bar):
            t = (i * 3 + j) * beat + rnd.uniform(0, .012)
            tape.put(t, box(hertz(chord[0 if j == 0 else j + 1] + 12)), .24 if j == 0 else .15, -.35)
            tape.put(t + beat / 2, box(hertz(chord[1 + (j + 1) % 3] + 12)), .09, -.2)
    for start, high in ((2 * 3 - 1, 12), (12 * 3 - 1, 12)):
        at = start
        for k, (note, beats) in enumerate(TUNE):
            t = at * beat + rnd.uniform(0, .015)
            tape.put(t, box(hertz(note + high)), .5, .15, .4)
            if start > 6:  # the second time an octave above joins in
                tape.put(t + .01, box(hertz(note + high + 12)), .16, .4, .5)
            at += beats
    tape.save(path, .7)


def merry(path):
    beat = 60 / 150
    fanfare = 9  # beats
    rounds = 4
    tape = Tape((fanfare + rounds * 24) * beat)
    # Ta-da-da-daa, as the candles go out.
    for at, notes, long in ((0, (0, 4, 7), .5), (1, (0, 4, 7), .5), (2, (4, 7, 10), .5), (3, (5, 9, 12, 17), 4.2)):
        for n in notes:
            tape.put(at * beat, horn(hertz(n), long * beat), .13, .1)
        tape.put(at * beat, bell(hertz(notes[-1] + 12)), .2, .3)
    tape.put(3 * beat, noise(2.6, .7, True), .10, 0)
    for k in range(16):  # and glitter
        tape.put((4 + k * .22) * beat, bell(hertz([5, 9, 12, 14, 17, 21, 24, 26][k % 8] + (12 if k > 7 else 0))), .1, np.sin(k) * .7, .6)
    for r in range(rounds):
        first, up = fanfare + r * 24, 2 if r > 1 else 0
        for i, bar in enumerate(BARS):
            for j, chord in enumerate(bar):
                t = (first + i * 3 + j) * beat
                if j == 0:
                    tape.put(t, pluck(hertz(chord[0] - 12 + up)), .5, 0, .1)
                    tape.put(t, tone(68, .22, [(1, 1, .07)]), .4, 0, .1)
                else:
                    for n in chord[1:]:
                        tape.put(t, pluck(hertz(n + up)), .13, -.35, .25)
                    tape.put(t, noise(.12, .03, False), .06 if r % 2 else .035, .3, .5)  # claps
                for h in (0, .5):
                    tape.put(t + h * beat, noise(.05, .012, True), .03, .5, .1)
        at = first - 1
        for k, (note, beats) in enumerate(TUNE):
            t = at * beat
            tape.put(t, bell(hertz(note + 12 + up)), .42, .15, .3)
            if r % 2:
                tape.put(t, horn(hertz(note + up), beats * beat * .92), .12, .3, .35)
                if BELOW[k] is not None:
                    tape.put(t, horn(hertz(BELOW[k] + up), beats * beat * .92), .08, -.3, .35)
            else:
                tape.put(t, pluck(hertz(note + up)), .2, 0, .3)
            at += beats
    tape.save(path, .82)


if __name__ == "__main__":
    out = Path(sys.argv[1])
    quiet(out / "birthday.m4a")
    merry(out / "party.m4a")
