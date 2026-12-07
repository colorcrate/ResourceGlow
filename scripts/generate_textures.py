#!/usr/bin/env python3
"""Regenerate the addon's original glow and ember textures."""

from __future__ import annotations

import math
import struct
from collections.abc import Callable
from pathlib import Path

MEDIA = Path(__file__).resolve().parents[1] / "Media"


def smoothstep(start: float, end: float, value: float) -> float:
    t = min(1.0, max(0.0, (value - start) / (end - start)))
    return t * t * (3.0 - 2.0 * t)


def glow_alpha(x: float, y: float) -> float:
    """x runs across the glow from -1 to 1. y rises from the source at 0."""
    feather = max(0.0, 1.0 - x * x)
    plume = 0.74 * feather ** (2.8 - y) + 0.26 * feather**1.5
    lift = smoothstep(0.0, 0.23, y) * (1.0 - smoothstep(0.16, 1.0, y))
    return plume * lift


def ember_alpha(x: float, y: float) -> float:
    """A soft point of light with a halo that trails below the core."""
    core_distance = math.hypot(x * 1.08, (2.0 * y - 1.15) * 1.20)
    halo_distance = math.hypot(x, 2.0 * y - 1.0)
    core = 0.78 * math.exp(-38.0 * core_distance**2)
    halo = 0.22 * math.exp(-7.0 * halo_distance**2)
    edge = (1.0 - smoothstep(0.62, 1.0, abs(x))) * smoothstep(0.0, 0.15, y)
    edge *= 1.0 - smoothstep(0.85, 1.0, y)
    return (core + halo) * edge


def write_texture(name: str, width: int, height: int, alpha: Callable[[float, float], float]) -> None:
    # Uncompressed 32-bit TGA with eight alpha bits and bottom-left origin.
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 8)
    pixels = bytearray()
    for row in range(height):
        for column in range(width):
            opacity = alpha(2.0 * column / (width - 1) - 1.0, row / (height - 1))
            pixels.extend((255, 255, 255, round(255.0 * opacity)))
    (MEDIA / name).write_bytes(header + pixels)


if __name__ == "__main__":
    MEDIA.mkdir(exist_ok=True)
    write_texture("Glow.tga", 128, 256, glow_alpha)
    write_texture("Ember.tga", 32, 32, ember_alpha)
