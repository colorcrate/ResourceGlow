#!/usr/bin/env python3
"""Regenerate the addon's original glow and particle textures."""

from __future__ import annotations

import math
import struct
from collections.abc import Callable
from functools import lru_cache
from pathlib import Path

MEDIA = Path(__file__).resolve().parents[1] / "Media"
Point = tuple[float, float]
GLOW_COLUMNS, GLOW_ROWS = 32, 16
GLOW_WIDTH, GLOW_HEIGHT = 64, 128
GLOW_FRAME_COUNT, GLOW_BODY_SAMPLES = 128, 16
GLOW_MOTION = (
    (0.024, 0.10, 0.00),
    (0.054, 0.18, 0.00),
    (0.098, 0.29, 0.01),
    (0.145, 0.41, 0.035),
)

BOLT_COLUMNS, BOLT_ROWS, BOLT_SIZE = 8, 4, 64
BOLT_ANGLES = (18, 29, 41, 53, 64, 71, 78, 82)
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


def glow_alpha(x: float, y: float, phases: tuple[float, float, float, float], tier: int) -> float:
    """A tapered plume with a soft lip below the pinned base and room above the crest."""
    flow, counterflow, turbulence_phase, bend = phases
    base = 0.27
    height = max(0.0, (y - base) / (1.0 - base))
    foot = smoothstep(0.0, base, y)
    taper = (0.40 + 0.60 * foot) * (1.0 - 0.59 * smoothstep(0.04, 0.93, height))
    lean = 0.095 * math.sin(bend - height * 3.5) * smoothstep(0.07, 0.72, height)
    distance = abs(x - lean) / taper
    plume = max(0.0, 1.0 - distance * distance) ** 1.65
    wave_height, contrast, turbulence = GLOW_MOTION[tier]
    wave = wave_height * (math.sin(flow + x * 5.2) + 0.33 * math.sin(counterflow - x * 8.1))
    wave += turbulence * math.sin(turbulence_phase + x * 13.0)
    crest = height - wave * smoothstep(0.12, 0.66, height)
    lift = foot * (1.0 - smoothstep(0.11, 0.94, crest))
    bands = contrast * (math.sin(flow + x * 5.4 + height * 3.5)
                        + 0.37 * math.sin(counterflow - x * 8.2 + height * 7.0))
    density = 0.84 + bands * smoothstep(0.08, 0.48, height)
    edge = 1.0 - smoothstep(0.59, 0.93, height)
    return min(1.0, plume * lift * density * edge * (1.0 + 0.11 * tier))


@lru_cache(maxsize=GLOW_FRAME_COUNT)
def glow_pose(step: int) -> tuple[float, float, float, float]:
    """Let the ripples and bend drift apart, then meet smoothly at the loop seam."""
    angle = math.tau * step / GLOW_FRAME_COUNT
    # Integer cycle counts close the loop. The slow offsets vary the pace without reversing it.
    return (
        8 * angle + 0.60 * math.sin(3 * angle + 0.3) + 0.23 * math.sin(5 * angle - 1.1),
        15 * angle + 0.55 * math.sin(2 * angle + 1.7) + 0.82,
        23 * angle + 0.35 * math.sin(4 * angle - 0.8) + 1.5,
        7 * angle + 0.52 * math.sin(2 * angle - 0.5),
    )


def glow_atlas_alpha(column: int, row: int) -> float:
    tile_row, y = divmod(row, GLOW_HEIGHT)
    tile_column, x = divmod(column, GLOW_WIDTH)
    # TGA rows start at the bottom. Animation frames start at the top left.
    frame = (GLOW_ROWS - tile_row - 1) * GLOW_COLUMNS + tile_column
    tier, step = divmod(frame, GLOW_FRAME_COUNT)
    return glow_alpha(2.0 * x / (GLOW_WIDTH - 1) - 1.0, y / (GLOW_HEIGHT - 1), glow_pose(step), tier)


GLOW_BODY_POSES = tuple((phase, 2 * phase, 3 * phase, phase) for phase in (
    math.tau * step / GLOW_BODY_SAMPLES for step in range(GLOW_BODY_SAMPLES)
))


def glow_body_alpha(x: float, y: float) -> float:
    """Average the original full-power poses and their reflections for a steady pigment layer."""
    return sum(
        glow_alpha(side, y, phases, 3)
        for side in (x, -x)
        for phases in GLOW_BODY_POSES
    ) / (2 * GLOW_BODY_SAMPLES)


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


@lru_cache(maxsize=None)
def bolt_pose(cell: int) -> tuple[int, float, float, float, float]:
    primary = cell % len(BOLTS)
    bank, angle_index = divmod(primary, len(BOLT_ANGLES))
    # The second flash changes the stroke at the same angle.
    alternate = (angle_index + 3) % len(BOLT_ANGLES)
    index = primary if cell < len(BOLTS) else bank * len(BOLT_ANGLES) + alternate
    start, tip = BOLTS[index][0], BOLTS[index][-1]
    dx, dy = (tip[0] - start[0]) * 0.34, tip[1] - start[1]
    angle = math.radians(BOLT_ANGLES[angle_index]) * (1 if bank else -1)
    rotation = angle - math.atan2(dx, dy)
    scale = math.hypot(dx, dy) / 0.74
    center_x = (start[0] + tip[0]) * 0.17
    center_y = (start[1] + tip[1]) * 0.5
    return index, math.cos(rotation) * scale, math.sin(rotation) * scale, center_x, center_y


def lightning_atlas_alpha(column: int, row: int) -> float:
    tile_row, pixel_y = divmod(row, BOLT_SIZE)
    tile_column, pixel_x = divmod(column, BOLT_SIZE)
    cell = (BOLT_ROWS - 1 - tile_row) * BOLT_COLUMNS + tile_column
    index, cosine, sine, center_x, center_y = bolt_pose(cell)
    px = pixel_x / (BOLT_SIZE - 1) - 0.5
    py = pixel_y / (BOLT_SIZE - 1) - 0.5
    x = (center_x + cosine * px - sine * py) / 0.34
    y = center_y + sine * px + cosine * py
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
    border = 1.0 - smoothstep(0.45, 0.5, max(abs(px), abs(py)))
    return min(1.0, max(core, branch) + halo) * edge * border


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
    write_tga("Glow.tga", GLOW_COLUMNS * GLOW_WIDTH, GLOW_ROWS * GLOW_HEIGHT, glow_atlas_alpha)
    write_texture("GlowBody.tga", 128, 128, glow_body_alpha)
    write_texture("Ember.tga", 32, 32, ember_alpha)
    write_texture("Star.tga", 64, 64, star_alpha)
    write_tga("Lightning.tga", BOLT_COLUMNS * BOLT_SIZE, BOLT_ROWS * BOLT_SIZE, lightning_atlas_alpha)
    write_texture("Wave.tga", 128, 128, wave_alpha)
