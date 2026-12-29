#!/usr/bin/env python3
"""Generate crisp industrial sci-fi icons for AEGIS PROTOCOL: BREACH."""
import math
from PIL import Image, ImageDraw, ImageFilter

def draw_aegis_logo(size: int, transparent_bg: bool = False) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0) if transparent_bg else (11, 16, 24, 255))
    draw = ImageDraw.Draw(img)
    cx, cy = size / 2.0, size / 2.0

    if not transparent_bg:
        # Subtle industrial radial panel background
        for r in range(int(size * 0.72), 0, -4):
            t = 1.0 - (r / (size * 0.72))
            c = (int(12 + 18 * t), int(20 + 34 * t), int(32 + 48 * t), 255)
            draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=c)

        # Diagonal hazard corner stripes
        stripe_w = int(size * 0.045)
        for i in range(-2, 5):
            off = i * stripe_w * 2
            pts = [(off, 0), (off + stripe_w, 0), (0, off + stripe_w), (0, off)]
            draw.polygon(pts, fill=(245, 148, 35, 190))
            pts2 = [
                (size - off, size),
                (size - off - stripe_w, size),
                (size, size - off - stripe_w),
                (size, size - off),
            ]
            draw.polygon(pts2, fill=(245, 148, 35, 190))

        # Inner dark frame
        pad = int(size * 0.08)
        draw.rounded_rectangle(
            [pad, pad, size - pad, size - pad],
            radius=int(size * 0.12),
            fill=(14, 21, 31, 238),
            outline=(56, 189, 248, 220),
            width=max(2, int(size * 0.014)),
        )

    # Glow layer for holographic shield + reticle
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(glow)

    # Hexagonal Aegis Tactical Shield
    r_outer = size * 0.31
    shield_pts = [
        (cx, cy - r_outer * 1.06),
        (cx + r_outer * 0.92, cy - r_outer * 0.56),
        (cx + r_outer * 0.86, cy + r_outer * 0.38),
        (cx, cy + r_outer * 1.08),
        (cx - r_outer * 0.86, cy + r_outer * 0.38),
        (cx - r_outer * 0.92, cy - r_outer * 0.56),
    ]
    gdraw.polygon(shield_pts, fill=(18, 52, 78, 175), outline=(0, 228, 255, 255), width=max(4, int(size * 0.032)))
    glow_blurred = glow.filter(ImageFilter.GaussianBlur(radius=max(3, size * 0.025)))
    img = Image.alpha_composite(img, glow_blurred)
    draw = ImageDraw.Draw(img)

    draw.polygon(shield_pts, fill=(15, 36, 56, 220), outline=(56, 226, 255, 255), width=max(3, int(size * 0.024)))

    # EOTech-inspired holographic reticle inside shield
    r_ring = size * 0.165
    w_ring = max(3, int(size * 0.022))
    draw.ellipse([cx - r_ring, cy - r_ring, cx + r_ring, cy + r_ring], outline=(255, 138, 36, 255), width=w_ring)

    # Crosshair ticks
    tick_in = r_ring * 0.68
    tick_out = r_ring * 1.30
    w_tick = max(3, int(size * 0.02))
    for angle_deg in (0, 90, 180, 270):
        rad = math.radians(angle_deg)
        x1, y1 = cx + math.cos(rad) * tick_in, cy + math.sin(rad) * tick_in
        x2, y2 = cx + math.cos(rad) * tick_out, cy + math.sin(rad) * tick_out
        draw.line([(x1, y1), (x2, y2)], fill=(255, 158, 44, 255), width=w_tick)

    # Center precision dot
    dot_r = max(3, size * 0.024)
    draw.ellipse([cx - dot_r, cy - dot_r, cx + dot_r, cy + dot_r], fill=(255, 92, 36, 255))

    # Stylized 'A' chevron chevron bars
    chev_w = max(3, int(size * 0.018))
    draw.line(
        [(cx - r_ring * 0.55, cy + r_ring * 0.72), (cx, cy - r_ring * 0.55), (cx + r_ring * 0.55, cy + r_ring * 0.72)],
        fill=(185, 245, 255, 235),
        width=chev_w,
    )
    return img

if __name__ == "__main__":
    base = "/home/antigravity/aegis_protocol_vr"
    draw_aegis_logo(512, False).save(f"{base}/icon.png")
    draw_aegis_logo(192, False).save(f"{base}/assets/icons/icon_192.png")
    draw_aegis_logo(432, True).save(f"{base}/assets/icons/adaptive_fg_432.png")
    bg = Image.new("RGBA", (432, 432), (12, 18, 28, 255))
    bg.save(f"{base}/assets/icons/adaptive_bg_432.png")
    print("Generated icons successfully.")
