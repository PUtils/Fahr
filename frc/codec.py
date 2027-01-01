#!/usr/bin/env python3
"""Writes frc/codectab.mfahr, the tables of the single-byte encodings that decode and encode use, from the WHATWG Encoding Standard's indexes.

usage: codec.py INDEXES.json    (https://encoding.spec.whatwg.org/indexes.json)
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "codectab.mfahr")

# The tables, in the order codec.mfahr numbers them. ISO-8859-8-I has ISO-8859-8's.
TABLES = ["ibm866", "iso-8859-2", "iso-8859-3", "iso-8859-4", "iso-8859-5", "iso-8859-6", "iso-8859-7", "iso-8859-8", "iso-8859-10", "iso-8859-13",
          "iso-8859-14", "iso-8859-15", "iso-8859-16", "koi8-r", "koi8-u", "macintosh", "windows-874", "windows-1250", "windows-1251", "windows-1252",
          "windows-1253", "windows-1254", "windows-1255", "windows-1256", "windows-1257", "windows-1258", "x-mac-cyrillic"]


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    with open(sys.argv[1], encoding="utf8") as f:
        indexes = json.load(f)
    out = ["// The single-byte encodings' tables, written by frc/codec.py from the indexes of the WHATWG Encoding Standard",
           "// (https://encoding.spec.whatwg.org/, CC BY 4.0). Not to be changed by hand.",
           "",
           f"@CODEC_TABLES ({len(TABLES)})",
           "",
           "// Table k: the code point of each byte from 128 to 255, in two bytes, the low first, and 0 for a byte that has none.",
           "void say_codec_table(i64 in 0..CODEC_TABLES k) {"]
    for k, name in enumerate(TABLES):
        points = indexes[name]
        assert len(points) == 128, name
        data = []
        for p in points:
            p = p or 0
            assert 128 <= p < 65536 or p == 0, (name, p)
            data += [p % 256, p // 256]
        lines = "".join("    .byte " + ", ".join(map(str, data[i:i + 16])) + "\\n" for i in range(0, 256, 16))
        out.append(f"    if (k == {k}) {{ say(\"{lines}\"); }}  // {name}")
    out += ["}", ""]
    with open(OUT, "w", encoding="utf8") as f:
        f.write("\n".join(out))
    print(f"codec: {len(TABLES)} tables")


if __name__ == "__main__":
    main()
