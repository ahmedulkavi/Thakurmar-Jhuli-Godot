"""Render the two original kingdom scores to Ogg Vorbis (NumPy and FFmpeg)."""

from functools import lru_cache
from pathlib import Path
import subprocess

import numpy as np


RATE = 44100
ASSETS = Path(__file__).resolve().parents[1] / "assets"


def time(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def pitch(note):
    return 440.0 * 2 ** ((note - 69) / 12)


def smooth_attack(t, seconds):
    return np.sin(np.pi / 2 * np.clip(t / seconds, 0, 1)) ** 2


def phase(note, bend):
    return np.cumsum(2 * np.pi * pitch(note) * np.exp2(bend / 12) / RATE)


@lru_cache(maxsize=128)
def sitar(note, seconds, bend_from=0.0):
    t = time(seconds + 0.32)
    bend = bend_from * np.exp(-t / 0.095) + 0.11 * np.sin(2 * np.pi * 4.8 * t)
    p = phase(note, bend)
    tone = np.zeros_like(t)
    # The curved bridge produces a buzzy attack whose upper partials decay first.
    for harmonic in range(1, 15):
        brightness = 0.92 + 0.48 * np.exp(-((harmonic * pitch(note) - 1050) / 740) ** 2)
        decay = np.exp(-0.35 * harmonic * t)
        tone += brightness / harmonic ** 0.95 * np.sin(harmonic * p - 0.65) * decay
    tone *= np.exp(-t * 2.2)
    resonance = 0.11 * np.sin(p * 2.003) + 0.065 * np.sin(p * 3.996 + 0.8)
    tone += resonance * smooth_attack(t, 0.095) * np.exp(-t * 1.55)
    return tone * smooth_attack(t, 0.011) * smooth_attack(t[-1] - t, 0.27)


@lru_cache(maxsize=128)
def bowed(note, seconds, bend_from, dark=False):
    t = time(seconds + 0.19)
    vibrato = 0.13 * smooth_attack(t, 0.2) * np.sin(2 * np.pi * 5.3 * t)
    bend = bend_from * np.exp(-t / 0.12) + vibrato
    p = phase(note, bend)
    tone = np.sin(p) + 0.43 * np.sin(2 * p) + 0.20 * np.sin(3 * p) + 0.09 * np.sin(4 * p)
    if dark:
        tone = np.sin(p) + 0.19 * np.sin(2 * p + 0.2) + 0.07 * np.sin(3 * p)
    return tone * smooth_attack(t, 0.22 if dark else 0.07) * smooth_attack(t[-1] - t, 0.22)


@lru_cache(maxsize=8)
def tabla(stroke, tonic):
    t = time(0.48)
    if stroke == "ge":
        f = 2 * np.pi * (53 * t + 2.6 * (1 - np.exp(-t * 22)))
        tone = (np.sin(f) + .24 * np.sin(2 * f)) * np.exp(-t * 10)
    else:
        f = 2 * np.pi * pitch(tonic) * t
        tone = (np.sin(f) + .53 * np.sin(f * 1.993)) * np.exp(-t * (9 if stroke == "na" else 19))
        tone += .26 * np.sin(f * 2.43) * np.exp(-t * 37)
    seed = {"ge": 13, "na": 17, "ti": 29}[stroke]
    noise = np.random.default_rng(seed).standard_normal(len(t))
    tone += np.convolve(noise, [0.25, 0.5, 0.25], mode="same") * 0.16 * np.exp(-t * 90)
    return tone * smooth_attack(t, 0.005) * smooth_attack(t[-1] - t, 0.07)


class Score:
    def __init__(self, bpm, bars):
        self.beat = 60 / bpm
        self.bars = bars
        self.mix = np.zeros((round(bars * 4 * self.beat * RATE), 2), dtype=np.float32)

    def add(self, samples, beat, gain, pan=0):
        start = round(beat * self.beat * RATE) % len(self.mix)
        stereo = samples[:, None] * gain * np.sqrt((1 + np.array([-pan, pan])) / 2)
        first = min(len(samples), len(self.mix) - start)
        self.mix[start:start + first] += stereo[:first]
        self.mix[:len(samples) - first] += stereo[first:]

    def drums(self, start, pattern, tonic, strength):
        for beat, stroke, accent in pattern:
            pan = -0.10 if stroke == "ge" else 0.24
            self.add(tabla(stroke, tonic), start + beat, strength * accent, pan)

    def export(self, name, reflections, peak):
        dry = self.mix.copy()
        for seconds, gain in reflections:
            delay = round(seconds * RATE)
            self.mix[:, 0] += np.roll(dry[:, 1], delay) * gain
            self.mix[:, 1] += np.roll(dry[:, 0], delay + 179) * gain
        # Round off the largest transients so the groove can sit higher in the mix.
        mixed = np.tanh(self.mix * (0.8 / np.max(np.abs(self.mix))))
        pcm = (mixed * (peak * 32767 / np.max(np.abs(mixed)))).astype("<i2")
        subprocess.run(
            ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-f", "s16le",
             "-ar", str(RATE), "-ac", "2", "-i", "pipe:0", "-c:a", "libvorbis",
             "-q:a", "6", str(ASSETS / f"{name}.ogg")],
            input=pcm.tobytes(), check=True,
        )


def underwater():
    score = Score(98, 24)
    transpose = -2
    tabla_tonic = 50 + transpose
    # The surface motif returns after an octave-high answer in the middle section.
    phrases = [
        [(0, 62, .74, -2), (.75, 65, .48, 0), (1.5, 67, .38, 0), (2, 69, 1.4, -2)],
        [(0, 72, .7, -1), (.75, 69, .55, 0), (1.5, 67, .42, 1), (2, 65, 1.3, 1)],
        [(0, 67, .52, -2), (.5, 69, .55, 0), (1.25, 72, .62, 0), (2, 74, 1.4, -2)],
        [(0, 72, .57, 0), (.75, 69, .52, 0), (1.5, 65, .45, 1), (2, 62, 1.5, 2)],
        [(0, 74, .68, -2), (.75, 76, .49, 0), (1.5, 77, .4, 0), (2, 81, 1.35, -2)],
        [(0, 79, .76, 2), (1, 77, .66, 0), (1.75, 76, .46, 1), (2.5, 74, 1.4, 2)],
        [(0, 76, .5, -2), (.5, 77, .6, 0), (1.25, 74, .52, 0), (2, 72, 1.4, 2)],
        [(0, 69, .74, -2), (1, 67, .58, 0), (1.75, 64, .45, 0), (2.5, 62, 1.3, 2)],
    ]
    progression = [
        (38, 50, 57), (36, 52, 55), (43, 53, 62), (38, 50, 57),
        (41, 53, 60), (36, 52, 55), (43, 53, 62), (33, 52, 57),
    ]
    groove = [(0, "ge", 1), (.5, "na", .5), (1.25, "ti", .45), (1.75, "na", .65),
              (2, "ge", .78), (2.5, "na", .72), (3.25, "ge", .53), (3.75, "ti", .58)]
    for bar in range(score.bars):
        start = bar * 4
        phrase_index = bar % 8 if 8 <= bar < 16 else bar % 4
        if bar in (7, 23):
            phrase_index = 7
        root, middle, high = progression[bar % 8]
        score.add(bowed(root + transpose, score.beat * 4.3, 0, True), start - .15, .20)
        score.add(bowed(high + transpose, score.beat * 4.3, 0, True), start - .15, .066, -.5)
        for beat, note in [(0.25, middle), (1, high), (2.25, middle + 12), (3.5, high)]:
            score.add(sitar(note + transpose, .58), start + beat, .075, .48)
        for beat, note, length, bend_from in phrases[phrase_index]:
            lead = sitar(note + transpose, length * score.beat, bend_from)
            score.add(lead, start + beat, .30, -.10)
        score.drums(start, groove, tabla_tonic, .24)
        if bar % 4 == 3:
            score.drums(start, [(3, "ti", .55), (3.5, "na", .72)], tabla_tonic, .19)
    score.export("underwater-music", [(.18, .13), (.36, .09), (.62, .07), (.96, .045)], .88)


@lru_cache(maxsize=128)
def strings(note, seconds, short=False):
    t = time(seconds + (.13 if short else .37))
    tone = np.zeros_like(t)
    fundamental = pitch(note)
    for detune, vibrato, offset in [(-.085, 4.8, .1), (.02, 5.4, .45), (.075, 5.9, -.42)]:
        bend = detune + .14 * np.sin(2 * np.pi * vibrato * t + offset) * smooth_attack(t, .31)
        p = phase(note, bend) + offset
        for partial in range(1, 13):
            frequency = partial * fundamental
            body = .57 + .55 * np.exp(-((frequency - 710) / 480) ** 2)
            body += .17 * np.exp(-((frequency - 1900) / 530) ** 2)
            tone += body * np.sin(partial * p) / (partial ** 1.27 * 3)
    if short:
        return tone * smooth_attack(t, .039) * np.exp(-4.9 * t) * smooth_attack(t[-1] - t, .11)
    swell = .79 + .21 * np.sin(np.pi * np.minimum(t / seconds, 1))
    return tone * swell * smooth_attack(t, .17) * smooth_attack(t[-1] - t, .30)


@lru_cache(maxsize=64)
def choir(note, seconds):
    t = time(seconds + .53)
    tone = np.zeros_like(t)
    fundamental = pitch(note)
    for detune, speed, offset in [(-.11, 4.2, .15), (.035, 4.8, .51), (.09, 5.3, -.31)]:
        p = phase(note, detune + .115 * np.sin(2 * np.pi * speed * t + offset)) + offset
        for partial in range(1, 16):
            frequency = partial * fundamental
            vowel = .14 + .67 * np.exp(-((frequency - 620) / 240) ** 2)
            vowel += .36 * np.exp(-((frequency - 1120) / 260) ** 2)
            tone += vowel * np.sin(partial * p) / (partial ** .73 * 3)
    return tone * smooth_attack(t, .41) * smooth_attack(t[-1] - t, .48)


@lru_cache(maxsize=16)
def war_drum(high, variation):
    t = time(.86 if not high else .49)
    rng = np.random.default_rng(711 + variation)
    f = (91 if high else 48) + rng.uniform(-4, 4)
    p = 2 * np.pi * (f * t + 2.7 * (1 - np.exp(-t * 21)))
    membrane = np.sin(p) + .29 * np.sin(1.64 * p) * np.exp(-7 * t)
    attack = np.convolve(rng.standard_normal(len(t)), [.18, .64, .18], mode="same")
    decay = 10 if high else 6
    tone = membrane * np.exp(-decay * t) + .27 * attack * np.exp(-50 * t)
    return tone * smooth_attack(t, .008) * smooth_attack(t[-1] - t, .15)


@lru_cache(maxsize=16)
def horn(note):
    t = time(1.65)
    swell = smooth_attack(t, .52)
    p = phase(note, -.16 * np.exp(-t * 18) + .042 * np.sin(2 * np.pi * 4.6 * t))
    tone = np.sin(p) + .37 * np.sin(2 * p) + .14 * np.sin(3 * p)
    tone += swell * (.18 * np.sin(4 * p) + .12 * np.sin(5 * p))
    return tone * swell * smooth_attack(t[-1] - t, .50)


def other_prince():
    score = Score(106, 24)
    # A sustained leap introduces the theme. Each answer falls back through D minor.
    lament = [
        [(0, 69, .87), (1, 74, 1.74), (3, 72, .77)],
        [(0, 70, 1.9), (2, 69, .87), (3, 65, .9)],
        [(0, 67, .87), (1, 70, .85), (2, 69, 1.72)],
        [(0, 65, .93), (1, 64, 1.45), (3, 61, .82)],
        [(0, 69, .85), (1, 77, 1.74), (3, 76, .80)],
        [(0, 74, 1.65), (1.75, 72, .57), (2.5, 69, 1.23)],
        [(0, 70, .8), (1, 74, .83), (2, 77, 1.7)],
        [(0, 76, 1.4), (1.5, 74, .88), (2.5, 73, 1.32)],
    ]
    climax = [
        [(0, 74, 2.4), (2.5, 77, .51), (3.25, 81, .6)],
        [(0, 82, 1.82), (2, 81, .91), (3, 77, .91)],
        [(0, 79, 1.44), (1.5, 77, .73), (2.5, 74, 1.27)],
        [(0, 76, 2.37), (2.5, 73, 1.25)],
    ]
    interlude = [
        [(0, 57, .80), (1, 62, 2.1)], [(0, 58, 2.1), (2.5, 57, 1.2)],
        [(0, 55, 1.1), (1.5, 58, 1.95)], [(0, 57, 2.3), (3, 61, .75)],
    ]
    harmony = [(38, 50, 53, 57), (34, 50, 53, 58), (31, 50, 55, 58), (33, 49, 52, 57),
               (38, 48, 53, 57), (36, 48, 52, 55), (34, 50, 53, 58), (33, 49, 52, 57)]
    groove = [(0, False, 1), (.75, True, .63), (1.5, False, .71), (2.5, False, .89),
              (3, True, .57), (3.5, True, .75)]
    spare_groove = [(0, False, .66), (2.5, False, .48)]

    for bar in range(score.bars):
        start = bar * 4
        full = 8 <= bar < 16 or bar >= 20
        sparse = 16 <= bar < 20
        harmony_index = bar % 4 if bar >= 20 else bar % 8
        root, lower, middle, upper = harmony[harmony_index]
        score.add(strings(root, 4.1 * score.beat), start - .10, .24)
        for note, pan, gain in [(lower, -.56, .12), (middle, .49, .10), (upper, .25, .083)]:
            score.add(strings(note, 4.16 * score.beat), start - .14, gain, pan)
            if full:
                score.add(choir(note + 12, 3.95 * score.beat), start + .04, gain * .90, -pan)
        if full:
            score.add(horn(root + 12), start + .08, .10, -.39)
            score.add(horn(upper), start + .13, .067, .40)

        if sparse:
            phrases = interlude[bar - 16]
        elif 8 <= bar < 12 or bar >= 20:
            phrases = climax[bar % 4]
        else:
            phrases = lament[bar % 8]
        for beat, note, length in phrases:
            duration = length * score.beat
            score.add(strings(note, duration), start + beat, .30 if full else .26, -.20)
            if full:
                score.add(strings(note - 12, duration), start + beat + .04, .16, .28)

        pattern = [(0, lower), (1.5, middle), (2.5, upper)] if sparse else [
            (0, lower), (.5, upper), (1, middle), (1.5, lower),
            (2, upper), (2.5, middle), (3, lower), (3.5, upper),
        ]
        for beat, note in pattern:
            accent = 1.0 if beat in (0, 1.5, 2.5) else .60
            score.add(strings(note, .25, True), start + beat, .16 * accent, .42)
        for index, (beat, high, accent) in enumerate(spare_groove if sparse else groove):
            strength = .44 if full else .31
            score.add(war_drum(high, (bar + index) % 4), start + beat, strength * accent, .26 if high else -.07)
        if bar % 4 == 3:
            for beat, gain, pan in [(3.25, .16, -.35), (3.5, .19, .33), (3.75, .24, -.25)]:
                score.add(war_drum(True, 4), start + beat, gain, pan)

    score.export("other-prince-music", [(.073, .11), (.157, .13), (.29, .085), (.51, .06), (.83, .042)], .87)


if __name__ == "__main__":
    underwater()
    other_prince()
