#!/usr/bin/env python3
"""Build every EQUILIBRIUM icon from one geometry: python3 godot/icons/build.py
Needs: pip install cairosvg pillow. Writes the SVGs next to this file and the
PNG/ICO/ICNS files Godot, the exporters and the site read."""
import io
import math
import shutil
from pathlib import Path

import cairosvg
from PIL import Image

HERE = Path(__file__).resolve().parent
BRAND = HERE.parent / "assets" / "brand"
SITE = HERE.parent.parent / "site" / "assets"

BONE, INK, NIGHT, TEAL = "#ece6da", "#14120f", "#080c0b", "#2ec4b6"
DEFS = f"""<defs>
<linearGradient id="bone" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f6f1e6"/><stop offset=".55" stop-color="#d9d2c4"/><stop offset="1" stop-color="#8f897e"/></linearGradient>
<linearGradient id="teal" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8ff5e2"/><stop offset=".45" stop-color="{TEAL}"/><stop offset="1" stop-color="#128f86"/></linearGradient>
<radialGradient id="bg" cx=".5" cy=".42" r=".75"><stop offset="0" stop-color="#13221f"/><stop offset=".6" stop-color="{NIGHT}"/><stop offset="1" stop-color="#000"/></radialGradient>
<radialGradient id="glow" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="{TEAL}" stop-opacity=".34"/><stop offset="1" stop-color="{TEAL}" stop-opacity="0"/></radialGradient>
<linearGradient id="rim" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7a7367"/><stop offset="1" stop-color="#2a2621"/></linearGradient>
</defs>"""
# All geometry is on a 1024 grid, motif centred on (512, 512).
RING_R, RING_W = 368, 64  # the reactor flange: outer edge at 400
# Forward harpoon (points right, barb up). The reverse one is this turned 180 degrees about the centre.
HARPOON = "M262 402H588L542 288 768 472H262Z"
GLOW = '<circle cx="512" cy="512" r="440" fill="url(#glow)"/>'
TILE = ('<rect x="32" y="32" width="960" height="960" rx="216" fill="url(#bg)"/>'
        '<rect x="38" y="38" width="948" height="948" rx="210" fill="none" stroke="url(#rim)" stroke-width="12"/>')


def flange(fill, bolts=INK, width=RING_W):
    s = f'<circle cx="512" cy="512" r="{RING_R}" fill="none" stroke="{fill}" stroke-width="{width}"/>'
    if bolts:
        for i in range(12):
            a = math.radians(15 + 30 * i)
            s += f'<circle cx="{512 + RING_R * math.cos(a):.1f}" cy="{512 + RING_R * math.sin(a):.1f}" r="15" fill="{bolts}"/>'
    return s


def harpoons(forward, reverse):
    def one(fill):
        return f'<path d="{HARPOON}" fill="{fill}" stroke="{fill}" stroke-width="22" stroke-linejoin="round"/>'
    return one(forward) + f'<g transform="rotate(180 512 512)">{one(reverse)}</g>'


def motif():
    return flange("url(#bone)") + harpoons("url(#bone)", "url(#teal)")


def mono():
    """White-on-black luminance art; main() turns luminance into alpha (Android themed icons read alpha only)."""
    return '<rect width="1024" height="1024" fill="#000"/>' + flange("#fff", bolts="#000") + harpoons("#fff", "#fff")


def flat():
    """Favicon: flat colours, no bolts, a heavier ring, so it survives 16 px."""
    return (f'<rect width="1024" height="1024" rx="216" fill="{NIGHT}"/>'
            + scaled(flange(BONE, bolts=None, width=84) + harpoons(BONE, TEAL), 1.08))


def svg(body, size=1024, defs=True):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {size} {size}" width="{size}" height="{size}">'
            f'{DEFS if defs else ""}{body}</svg>\n')


def scaled(body, k, size=1024):
    """Scale a 1024-grid body by k about its centre and recentre it on a size x size canvas."""
    c = size / 2
    return f'<g transform="translate({c} {c}) scale({k}) translate(-512 -512)">{body}</g>'


# Adaptive layers are 432 px; launchers only guarantee the central 66% (a 285 px circle).
# The motif's farthest point (the flange's outer edge) is 400 grid units from centre; it is
# fitted to 58% so the ring keeps clear air inside a circular mask.
SAFE = 0.58 * 432 / 2 / (RING_R + RING_W / 2)
FILES = {
    "icon.svg": svg(TILE + GLOW + motif()),
    "adaptive_foreground.svg": svg(scaled(motif(), SAFE, 432), 432),
    "adaptive_background.svg": svg('<rect width="432" height="432" fill="url(#bg)"/>' + scaled(GLOW, SAFE * 1.25, 432), 432),
    "adaptive_monochrome.svg": svg('<rect width="432" height="432" fill="#000"/>' + scaled(mono(), SAFE, 432), 432, defs=False),
    "favicon.svg": svg(flat(), defs=False),
}


def png(name, size):
    data = cairosvg.svg2png(bytestring=FILES[name].encode(), output_width=size, output_height=size)
    return Image.open(io.BytesIO(data)).convert("RGBA")


def main():
    for d in (HERE / "android", HERE / "png", BRAND, SITE):
        d.mkdir(parents=True, exist_ok=True)
    for name, text in FILES.items():
        (HERE / name).write_text(text)
    master = png("icon.svg", 1024)
    master.save(BRAND / "icon.png", optimize=True)
    # Small sizes are rendered from the vector, not downsampled, so edges stay crisp.
    ico = [png("icon.svg", s) for s in (256, 128, 64, 48, 32, 24, 16)]
    ico[0].save(BRAND / "icon.ico", format="ICO", append_images=ico[1:], sizes=[(i.width, i.height) for i in ico])
    master.save(BRAND / "icon.icns")
    for s in (48, 96, 192, 256, 512):
        png("icon.svg", s).save(HERE / "png" / f"icon_{s}.png", optimize=True)
    png("icon.svg", 192).save(HERE / "android" / "main_192x192.png", optimize=True)
    png("adaptive_foreground.svg", 432).save(HERE / "android" / "adaptive_foreground_432x432.png", optimize=True)
    png("adaptive_background.svg", 432).convert("RGB").save(HERE / "android" / "adaptive_background_432x432.png", optimize=True)
    white = Image.new("RGBA", (432, 432), "#fff")
    white.putalpha(png("adaptive_monochrome.svg", 432).convert("L"))
    white.save(HERE / "android" / "adaptive_monochrome_432x432.png", optimize=True)
    shutil.copyfile(HERE / "favicon.svg", SITE / "favicon.svg")
    png("icon.svg", 180).save(SITE / "icon-180.png", optimize=True)


if __name__ == "__main__":
    main()
