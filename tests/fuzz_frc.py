"""frc's recovery after errors, on programs broken at random: the examples and tests/*.fahr, each with a token taken out, put in twice, or
swapped with the next, or a character put in. Whatever the program, frc ends, with 0 or 1, within its time, and every line it writes is an
error, a warning or a note at a place in the file, or one of its other kinds of line.

    python3 tests/fuzz_frc.py [COUNT] [SEED]

COUNT is how many broken programs (300 by default), and SEED the random seed (1 by default), so that a failure can be run again.
"""
import os
import random
import re
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LAUNCHER = os.path.join(ROOT, "frc", "frc")
TOKEN = re.compile(r'"(?:[^"\\\n]|\\.)*"|\'(?:[^\'\\\n]|\\.)*\'|[A-Za-z_][A-Za-z_0-9]*|\d+|\.\.|==|!=|<=|>=|<<|>>|\+\+|--|\S')
LINE = re.compile(r"^b\.fahr:\d+:\d+(?::\d+:\d+)?: (error|warning|note): .+$|^frc[: ].*$|^the project .*$")
CHARS = ['"', "'", "{", "}", "(", ")", "[", "]", ";", "#", "@", "$", "`", "\\", "/*", "0x", "9z", "..", "in", "ret", "if", "panic"]


def sources():
    out = []
    for folder in ("examples", "tests"):
        for name in sorted(os.listdir(os.path.join(ROOT, folder))):
            if name.endswith(".fahr"):
                out.append(open(os.path.join(ROOT, folder, name), encoding="utf-8").read())
    return out


def broken(src, rng):
    spans = [m.span() for m in TOKEN.finditer(src)]
    a, b = spans[rng.randrange(len(spans))]
    how = rng.randrange(4)
    if how == 0:
        return src[:a] + src[b:]
    if how == 1:
        return src[:b] + " " + src[a:b] + src[b:]
    if how == 2:
        i = spans.index((a, b))
        if i + 1 < len(spans):
            c, d = spans[i + 1]
            return src[:a] + src[c:d] + src[b:c] + src[a:b] + src[d:]
    return src[:a] + rng.choice(CHARS) + src[a:]


def main():
    count = int(sys.argv[1]) if len(sys.argv) > 1 else 300
    seed = int(sys.argv[2]) if len(sys.argv) > 2 else 1
    rng = random.Random(seed)
    srcs = sources()
    bad = []
    env = dict(os.environ, FRC_LOG="no", FRC_COLOR="never")
    with tempfile.TemporaryDirectory() as d:
        path = os.path.join(d, "b.fahr")
        for i in range(count):
            src = broken(rng.choice(srcs), rng)
            open(path, "w", encoding="utf-8").write(src)
            try:
                r = subprocess.run([LAUNCHER, "check", "--concise", "b.fahr"], cwd=d, env=env, capture_output=True, text=True, timeout=120)
            except subprocess.TimeoutExpired:
                bad.append((i, "does not end", src))
                continue
            lines = (r.stdout + r.stderr).splitlines()
            odd = [line for line in lines if not LINE.match(line)]
            if r.returncode not in (0, 1):
                bad.append((i, f"ends with {r.returncode}: {(r.stdout + r.stderr)[-300:]}", src))
            elif odd:
                bad.append((i, f"writes {odd[0]!r}", src))
            elif r.returncode == 1 and not any(": error: " in line for line in lines):
                bad.append((i, "fails and says no error", src))
    for i, what, src in bad[:5]:
        print(f"program {i} of seed {seed}: frc {what}\n{src}\n")
    print(f"fuzz: {count} broken programs, seed {seed}, {len(bad)} wrong")
    sys.exit(1 if bad else 0)


main()
