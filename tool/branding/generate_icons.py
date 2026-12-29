#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""生成「辰光时钟」Android 启动图标与国内商店 512 图标。

设计为纯代码矢量风格：深色底 + 青蓝紫粉四向流光星芒 + 白色指针。
不依赖外部图片，重复运行可得到一致结果。
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
CHAT_ROOT = ROOT.parents[1]
RES = ROOT / "android" / "app" / "src" / "main" / "res"
STORE = CHAT_ROOT / "release_archive" / "store"

MASTER = 1024


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def vertical_gradient(size, stops):
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        t = y / (size - 1)
        for i in range(len(stops) - 1):
            p0, c0 = stops[i]
            p1, c1 = stops[i + 1]
            if p0 <= t <= p1:
                local = 0 if p1 == p0 else (t - p0) / (p1 - p0)
                color = lerp(c0, c1, local)
                break
        else:
            color = stops[-1][1]
        for x in range(size):
            px[x, y] = color
    return img


def radial_glow(size, center, radius, color, alpha):
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    steps = 28
    for i in range(steps, 0, -1):
        r = radius * i / steps
        a = int(alpha * (1 - i / steps) ** 1.7)
        draw.ellipse(
            (center[0] - r, center[1] - r, center[0] + r, center[1] + r),
            fill=(*color, a),
        )
    return layer.filter(ImageFilter.GaussianBlur(size * 0.018))


def sparkle_points(cx, cy, outer, inner, rotation=-math.pi / 2):
    pts = []
    for k in range(8):
        angle = rotation + k * math.pi / 4
        r = outer if k % 2 == 0 else inner
        pts.append((cx + math.cos(angle) * r, cy + math.sin(angle) * r))
    return pts


def draw_hand(base, cx, cy, angle_deg, length, width, color, tail=0):
    """angle_deg：12 点方向为 0，顺时针。"""
    angle = math.radians(angle_deg - 90)
    x2 = cx + math.cos(angle) * length
    y2 = cy + math.sin(angle) * length
    x1 = cx - math.cos(angle) * tail
    y1 = cy - math.sin(angle) * tail

    shadow = Image.new("RGBA", base.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.line((x1 + 5, y1 + 8, x2 + 5, y2 + 8), fill=(0, 0, 0, 110), width=width)
    r = width / 2
    for x, y in ((x1 + 5, y1 + 8), (x2 + 5, y2 + 8)):
        sd.ellipse((x - r, y - r, x + r, y + r), fill=(0, 0, 0, 110))
    shadow = shadow.filter(ImageFilter.GaussianBlur(7))
    base.alpha_composite(shadow)

    d = ImageDraw.Draw(base)
    d.line((x1, y1, x2, y2), fill=color, width=width)
    for x, y in ((x1, y1), (x2, y2)):
        d.ellipse((x - r, y - r, x + r, y + r), fill=color)


def render_master() -> Image.Image:
    s = MASTER
    cx = cy = s / 2

    bg = vertical_gradient(
        s,
        [
            (0.0, (7, 12, 24)),
            (0.52, (4, 7, 15)),
            (1.0, (1, 2, 7)),
        ],
    ).convert("RGBA")
    bg.alpha_composite(radial_glow(s, (cx - 80, cy - 120), 430, (37, 99, 235), 92))
    bg.alpha_composite(radial_glow(s, (cx + 150, cy + 130), 360, (168, 85, 247), 58))

    # 星芒外发光
    star_pts = sparkle_points(cx, cy + 10, 318, 82)
    glow_mask = Image.new("L", (s, s), 0)
    ImageDraw.Draw(glow_mask).polygon(star_pts, fill=150)
    glow = Image.new("RGBA", (s, s), (56, 189, 248, 0))
    glow.putalpha(glow_mask.filter(ImageFilter.GaussianBlur(42)))
    bg.alpha_composite(glow)

    # 星芒主体渐变
    mask = Image.new("L", (s, s), 0)
    ImageDraw.Draw(mask).polygon(star_pts, fill=255)
    star_grad = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    px = star_grad.load()
    c1 = (56, 189, 248)   # cyan
    c2 = (99, 102, 241)   # indigo
    c3 = (217, 70, 239)   # fuchsia
    c4 = (251, 113, 133)  # rose
    top, bottom = cy - 320, cy + 330
    for y in range(s):
        t = max(0.0, min(1.0, (y - top) / (bottom - top)))
        if t < 0.52:
            col = lerp(c1, c2, t / 0.52)
        else:
            col = lerp(c2, c3, (t - 0.52) / 0.48)
        # 右下再暖一点
        for x in range(s):
            warm = max(0.0, (x / s + y / s - 1.05) * 0.35)
            px[x, y] = (*lerp(col, c4, min(0.35, warm)), 255)
    star_grad.putalpha(mask)
    bg.alpha_composite(star_grad)

    # 指针：10:10，白色圆角针 + 细秒针
    draw_hand(bg, cx, cy + 8, -58, 205, 50, (248, 250, 252, 255), tail=10)
    draw_hand(bg, cx, cy + 8, 58, 292, 40, (255, 255, 255, 255), tail=12)
    draw_hand(bg, cx, cy + 8, 178, 318, 12, (186, 230, 253, 235), tail=58)

    d = ImageDraw.Draw(bg)
    d.ellipse((cx - 34, cy + 8 - 34, cx + 34, cy + 8 + 34), fill=(255, 255, 255, 255))
    d.ellipse((cx - 15, cy + 8 - 15, cx + 15, cy + 8 + 15), fill=(15, 23, 42, 255))
    d.ellipse((cx - 6, cy + 8 - 6, cx + 6, cy + 8 + 6), fill=(125, 211, 252, 255))
    return bg


def save_resized(src: Image.Image, path: Path, size: int):
    path.parent.mkdir(parents=True, exist_ok=True)
    out = src.resize((size, size), Image.Resampling.LANCZOS)
    out.save(path, "PNG", optimize=True)


def main():
    STORE.mkdir(parents=True, exist_ok=True)
    master = render_master()

    # 商店图：不自己裁圆角，商店系统会统一遮罩；输出无透明通道的 512/1024。
    flat = Image.new("RGB", master.size, (3, 7, 16))
    flat.paste(master, mask=master.getchannel("A"))
    flat.resize((1024, 1024), Image.Resampling.LANCZOS).save(
        STORE / "chenguang_icon_1024.png", "PNG", optimize=True
    )
    flat.resize((512, 512), Image.Resampling.LANCZOS).save(
        STORE / "chenguang_icon_512.png", "PNG", optimize=True
    )

    # 传统启动图标密度。
    legacy = {
        "mdpi": 48,
        "hdpi": 72,
        "xhdpi": 96,
        "xxhdpi": 144,
        "xxxhdpi": 192,
    }
    for density, size in legacy.items():
        save_resized(
            master,
            RES / f"mipmap-{density}" / "ic_launcher.png",
            size,
        )

    # Adaptive Icon 前景：108dp 画布，内容放在中心约 72dp 安全区。
    # master 中主体跨度约 660/1024，缩到 660/1024*432≈278，小于 432 的安全直径。
    fg_sizes = {
        "mdpi": 108,
        "hdpi": 162,
        "xhdpi": 216,
        "xxhdpi": 324,
        "xxxhdpi": 432,
    }
    for density, size in fg_sizes.items():
        save_resized(
            master,
            RES / f"mipmap-{density}" / "ic_launcher_foreground.png",
            size,
        )

    anydpi = RES / "mipmap-anydpi-v26"
    anydpi.mkdir(parents=True, exist_ok=True)
    (anydpi / "ic_launcher.xml").write_text(
        """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
""",
        encoding="utf-8",
    )

    drawable = RES / "drawable"
    drawable.mkdir(parents=True, exist_ok=True)
    (drawable / "ic_launcher_background.xml").write_text(
        """<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:aapt="http://schemas.android.com/aapt"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
    <path android:pathData="M0,0h108v108h-108z">
        <aapt:attr name="android:fillColor">
            <gradient
                android:type="linear"
                android:startX="0"
                android:startY="0"
                android:endX="108"
                android:endY="108">
                <item android:offset="0" android:color="#FF070C18" />
                <item android:offset="0.55" android:color="#FF04070F" />
                <item android:offset="1" android:color="#FF010207" />
            </gradient>
        </aapt:attr>
    </path>
</vector>
""",
        encoding="utf-8",
    )

    print("icons generated:", STORE / "chenguang_icon_512.png")


if __name__ == "__main__":
    main()
