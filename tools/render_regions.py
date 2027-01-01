"""Render the game's original four regional motifs as cyclic Vorbis tracks.
Optional authoring tool. Requires numpy and soundfile. No runtime dependencies.
"""
from pathlib import Path
import numpy as np
import soundfile as sf

SAMPLE_RATE = 24000
LENGTH = 32 * SAMPLE_RATE
OUTPUT = Path(__file__).resolve().parents[1] / "art/music"
# Each region keeps its original sixteen-note phrase and its characteristic decay.
THEMES = {
    "home": (2.8, [60, 64, 67, 69, 74, 71, 67, 64, 65, 69, 72, 76, 74, 71, 69, 67]),
    "pnw": (3.0, [67, 69, 71, 74, 76, 74, 71, 69, 67, 62, 64, 67, 69, 71, 74, 69]),
    "mexico": (3.8, [65, 69, 72, 74, 77, 74, 72, 69, 65, 62, 65, 69, 72, 69, 67, 60]),
    "snow": (2.2, [72, 76, 79, 81, 84, 81, 79, 76, 74, 79, 83, 86, 83, 79, 76, 74]),
}


def render(region, decay, melody):
    mix = np.zeros(LENGTH)

    def pluck(start, key, gain, damping, attack=.012):
        t = np.arange(4 * SAMPLE_RATE) / SAMPLE_RATE
        phase = 2 * np.pi * (440 * 2 ** ((key - 69) / 12)) * t
        tone = .72 * np.sin(phase) + .19 * np.sin(phase * 2.001) * np.exp(-3 * t)
        tone += .09 * np.sin(phase * (3.98 if region == "mexico" else 3.0)) * np.exp(-4 * t)
        env = np.minimum(t / attack, 1) * np.exp(-t * damping) * np.minimum((4 - t) * 6, 1)
        # Wrap the decay and room reflections so the transition is part of the score.
        idx = (round(start * SAMPLE_RATE) + np.arange(t.size)) % LENGTH
        mix[idx] += gain * env * tone

    for phrase in range(4):
        offset = phrase * 8
        for beat in range(16):
            if (phrase, beat) in {(1, 3), (1, 7), (2, 10), (2, 14), (3, 13), (3, 15)}:
                continue
            idx = beat
            if phrase == 1 and beat % 4 == 2:
                idx -= 1
            if phrase == 2 and beat % 4:
                idx = 15 - beat
            gain = (1, .72, .83, .58)[beat % 4] * (.9, .78, .86, .66)[phrase]
            pluck(offset + beat / 2, melody[idx], gain, decay)
        for bar in (0, 4):
            root = melody[bar * 2] - (24 if region == "snow" else 12)
            pluck(offset + bar, root, .39, 1.25, .045)
            pluck(offset + bar + 2, root + 7, .22, 1.7, .07)
            if phrase in (1, 2):
                pluck(offset + bar + 1.75, melody[bar * 2 + 2] + 12, .15, decay, .025)
    # A very low, periodic layer of filtered air under each region.
    rng = np.random.default_rng(melody[0])
    air = np.fft.rfft(rng.standard_normal(LENGTH))
    freq = np.fft.rfftfreq(LENGTH, 1 / SAMPLE_RATE)
    air = np.fft.irfft(air * np.exp(-((freq - 440) / 215) ** 2))
    mix += air * (.018 + .008 * np.sin(2 * np.pi * np.arange(LENGTH) * 5 / LENGTH))
    mix += np.roll(mix, 3971) * .078 + np.roll(mix, 6423) * .037
    sf.write(OUTPUT / f"{region}.ogg", .55 * mix / np.max(np.abs(mix)), SAMPLE_RATE,
             format="OGG", subtype="VORBIS", compression_level=.8)


if __name__ == "__main__":
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for name, params in THEMES.items():
        render(name, *params)
