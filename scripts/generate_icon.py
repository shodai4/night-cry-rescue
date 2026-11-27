#!/usr/bin/env python3
"""よるレスキュー: アプリアイコン（1024×1024、RGB・アルファなし）を作る。

濃紺の闇に、低く灯る暖色のあかり。その右に、ごく薄い音の輪を三つ。
深夜に画面を開いたときの、まぶしくない明るさだけを描く。
"""

from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "Resources" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"

SIZE = 1024
SCALE = 2  # 描いてから縮める（輪郭をなめらかにするため）

DEEP = (9, 11, 16)
MID = (22, 26, 36)
AMBER = (226, 184, 130)
AMBER_SOFT = (196, 154, 99)


def radial_glow(size: int, center: tuple[float, float], radius: float, color: tuple[int, int, int], strength: float) -> np.ndarray:
    """中心から外へ薄れる光。加算で重ねるため、0〜1 のマスクを返す。"""
    h, w = size, size
    yy, xx = np.mgrid[0:h, 0:w]
    dist = np.sqrt((xx - center[0]) ** 2 + (yy - center[1]) ** 2)
    falloff = np.clip(1.0 - dist / radius, 0.0, 1.0)
    mask = falloff ** 2.2 * strength
    layer = np.zeros((h, w, 3), dtype=np.float64)
    for i in range(3):
        layer[..., i] = mask * color[i]
    return layer


def main() -> int:
    canvas = SIZE * SCALE
    # 音の輪が右へ伸びるぶん、かたまり全体が中央に来るよう左へ寄せる
    center = (canvas * 0.44, canvas * 0.47)

    # 下地: 上から下へ、ごくゆるく明るさを変える濃紺
    base = np.zeros((canvas, canvas, 3), dtype=np.float64)
    for y in range(canvas):
        ratio = y / (canvas - 1)
        color = [MID[i] + (DEEP[i] - MID[i]) * (ratio ** 0.75) for i in range(3)]
        base[y, :, :] = color

    # 灯りのにじみ
    base += radial_glow(canvas, center, canvas * 0.46, AMBER, 0.16)
    base += radial_glow(canvas, center, canvas * 0.24, AMBER, 0.26)

    image = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8), mode="RGB")
    draw = ImageDraw.Draw(image)

    radius = canvas * 0.108
    # 灯りそのもの（中心がわずかに明るい玉）
    steps = 90
    for i in range(steps, 0, -1):
        ratio = i / steps
        r = radius * ratio
        mix = 0.55 + 0.45 * (1 - ratio)
        color = tuple(int(AMBER_SOFT[c] + (AMBER[c] - AMBER_SOFT[c]) * mix) for c in range(3))
        draw.ellipse(
            [center[0] - r, center[1] - r, center[0] + r, center[1] + r],
            fill=color,
        )

    # 音の輪。右側へ、薄くなるほど細く。
    arcs = [(0.178, 26, 0.55), (0.248, 22, 0.34), (0.314, 18, 0.20)]
    for ratio, width, opacity in arcs:
        r = canvas * ratio
        box = [center[0] - r, center[1] - r, center[0] + r, center[1] + r]
        color = tuple(int(AMBER[c] * opacity + DEEP[c] * (1 - opacity)) for c in range(3))
        draw.arc(box, start=-52, end=52, fill=color, width=int(width * SCALE))

    # 灯りのまわりの、ごく弱い光だまり（縮小前にだけかける）
    glow = image.filter(ImageFilter.GaussianBlur(canvas * 0.02))
    image = Image.blend(image, glow, 0.18)

    icon = image.resize((SIZE, SIZE), Image.LANCZOS).convert("RGB")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    icon.save(OUT, format="PNG")

    check = Image.open(OUT)
    print(f"{OUT} {check.size[0]}x{check.size[1]} mode={check.mode} {OUT.stat().st_size // 1024}KB")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
