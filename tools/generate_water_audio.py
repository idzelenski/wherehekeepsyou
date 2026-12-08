#!/usr/bin/env python3
"""Generate small, deterministic positional water sounds for the prison fixtures."""
from __future__ import annotations

import argparse
import math
import random
import wave
from array import array
from pathlib import Path

RATE = 22050


def write_wav(path: Path, samples: array, loop: bool = False) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as stream:
        stream.setnchannels(1)
        stream.setsampwidth(2)
        stream.setframerate(RATE)
        stream.writeframes(samples.tobytes())


def clamp_sample(value: float) -> int:
    return max(-32768, min(32767, int(value)))


def make_sink_flow() -> array:
    rng = random.Random(2701)
    duration = 3.2
    count = int(RATE * duration)
    output = array("h")
    low = 0.0
    low2 = 0.0
    for i in range(count):
        t = i / RATE
        noise = rng.uniform(-1.0, 1.0)
        low += (noise - low) * 0.075
        low2 += (low - low2) * 0.24
        splash = (rng.uniform(-1.0, 1.0) if rng.random() < 0.055 else 0.0)
        ripple = 0.20 * math.sin(2.0 * math.pi * 43.0 * t) + 0.12 * math.sin(2.0 * math.pi * 71.0 * t)
        value = (0.50 * noise + 1.3 * low2 + 0.18 * splash + ripple) * 0.31
        # A very short crossfade-safe envelope avoids a click at the loop boundary.
        edge = min(1.0, t / 0.045, (duration - t) / 0.045)
        output.append(clamp_sample(value * max(0.0, edge) * 32767.0))
    return output


def make_toilet_flush() -> array:
    rng = random.Random(2702)
    duration = 2.45
    count = int(RATE * duration)
    output = array("h")
    low = 0.0
    for i in range(count):
        t = i / RATE
        progress = t / duration
        noise = rng.uniform(-1.0, 1.0)
        low += (noise - low) * (0.035 + 0.10 * progress)
        rush = math.sin(math.pi * min(1.0, progress)) ** 0.55
        gurgle = math.sin(2.0 * math.pi * (36.0 + 24.0 * progress) * t)
        bubbles = rng.uniform(-1.0, 1.0) if rng.random() < (0.04 + 0.05 * progress) else 0.0
        value = (0.55 * noise + 1.45 * low + 0.33 * gurgle + 0.22 * bubbles) * rush * 0.30
        edge = min(1.0, t / 0.025, (duration - t) / 0.18)
        output.append(clamp_sample(value * max(0.0, edge) * 32767.0))
    return output


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=Path("assets/sounds"))
    args = parser.parse_args()
    write_wav(args.output / "dirty_water_flow.wav", make_sink_flow())
    write_wav(args.output / "toilet_flush.wav", make_toilet_flush())
    print("Generated dirty_water_flow.wav and toilet_flush.wav")


if __name__ == "__main__":
    main()
