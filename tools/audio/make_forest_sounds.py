# SPDX-FileCopyrightText: 2026 Lone Asset contributors
# SPDX-License-Identifier: MIT
"""Makes the forest's sounds from filtered noise: rustling plants, a trunk that breaks and a tree that lands.
Replace a file by a recording if a better one turns up, and keep its name.

  python tools/audio/make_forest_sounds.py        (from the repository root; needs numpy)
"""
import wave
from pathlib import Path

import numpy as np

SR = 32000
OUT = Path("content/audio/sfx")


def band(x: np.ndarray, low: float, high: float) -> np.ndarray:
    spectrum = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    # Soft edges: hard ones ring.
    gain = 1.0 / np.sqrt(1.0 + (low / np.maximum(f, 1.0)) ** 4) / np.sqrt(1.0 + (f / high) ** 4)
    return np.fft.irfft(spectrum * gain, len(x))


def grains(rng: np.random.Generator, seconds: float, count: int, envelope, low: float, high: float) -> np.ndarray:
    """Many tiny scrapes, as leaves and twigs make them; `envelope(t)` from 0 to 1 says how dense and loud."""
    n = int(seconds * SR)
    out = np.zeros(n)
    for start in rng.uniform(0.0, seconds * 0.95, count):
        length = int(rng.uniform(0.004, 0.03) * SR)
        i = int(start * SR)
        piece = rng.standard_normal(length) * np.exp(-np.linspace(0.0, 5.0, length))
        piece *= envelope(start / seconds) * rng.uniform(0.2, 1.0) ** 2
        end = min(i + length, n)
        out[i:end] += piece[: end - i]
    return band(out, low, high)


def crack(rng: np.random.Generator, seconds: float, body_hz: float) -> np.ndarray:
    t = np.arange(int(seconds * SR)) / SR
    snap = band(rng.standard_normal(len(t)), 900, 7000) * np.exp(-t / 0.012)
    wood = sum(np.sin(2 * np.pi * body_hz * k * t) * np.exp(-t / (0.05 / k)) / k for k in (1.0, 2.3, 3.7))
    return 1.4 * snap / np.abs(snap).max() + 0.5 * wood


def add(out: np.ndarray, piece: np.ndarray, at: float, gain: float) -> None:
    i = int(at * SR)
    end = min(i + len(piece), len(out))
    out[i:end] += piece[: end - i] * gain


def save(name: str, x: np.ndarray, peak: float) -> None:
    fade = min(len(x) // 8, 1600)
    x[-fade:] *= np.linspace(1.0, 0.0, fade)
    muffled = np.fft.rfft(x)
    muffled[np.fft.rfftfreq(len(x), 1.0 / SR) > 900] = 0.0
    for suffix, data in (("", x), ("_muffled", np.fft.irfft(muffled, len(x)))):
        data = data * peak / np.abs(data).max()
        with wave.open(str(OUT / f"{name}{suffix}.wav"), "wb") as wav:
            wav.setnchannels(1)
            wav.setsampwidth(2)
            wav.setframerate(SR)
            wav.writeframes((data * 32767).astype(np.int16).tobytes())


def main() -> None:
    rng = np.random.default_rng(20261231)
    for i in range(1, 5):
        length = rng.uniform(0.38, 0.6)
        swish = lambda t: np.sin(np.pi * min(t * 1.25, 1.0) ** 0.6) ** 1.5 + 0.05
        leaves = grains(rng, length, 260, swish, 1400, 7500)
        leaves += 0.35 * grains(rng, length, 60, swish, 500, 2500)
        save(f"rustle_{i}", leaves, 0.6)
    for i in range(1, 3):
        out = np.zeros(int(1.3 * SR))
        add(out, crack(rng, 0.4, rng.uniform(170, 210)), 0.0, 1.0)
        for at in np.sort(rng.uniform(0.08, 1.05, 12)):
            add(out, crack(rng, 0.12, rng.uniform(260, 520)), at, rng.uniform(0.08, 0.35))
        save(f"tree_crack_{i}", out, 0.85)
    for i in range(1, 3):
        seconds = 1.7
        t = np.arange(int(seconds * SR)) / SR
        brush = grains(rng, seconds, 1100, lambda x: np.exp(-((x - 0.12) / 0.16) ** 2) + 0.12 * (1 - x), 700, 6000)
        out = 0.8 * brush / np.abs(brush).max()
        thud = np.sin(2 * np.pi * (62 * t + 1.2 * (1 - np.exp(-t / 0.03)))) * np.exp(-t / 0.13)
        add(out, thud + 0.6 * band(rng.standard_normal(len(t)), 60, 400) * np.exp(-t / 0.09), 0.16, 1.0)
        for at in rng.uniform(0.18, 0.7, 7):
            add(out, crack(rng, 0.1, rng.uniform(300, 600)), at, rng.uniform(0.05, 0.22))
        save(f"tree_fall_{i}", out, 0.85)


if __name__ == "__main__":
    main()
