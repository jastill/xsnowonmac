#!/usr/bin/env python3
"""Renders Icon/AppIcon.svg into Icon/AppIcon.icns.

Needs: pip install cairosvg
Run from the repository root:  python3 Icon/make-icns.py

Each size is rendered straight from the vector art, so small sizes stay
sharp, and stored as PNG inside the .icns container.
"""
import os
import struct

import cairosvg

here = os.path.dirname(os.path.abspath(__file__))
svg = os.path.join(here, "AppIcon.svg")
out = os.path.join(here, "AppIcon.icns")

# icns type code -> pixel size
TYPES = [
    ("icp4", 16), ("icp5", 32), ("icp6", 64),
    ("ic07", 128), ("ic08", 256), ("ic09", 512), ("ic10", 1024),
    ("ic11", 32), ("ic12", 64), ("ic13", 256), ("ic14", 512),
]

rendered = {}
chunks = b""
for code, size in TYPES:
    if size not in rendered:
        rendered[size] = cairosvg.svg2png(url=svg, output_width=size, output_height=size)
    data = rendered[size]
    chunks += code.encode("ascii") + struct.pack(">I", len(data) + 8) + data

with open(out, "wb") as f:
    f.write(b"icns" + struct.pack(">I", len(chunks) + 8) + chunks)
print("Wrote", out)
