#!/usr/bin/env python3
"""Regenerate the addon's original glow and particle textures."""

from __future__ import annotations

import math
import random
import struct
from collections.abc import Callable
from functools import lru_cache
from pathlib import Path

MEDIA = Path(__file__).resolve().parents[1] / "Media"
Point = tuple[float, float]
GLOW_GRID, GLOW_SIZE = 16, 64
GLOW_FRAMES = (80, 80, 96, 256)
GLOW_BASE = 0.27
# Bend, stretch, and internal flicker increase as the flame gains energy.
GLOW_AMPLITUDES = ((0.055, 0.040, 0.04), (0.105, 0.06, 0.07), (0.20, 0.09, 0.13), (0.30, 0.12, 0.20))

BOLT_COLUMNS, BOLT_ROWS, BOLT_SIZE = 4, 4, 64
# The first eight sparks lean left. The last eight are drawn with the opposite lean.
BOLTS: tuple[tuple[Point, ...], ...] = (
    ((0.32, 0.16), (0.43, 0.31), (-0.16, 0.40), (0.02, 0.57), (-0.46, 0.82)),
    ((0.36, 0.12), (0.16, 0.29), (0.29, 0.43), (-0.37, 0.49), (-0.32, 0.67), (-0.48, 0.85)),
    ((0.44, 0.18), (0.07, 0.28), (0.34, 0.53), (-0.47, 0.71), (-0.37, 0.83)),
    ((0.42, 0.13), (-0.08, 0.30), (0.23, 0.42), (0.18, 0.55), (-0.40, 0.65), (-0.46, 0.86)),
    ((0.56, 0.17), (0.24, 0.34), (0.32, 0.50), (-0.19, 0.52), (-0.60, 0.81)),
    ((0.48, 0.14), (0.24, 0.24), (0.38, 0.40), (-0.34, 0.61), (-0.26, 0.71), (-0.57, 0.85)),
    ((0.53, 0.12), (0.57, 0.32), (0.00, 0.38), (0.02, 0.55), (-0.47, 0.57), (-0.57, 0.84)),
    ((0.55, 0.16), (0.10, 0.32), (0.24, 0.51), (-0.12, 0.61), (-0.48, 0.63), (-0.60, 0.83)),
    ((-0.36, 0.14), (-0.21, 0.38), (0.19, 0.42), (0.02, 0.66), (0.39, 0.82)),
    ((-0.42, 0.16), (-0.49, 0.28), (-0.09, 0.37), (-0.16, 0.51), (0.33, 0.61), (0.46, 0.87)),
    ((-0.41, 0.12), (-0.03, 0.28), (-0.37, 0.37), (0.38, 0.59), (0.45, 0.85)),
    ((-0.46, 0.17), (-0.13, 0.27), (-0.23, 0.41), (0.18, 0.47), (0.06, 0.69), (0.45, 0.83)),
    ((-0.53, 0.15), (-0.36, 0.31), (0.11, 0.34), (-0.05, 0.56), (0.38, 0.65), (0.48, 0.83)),
    ((-0.54, 0.12), (-0.58, 0.29), (0.06, 0.40), (0.03, 0.65), (0.61, 0.86)),
    ((-0.59, 0.17), (-0.16, 0.23), (-0.24, 0.42), (0.29, 0.49), (0.21, 0.65), (0.55, 0.83)),
    ((-0.55, 0.13), (-0.38, 0.41), (0.20, 0.47), (0.12, 0.60), (0.57, 0.69), (0.52, 0.87)),
)


def smoothstep(start: float, end: float, value: float) -> float:
    t = min(1.0, max(0.0, (value - start) / (end - start)))
    return t * t * (3.0 - 2.0 * t)


def noise_track(rng: random.Random, keys: int, frames: int) -> tuple[float, ...]:
    """Smooth, periodic noise with a different time offset for each track."""
    samples = [rng.uniform(-1.0, 1.0) for _ in range(keys)]
    offset = rng.uniform(0, keys)
    output = []
    for step in range(frames):
        time = offset + step * keys / frames
        index = math.floor(time)
        t = smoothstep(0.0, 1.0, time - index)
        output.append(samples[index % keys] * (1 - t) + samples[(index + 1) % keys] * t)
    return tuple(output)


def glow_motion(tier: int) -> tuple[tuple[float, ...], tuple[float, ...]]:
    rng = random.Random(84021 + tier)
    frames = GLOW_FRAMES[tier]
    return noise_track(rng, frames // 7, frames), noise_track(rng, frames // 10, frames)


GLOW_MOTION = tuple(glow_motion(tier) for tier in range(4))


def sample_track(track: tuple[float, ...], position: float) -> float:
    index = math.floor(position)
    blend = position - index
    return track[index % len(track)] * (1.0 - blend) + track[(index + 1) % len(track)] * blend


@lru_cache(maxsize=None)
def flame_profile(tier: int, step: int, row: int) -> tuple[float, float, float, float, float]:
    y = row / (GLOW_SIZE - 1)
    height = max(0.0, (y - GLOW_BASE) / (1.0 - GLOW_BASE))
    foot = smoothstep(0.0, GLOW_BASE, y)
    bends, stretches = GLOW_MOTION[tier]
    bend, stretch, flicker = GLOW_AMPLITUDES[tier]
    upper = smoothstep(0.18, 0.88, height)
    # Each cross-section follows the same curve with a delay, so a bend travels up the flame.
    axis = bend * upper * (sample_track(bends, step - height * 9.0) + 0.20 * bends[step])
    stretched = height / (1.0 + stretch * upper * stretches[step])
    taper = (0.40 + 0.60 * foot) * (0.115 + 0.885 * (1.0 - smoothstep(0.03, 0.93, stretched)) ** 1.30)
    fade = (1.0 - smoothstep(0.27, 0.99, stretched)) * (1.0 - smoothstep(0.76, 0.96, height))
    strength = foot * fade * (1.0 + 0.11 * tier)
    phase = math.tau * (step - height * 13.0) / GLOW_FRAMES[tier]
    flow = 0.62 * math.sin((GLOW_FRAMES[tier] // 8) * phase) + 0.38 * math.sin((GLOW_FRAMES[tier] // 13) * phase + 1.7)
    heat = 0.86 + flicker * flow * smoothstep(0.22, 0.60, height)
    return axis, taper, strength, heat, smoothstep(0.22, 0.56, height)


def glow_alpha(x: float, axis: float, taper: float, strength: float, heat: float, upper: float) -> float:
    """A single tapered cross-section whose tip can curl while its base stays steady."""
    if strength == 0.0:
        return 0.0
    distance = abs(x - axis) / taper
    feather = max(0.0, 1.0 - distance * distance) ** 1.65
    return min(1.0, strength * feather * (heat + 0.13 * upper * feather))


def glow_body_alpha(x: float, y: float) -> float:
    """Static tinted base behind the animated light, including the rounded foot."""
    height = max(0.0, (y - GLOW_BASE) / (1.0 - GLOW_BASE))
    foot = smoothstep(0.0, GLOW_BASE, y)
    taper = (0.40 + 0.60 * foot) * (1.0 - 0.55 * smoothstep(0.10, 0.71, height))
    feather = max(0.0, 1.0 - (x / taper) ** 2) ** 1.72
    return foot * feather * (1.0 - smoothstep(0.10, 0.62, height))


def glow_atlas_alpha(column: int, row: int, poses: tuple[tuple[int, int], ...]) -> float:
    tile_row, y = divmod(row, GLOW_SIZE)
    tile_column, x = divmod(column, GLOW_SIZE)
    # TGA rows start at the bottom. Animation frames start at the top left.
    frame = (GLOW_GRID - tile_row - 1) * GLOW_GRID + tile_column
    tier, step = poses[frame]
    return glow_alpha(2.0 * x / (GLOW_SIZE - 1) - 1.0, *flame_profile(tier, step, y))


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
    points = BOLTS[index]
    distance = distance_to_path(x, y, points)
    core = 0.97 * math.exp(-(distance / 0.019) ** 2)
    halo = 0.32 * math.exp(-(distance / 0.041) ** 2)
    branch = 0.0
    if index in (1, 3, 5, 7, 8, 10, 11, 14):
        fork = points[2]
        side = 1 if index < 8 else -1
        tip = (fork[0] + 0.33 * side, fork[1] + 0.20)
        branch_distance = distance_to_path(x, y, (fork, (fork[0] + 0.20 * side, fork[1] + 0.055), tip))
        branch = 0.48 * math.exp(-(branch_distance / 0.019) ** 2) * (1.0 - smoothstep(fork[1], tip[1], y))
    edge = smoothstep(0.0, 0.26, y) * (1.0 - smoothstep(0.68, 0.95, y))
    edge *= 1.0 - smoothstep(0.80, 1.0, abs(x))
    return min(1.0, max(core, branch) + halo) * edge


def wave_alpha(x: float, y: float) -> float:
    """A rounded crest with a bright leading rim and a soft trailing band."""
    crest = 0.10 + 0.72 * math.sqrt(max(0.0, 1.0 - (x * 0.98) ** 2))
    rim = 0.89 * math.exp(-((y - crest) / 0.026) ** 2)
    trail = 0.30 * math.exp(-((y - crest + 0.046) / 0.073) ** 2)
    bloom = 0.13 * math.exp(-((y - crest + 0.040) / 0.125) ** 2)
    edge = (1.0 - smoothstep(0.68, 1.0, abs(x))) * smoothstep(0.0, 0.075, y)
    edge *= 1.0 - smoothstep(0.88, 1.0, y)
    return min(1.0, rim + trail + bloom) * edge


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
    atlas_size = GLOW_GRID * GLOW_SIZE
    for name, tiers in (("Glow.tga", (0, 1, 2)), ("GlowHigh.tga", (3,))):
        poses = tuple((tier, step) for tier in tiers for step in range(GLOW_FRAMES[tier]))
        write_tga(name, atlas_size, atlas_size, lambda x, y: glow_atlas_alpha(x, y, poses))
    write_texture("GlowBody.tga", 128, 128, glow_body_alpha)
    write_texture("Ember.tga", 32, 32, ember_alpha)
    write_texture("Star.tga", 64, 64, star_alpha)
    write_tga("Lightning.tga", BOLT_COLUMNS * BOLT_SIZE, BOLT_ROWS * BOLT_SIZE, lightning_atlas_alpha)
    write_texture("Wave.tga", 128, 128, wave_alpha)
