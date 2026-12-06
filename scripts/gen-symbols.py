#!/usr/bin/env python3
"""Write data/symbols.json: emoji and common symbols with their Unicode names.

The launcher's ":" mode searches this list. Run `make symbols` after a
Python upgrade to pick up a newer Unicode version.
"""
import json
import sys
import unicodedata
from pathlib import Path

RANGES = [
    (0x2190, 0x21FF),  # arrows
    (0x2200, 0x22FF),  # math operators
    (0x2300, 0x23FF),  # technical
    (0x2500, 0x257F),  # box drawing
    (0x2580, 0x259F),  # block elements
    (0x25A0, 0x25FF),  # geometric shapes
    (0x2600, 0x27BF),  # misc symbols, dingbats
    (0x2B00, 0x2BFF),  # misc symbols and arrows
    (0x1F300, 0x1F5FF),  # pictographs
    (0x1F600, 0x1F64F),  # emoticons
    (0x1F680, 0x1F6FF),  # transport
    (0x1F900, 0x1F9FF),  # supplemental
    (0x1FA70, 0x1FAFF),  # extended-A
]
EXTRA = "°±×÷µ¶§©®™€£¥¢…–—•·"


def main():
    out = []
    chars = [chr(c) for lo, hi in RANGES for c in range(lo, hi + 1)] + list(EXTRA)
    for ch in chars:
        name = unicodedata.name(ch, "")
        if name:
            out.append([ch, name.lower()])
    target = Path(__file__).resolve().parent.parent / "data" / "symbols.json"
    target.write_text(json.dumps(out, ensure_ascii=False, separators=(",", ":")) + "\n")
    print(f"{len(out)} symbols -> {target}", file=sys.stderr)


if __name__ == "__main__":
    main()
