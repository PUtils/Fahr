"""What decode(raw, e){fallback} and encode(s, e) give, in Python, for tests/check_code.py to check frc's code against. The decoders are the WHATWG Encoding
Standard's, with each error the fallback, and no byte-order mark looked for; the single-byte tables are read from frc/codectab.mfahr, and checked against
Python's own codecs where those agree with WHATWG."""
import codecs
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# In codec.mfahr's order; each single-byte one has the number of its table
SINGLE = ["ibm866", "iso88592", "iso88593", "iso88594", "iso88595", "iso88596", "iso88597", "iso88598", "iso88598I", "iso885910", "iso885913", "iso885914",
          "iso885915", "iso885916", "koi8R", "koi8U", "macintosh", "windows874"] + [f"windows{n}" for n in range(1250, 1259)] + ["xMacCyrillic"]
NAMES = ["utf8", "utf16le", "utf16be", "ascii", "latin1", "xUserDefined"] + SINGLE
PYTHON = {"ibm866": "cp866", "iso88592": "iso8859_2", "iso88593": "iso8859_3", "iso88594": "iso8859_4", "iso88595": "iso8859_5", "iso88596": "iso8859_6",
          "iso88597": "iso8859_7", "iso88598": "iso8859_8", "iso885910": "iso8859_10", "iso885913": "iso8859_13", "iso885914": "iso8859_14",
          "iso885915": "iso8859_15", "iso885916": "iso8859_16", "koi8R": "koi8_r", "koi8U": "koi8_u", "macintosh": "mac_roman", "windows874": "cp874",
          "xMacCyrillic": "mac_cyrillic", **{f"windows{n}": f"cp{n}" for n in range(1250, 1259)}}


def _tables():
    text = open(os.path.join(ROOT, "frc", "codectab.mfahr"), encoding="utf8").read()
    out = []
    for body in re.findall(r'if \(k == \d+\) \{ say\("(.*?)"\); \}', text):
        data = [int(v) for v in re.findall(r"\d+", body)]
        out.append([data[i] + 256 * data[i + 1] for i in range(0, 256, 2)])
    return out


TABLES = _tables()


def table(name):
    """Code point of each byte from 128, or 0"""
    k = SINGLE.index(name)
    return TABLES[k - 1 if k > 8 else (7 if k == 8 else k)]


def decode(data, name, fallback):
    out = []
    if name == "utf8":
        cp = needed = seen = 0
        lower, upper = 0x80, 0xBF
        i = 0
        while i < len(data):
            b = data[i]
            if needed == 0:
                i += 1
                if b < 0x80:
                    out.append(chr(b))
                elif 0xC2 <= b <= 0xDF:
                    needed, cp = 1, b & 0x1F
                elif 0xE0 <= b <= 0xEF:
                    lower, upper = (0xA0 if b == 0xE0 else 0x80), (0x9F if b == 0xED else 0xBF)
                    needed, cp = 2, b & 0xF
                elif 0xF0 <= b <= 0xF4:
                    lower, upper = (0x90 if b == 0xF0 else 0x80), (0x8F if b == 0xF4 else 0xBF)
                    needed, cp = 3, b & 7
                else:
                    out.append(fallback)
                continue
            if not lower <= b <= upper:
                cp = needed = seen = 0
                lower, upper = 0x80, 0xBF
                out.append(fallback)
                continue
            i += 1
            lower, upper = 0x80, 0xBF
            cp = cp << 6 | b & 0x3F
            seen += 1
            if seen == needed:
                out.append(chr(cp))
                cp = needed = seen = 0
        if needed:
            out.append(fallback)
        return "".join(out)
    if name in ("utf16le", "utf16be"):
        lead = None
        for i in range(0, len(data) - 1, 2):
            a, b = data[i], data[i + 1]
            unit = a | b << 8 if name == "utf16le" else a << 8 | b
            if lead is not None:
                first, lead = lead, None
                if 0xDC00 <= unit <= 0xDFFF:
                    out.append(chr(0x10000 + (first - 0xD800 << 10) + unit - 0xDC00))
                    continue
                out.append(fallback)
            if 0xD800 <= unit <= 0xDBFF:
                lead = unit
            elif 0xDC00 <= unit <= 0xDFFF:
                out.append(fallback)
            else:
                out.append(chr(unit))
        if lead is not None or len(data) % 2:
            out.append(fallback)
        return "".join(out)
    for b in data:
        if b < 0x80:
            out.append(chr(b))
        elif name == "ascii":
            out.append(fallback)
        elif name == "latin1":
            out.append(chr(b))
        elif name == "xUserDefined":
            out.append(chr(0xF700 + b))
        else:
            p = table(name)[b - 128]
            out.append(chr(p) if p else fallback)
    return "".join(out)


def encode(s, name):
    """The bytes, or None when a character is not in the encoding"""
    if name == "utf8":
        return s.encode()
    if name == "utf16le":
        return s.encode("utf-16-le")
    if name == "utf16be":
        return s.encode("utf-16-be")
    out = bytearray()
    for c in s:
        p = ord(c)
        if p < 0x80:
            out.append(p)
        elif name == "latin1" and p < 256:
            out.append(p)
        elif name == "xUserDefined" and 0xF780 <= p <= 0xF7FF:
            out.append(p - 0xF700)
        elif name in SINGLE and p in table(name):
            out.append(128 + table(name).index(p))
        else:
            return None
    return bytes(out)


# How many bytes WHATWG maps otherwise than Python does
KNOWN = {"koi8U": 2}  # WHATWG has KOI8-RU's Ў and ў at 0xAE and 0xBE


def _check():
    assert len(TABLES) == 27
    for name, py in PYTHON.items():
        t = table(name)
        differ = []
        for b in range(128, 256):
            try:
                c = bytes([b]).decode(py)
            except UnicodeDecodeError:
                continue
            if t[b - 128] != ord(c):
                differ.append(b)
        assert len(differ) <= KNOWN.get(name, 0), (name, differ)
    assert decode(b"a\xffb", "utf8", "?") == "a?b"
    assert decode(b"\xe2\x82", "utf8", "?") == "?"
    assert decode(b"\xf0\x80\x80", "utf8", "?") == "???"
    assert decode(b"\x3d\xd8\x00\xde", "utf16le", "?") == "\U0001F600"
    assert decode(b"\x80", "windows1252", "?") == "\u20ac"
    assert encode("\u20ac", "windows1252") == b"\x80" and encode("\u20ac", "latin1") is None


_check()
