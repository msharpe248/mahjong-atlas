"""Rewrites PNG files keeping only the chunks that describe the picture.

A simulator screenshot carries an orientation tag ("show this turned on its side"). Once the
picture itself has been turned upright the tag is wrong, and anything that obeys it, a web
browser or the App Store, would turn the picture again. Usage: strip-png-metadata.py FILE...
"""
import struct
import sys

KEEP = {b"IHDR", b"PLTE", b"IDAT", b"IEND", b"sRGB", b"gAMA", b"cHRM", b"iCCP", b"pHYs", b"tRNS"}

for path in sys.argv[1:]:
    data = open(path, "rb").read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        sys.exit(f"{path} is not a PNG file")
    out, i = [data[:8]], 8
    while i < len(data):
        (length,) = struct.unpack(">I", data[i:i + 4])
        if data[i + 4:i + 8] in KEEP:
            out.append(data[i:i + 12 + length])
        i += 12 + length
    open(path, "wb").write(b"".join(out))
