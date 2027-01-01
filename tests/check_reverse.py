#!/usr/bin/env python3
"""Checks what frc makes of reverse(key) { }, while no runner decrypts code yet: frc asm marks each block, and each function only it uses,
and nfas encrypts them. Opened with nanoFahr's own ChaCha20 and Poly1305 (tools/nf_crypto.c, through reverse_open.c), every region's tag
verifies and the code is the plain build's, instruction for instruction; the plain build runs and gives what it should. A tag or a key
changed by one bit is refused. frc build refuses to make a program of it, and a key from a provider is not compiled yet.

usage: check_reverse.py [--no-build]    MFC, MFAHR and NANOFAHR say where mfc, microFahr's build and nanoFahr are, and otherwise they are
looked for next to this repository
"""
import os
import re
import struct
import subprocess
import sys
import tempfile

import check_frc

ROOT = check_frc.ROOT
LAUNCHER = os.path.join(ROOT, "frc", "frc")
MFAHR = os.environ.get("MFAHR", os.path.join(ROOT, "..", "microFahr", "build"))
NANOFAHR = os.environ.get("NANOFAHR", os.path.join(ROOT, "..", "nanoFahr"))
K1 = "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff"
K2 = "0f1e2d3c4b5a69788796a5b4c3d2e1f00f1e2d3c4b5a69788796a5b4c3d2e1f0"

# Each program, what its main gives back, and how many regions nfas has to write for it.
PROGRAMS = {
    "nested": (f"""ngc modulo i64 hidden(modulo i64 x) {{ ret x * 3 + 1; }}
ngc modulo i64 shared(modulo i64 x) {{ ret x + 7; }}
ngc modulo i64 main() {{
    modulo i64 a = shared(1);
    reverse("{K1}") {{
        reverse("{K2}") {{
            a = a + hidden(a);
        }}
        a = a + shared(a);
    }}
    ret a;
}}
""", 8 + 25 + 40, 3),
    "whole body, a loop and a chain of calls": (f"""ngc modulo i64 step(modulo i64 x) {{ ret x * 5 + 3; }}
ngc modulo i64 walk(modulo i64 x) {{ ret step(step(x)); }}
ngc modulo i64 run(modulo i64 n) {{
    modulo i64 s = 0;
    reverse("{K1}") {{
        for (modulo i64 i = 0; i < n; i++) {{
            s = s + walk(i);
        }}
    }}
    ret s;
}}
ngc modulo i64 main() {{ ret run(4) % 256; }}
""", sum(25 * i + 18 for i in range(4)) % 256, 3),
    "a throw caught inside": (f"""ngc throws(str) modulo i64 check(modulo i64 x) {{
    if (x > 3) {{ throw "big"; }}
    ret x;
}}
ngc modulo i64 main() {{
    modulo i64 r = 0;
    reverse("{K1}") {{
        try {{ r = check(9); }} catch (str e) {{ r = 42; }}
    }}
    ret r;
}}
""", 42, 2),
    "a whole file from fahr.config, with a block of its own": (f"""ngc modulo i64 g(modulo i64 x) {{ ret x + 1; }}
ngc modulo i64 main() {{
    modulo i64 a = g(1);
    reverse("{K2}") {{ a = g(a) * 10; }}
    ret a;
}}
""", 30, 4, f'reverse {{ "a.fahr" "{K1}"; }}\n'),
}


def link(nfb, path):
    # As frc build does: the runner, the bytecode, its length in 8 bytes with the low ones first, and the word the runner looks for.
    with open(os.path.join(MFAHR, "mfrun"), "rb") as f:
        runner = f.read()
    with open(path, "wb") as f:
        f.write(runner + nfb + struct.pack("<Q", len(nfb)) + b"MFAHRBIN")
    os.chmod(path, 0o755)


def sections(fb):
    magic, ver, n, mem, io, caps, data_len, mods = struct.unpack("<IIQQQQQQ", fb[:56])
    if ver == 1:
        off = 56 + 4 * caps
        return ver, 0, fb[off:off + 8 * n], fb[off + 8 * n:], []
    rc, kc = struct.unpack("<QQ", fb[56:72])
    roff = 72 + 4 * caps
    off = roff + 48 * rc + 24 * kc
    regions = [struct.unpack("<QQQ", fb[roff + 48 * i:roff + 48 * i + 24]) + (roff + 48 * i + 24,) for i in range(rc)]
    return ver, rc, fb[off:off + 8 * n], fb[off + 8 * n:], regions


def main():
    if "--no-build" not in sys.argv:
        check_frc.build()
    bad = []
    with tempfile.TemporaryDirectory() as d:
        opener = os.path.join(d, "reverse_open")
        tools = os.path.join(NANOFAHR, "tools")
        subprocess.run(["cc", "-std=c11", "-O2", "-I", tools, "-o", opener, os.path.join(ROOT, "tests", "reverse_open.c"),
                        os.path.join(tools, "nf_crypto.c")], check=True)
        nfas = os.path.join(MFAHR, "nfas")
        for name, (src, want, regions, *config) in PROGRAMS.items():
            path = os.path.join(d, "a.fahr")
            with open(path, "w") as f:
                f.write(src)
            if os.path.exists(os.path.join(d, "fahr.config")):
                os.remove(os.path.join(d, "fahr.config"))
            if config:
                with open(os.path.join(d, "fahr.config"), "w") as f:
                    f.write(config[0])
            r = subprocess.run([LAUNCHER, "asm", path, "--concise"], capture_output=True, text=True, cwd=d)
            if r.returncode != 0:
                bad.append(f"{name}: frc asm gives {r.returncode}: {r.stdout[-400:]}{r.stderr[-400:]}")
                continue
            asm = r.stdout
            plain_asm = "".join(line for line in asm.splitlines(True) if not re.match(r"\.(keyslot|reverse) ", line))
            for kind, text in (("enc", asm), ("plain", plain_asm)):
                with open(os.path.join(d, kind + ".nfahr"), "w") as f:
                    f.write(text)
                subprocess.run([nfas, os.path.join(d, kind + ".nfahr"), "-o", os.path.join(d, kind + ".nfb")], check=True)
            with open(os.path.join(d, "enc.nfb"), "rb") as f:
                enc = f.read()
            with open(os.path.join(d, "plain.nfb"), "rb") as f:
                plain = f.read()
            ver, rc, ecode, edata, table = sections(enc)
            _, _, pcode, pdata, _ = sections(plain)
            if ver != 2 or rc != regions:
                bad.append(f"{name}: nfas writes version {ver} with {rc} regions, not version 2 with {regions}")
                continue
            inside = set(i for start, end, slot, at in table for i in range(start, end))
            if any(ecode[8 * i:8 * i + 8] == pcode[8 * i:8 * i + 8] for i in inside):
                bad.append(f"{name}: an instruction of a region is as it is in the plain build")
            if any(ecode[8 * i:8 * i + 8] != pcode[8 * i:8 * i + 8] for i in range(len(pcode) // 8) if i not in inside):
                bad.append(f"{name}: an instruction outside every region changed")
            if edata[:len(pdata)] != pdata:
                bad.append(f"{name}: the data is not the plain build's")
            r = subprocess.run([opener, os.path.join(d, "enc.nfb"), os.path.join(d, "open.code")], capture_output=True, text=True)
            with open(os.path.join(d, "open.code"), "rb") as f:
                opened = f.read()
            if r.returncode != 0 or opened != pcode:
                bad.append(f"{name}: opened, the code is not the plain build's ({r.returncode}: {r.stdout}{r.stderr})")
            # A tag changed by one bit, and a key changed by one bit, are refused.
            at = table[0][3]
            for what, change in (("tag", at), ("key", len(enc) - 1)):
                broken = bytearray(enc)
                broken[change] ^= 1
                with open(os.path.join(d, "broken.nfb"), "wb") as f:
                    f.write(broken)
                r = subprocess.run([opener, os.path.join(d, "broken.nfb"), os.path.join(d, "open.code")], capture_output=True, text=True)
                if r.returncode != 3 or "does not verify" not in r.stdout:
                    bad.append(f"{name}: a {what} changed by one bit gives {r.returncode} and {r.stdout!r}")
            link(plain, os.path.join(d, "plain"))
            r = subprocess.run([os.path.join(d, "plain")], capture_output=True)
            if r.returncode != want:
                bad.append(f"{name}: the plain build gives {r.returncode}, not {want}")
            r = subprocess.run([LAUNCHER, "build", path, "-o", os.path.join(d, "out"), "--no-progress"], capture_output=True, text=True, cwd=d)
            if r.returncode != 1 or "cannot decrypt code yet" not in r.stderr or os.path.exists(os.path.join(d, "out")):
                bad.append(f"{name}: frc build gives {r.returncode} and {r.stderr[-300:]!r}")
        path = os.path.join(d, "a.fahr")
        with open(path, "w") as f:
            f.write('ngc throws(Undefined) void f() { reverse(file("k.key")) { } }\nngc modulo i64 main() { try { f(); } catch (Undefined) { } ret 0; }\n')
        r = subprocess.run([LAUNCHER, "asm", path, "--concise"], capture_output=True, text=True, cwd=d)
        if r.returncode != 1 or "only a key written in the program is compiled" not in r.stdout + r.stderr:
            bad.append(f"a key from file(): frc asm gives {r.returncode} and {r.stdout[-300:]!r}")
    if bad:
        sys.exit("\n".join(bad + [f"{len(bad)} are wrong"]))
    print(f"check_reverse: {len(PROGRAMS)} programs encrypted by region, each opening to the plain build's code, with one-bit changes refused")


if __name__ == "__main__":
    main()
