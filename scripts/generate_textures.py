#!/usr/bin/env python3
"""Regenerate the addon's original glow and particle textures."""

from __future__ import annotations

import math
import struct
from collections.abc import Callable
from pathlib import Path

MEDIA = Path(__file__).resolve().parents[1] / "Media"
Point = tuple[float, float]
GLOW_GRID, GLOW_SIZE, GLOW_FRAME_COUNT = 8, 128, 16
GLOW_MOTION = (
    (0.024, 0.10, 0.00),
    (0.054, 0.18, 0.00),
    (0.098, 0.29, 0.01),
    (0.145, 0.41, 0.035),
)

BOLT_COLUMNS, BOLT_ROWS, BOLT_SIZE = 4, 2, 64
BOLTS: tuple[tuple[Point, ...], ...] = (
    ((0.51, 0.10), (0.04, 0.31), (0.18, 0.57), (-0.59, 0.90)),
    ((-0.52, 0.10), (0.25, 0.36), (-0.15, 0.55), (0.37, 0.71), (0.63, 0.88)),
    ((-0.62, 0.13), (-0.33, 0.37), (-0.42, 0.57), (0.31, 0.67), (0.56, 0.89)),
    ((0.56, 0.12), (0.18, 0.26), (0.46, 0.47), (-0.16, 0.58), (-0.51, 0.88)),
    ((0.36, 0.09), (0.09, 0.44), (-0.51, 0.55), (-0.32, 0.91)),
    ((-0.46, 0.13), (-0.05, 0.28), (-0.28, 0.49), (0.53, 0.68), (0.43, 0.88)),
    ((0.44, 0.10), (-0.20, 0.37), (0.12, 0.55), (-0.09, 0.73), (-0.62, 0.91)),
    ((-0.54, 0.12), (0.12, 0.25), (0.03, 0.51), (0.48, 0.57), (0.38, 0.88)),
)


def smoothstep(start: float, end: float, value: float) -> float:
    t = min(1.0, max(0.0, (value - start) / (end - start)))
    return t * t * (3.0 - 2.0 * t)


def glow_alpha(x: float, y: float, phase: float, tier: int) -> float:
    """A feathered plume with a traveling crest and varying density."""
    feather = max(0.0, 1.0 - x * x)
    plume = 0.74 * feather ** (2.8 - y) + 0.26 * feather**1.5
    wave_height, contrast, turbulence = GLOW_MOTION[tier]
    wave = wave_height * (math.sin(phase + x * 5.2) + 0.33 * math.sin(2.0 * phase - x * 8.1))
    wave += turbulence * math.sin(3.0 * phase + x * 13.0)
    crest = y - wave * smoothstep(0.19, 0.72, y)
    lift = smoothstep(0.0, 0.23, crest) * (1.0 - smoothstep(0.16, 1.0, crest))
    bands = contrast * (math.sin(phase + x * 5.4 + y * 3.5) + 0.37 * math.sin(2.0 * phase - x * 8.2 + y * 7.0))
    density = 1.0 + bands * smoothstep(0.15, 0.50, y)
    edge = 1.0 - smoothstep(0.91, 1.0, y)
    return min(1.0, plume * lift * density * edge * (1.0 + 0.11 * tier))


def glow_atlas_alpha(column: int, row: int) -> float:
    tile_row, y = divmod(row, GLOW_SIZE)
    tile_column, x = divmod(column, GLOW_SIZE)
    # TGA rows start at the bottom. Animation frames start at the top left.
    frame = (GLOW_GRID - tile_row - 1) * GLOW_GRID + tile_column
    tier, step = divmod(frame, GLOW_FRAME_COUNT)
    phase = math.tau * step / GLOW_FRAME_COUNT
    return glow_alpha(2.0 * x / (GLOW_SIZE - 1) - 1.0, y / (GLOW_SIZE - 1), phase, tier)


def ember_alpha(x: float, y: float) -> float:
    """A bright, compact bubble with a short falloff."""
    radius = math.hypot(x, 2.0 * y - 1.0)
    core = 0.91 * (1.0 - smoothstep(0.07, 0.34, radius))
    halo = 0.09 * math.exp(-13.0 * radius**2)
    return (core + halo) * (1.0 - smoothstep(0.70, 1.0, radius))


def star_alpha(x: float, y: float) -> float:
    """A four-point glint with short side arms and a soft blue-tintable halo."""
    y = 2.0 * y - 1.0
    radius = math.hypot(x, y)
    horizontal = (1.0 - smoothstep(0.0, 0.59, abs(x))) ** 1.6 * math.exp(-100.0 * y**2)
    vertical = (1.0 - smoothstep(0.0, 0.87, abs(y))) ** 1.45 * math.exp(-106.0 * x**2)
    core = 0.42 * math.exp(-33.0 * radius**2)
    halo = 0.16 * math.exp(-6.0 * radius**2)
    return min(1.0, max(horizontal, vertical) * 0.70 + core + halo) * (1.0 - smoothstep(0.68, 1.0, radius))


def distance_to_path(x: float, y: float, points: tuple[Point, ...]) -> float:
    closest = math.inf
    for start, end in zip(points, points[1:]):
        dx, dy = (end[0] - start[0]) * 0.34, end[1] - start[1]
        px, py = (x - start[0]) * 0.34, y - start[1]
        t = max(0.0, min(1.0, (px * dx + py * dy) / (dx * dx + dy * dy)))
        closest = min(closest, math.hypot(px - t * dx, py - t * dy))
    return closest


def lightning_atlas_alpha(column: int, row: int) -> float:
    tile_row, y = divmod(row, BOLT_SIZE)
    tile_column, x = divmod(column, BOLT_SIZE)
    index = (BOLT_ROWS - 1 - tile_row) * BOLT_COLUMNS + tile_column
    x = 2.0 * x / (BOLT_SIZE - 1) - 1.0
    y = y / (BOLT_SIZE - 1)
    distance = distance_to_path(x, y, BOLTS[index])
    core = 0.93 * math.exp(-(distance / 0.015) ** 2)
    halo = 0.27 * math.exp(-(distance / 0.041) ** 2) + 0.09 * math.exp(-(distance / 0.073) ** 2)
    edge = smoothstep(0.0, 0.08, y) * (1.0 - smoothstep(0.91, 1.0, y))
    edge *= 1.0 - smoothstep(0.74, 1.0, abs(x))
    return min(1.0, core + halo) * edge


def wave_alpha(x: float, y: float) -> float:
    """A rounded crest with a bright leading rim and a soft trailing band."""
    crest = 0.10 + 0.72 * math.sqrt(max(0.0, 1.0 - (x * 0.98) ** 2))
    rim = 0.89 * math.exp(-((y - crest) / 0.026) ** 2)
    trail = 0.30 * math.exp(-((y - crest + 0.046) / 0.073) ** 2)
    bloom = 0.13 * math.exp(-((y - crest + 0.040) / 0.125) ** 2)
    edge = (1.0 - smoothstep(0.68, 1.0, abs(x))) * smoothstep(0.0, 0.075, y)
    edge *= 1.0 - smoothstep(0.88, 1.0, y)
    return min(1.0, rim + trail + bloom) * edge


def meter_alpha(x: float, y: float) -> float:
    """Feather the native bar across its width and at both ends."""
    cross = 2.0 * y - 1.0
    plume = max(0.0, 1.0 - cross * cross) ** 2.3
    ends = 1.0 - smoothstep(0.73, 1.0, abs(x))
    return plume * ends


def write_tga(name: str, width: int, height: int, alpha: Callable[[int, int], float]) -> None:
    # Uncompressed 32-bit TGA with eight alpha bits and bottom-left origin.
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 8)
    pixels = bytearray()
    for row in range(height):
        for column in range(width):
            opacity = alpha(column, row)
            pixels.extend((255, 255, 255, round(255.0 * opacity)))
    (MEDIA / name).write_bytes(header + pixels)


def write_texture(name: str, width: int, height: int, alpha: Callable[[float, float], float]) -> None:
    write_tga(name, width, height, lambda x, y: alpha(2.0 * x / (width - 1) - 1.0, y / (height - 1)))


if __name__ == "__main__":
    MEDIA.mkdir(exist_ok=True)
    write_tga("Glow.tga", GLOW_GRID * GLOW_SIZE, GLOW_GRID * GLOW_SIZE, glow_atlas_alpha)
    write_texture("Ember.tga", 32, 32, ember_alpha)
    write_texture("Star.tga", 64, 64, star_alpha)
    write_tga("Lightning.tga", BOLT_COLUMNS * BOLT_SIZE, BOLT_ROWS * BOLT_SIZE, lightning_atlas_alpha)
    write_texture("Wave.tga", 128, 128, wave_alpha)
    write_texture("Meter.tga", 128, 64, meter_alpha)
