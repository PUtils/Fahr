"""How long `frc build` takes: on the examples, a test program, and two made-up programs of about 1,000 and 10,000 lines.

usage: frc_speed.py [--runs N] [--frc LAUNCHER]    MFAHR is where microFahr's nfas and mfrun are, as for frc build

Each program is built N times (3 by default) and the best time is kept. The made-up programs repeat one block of structs,
globals, loops, arrays, pointers and str, each copy under its own names, so the time per line can be compared as programs
grow. The built programs are run, and must print what the block says."""
import argparse
import os
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

HEAD = '''host void print(read str text) = 1;

@W (16)
@H (8)
'''

BLOCK = '''
// block {k}
struct Point{k} {{
    panic i64 x;
    panic i64 y;
    ptr<Point{k}> next;
}}

global {{
    ngc panic u8[H][W] board{k};
    ngc Point{k} origin{k};
}}

ngc void step{k}(read panic u8[H][W] from, edit panic u8[H][W] to) {{
    for (panic i64 y = 1; y < H - 1; y++) {{
        for (panic i64 x = 1; x < W - 1; x++) {{
            panic i64 n = from[y - 1][x - 1] as i64 + from[y - 1][x] as i64 + from[y - 1][x + 1] as i64
                  + from[y][x - 1] as i64 + from[y][x + 1] as i64
                  + from[y + 1][x - 1] as i64 + from[y + 1][x] as i64 + from[y + 1][x + 1] as i64;
            bool alive = from[y][x] != 0;
            if (n == 3 or (alive and n == 2)) {{
                to[y][x] = 1;
            }} else {{
                to[y][x] = 0;
            }}
        }}
    }}
}}

ngc panic i64 sum{k}(Point{k}[] * ps) {{
    if (ps is Undefined) {{ ret 0; }}
    panic i64 total = 0;
    for (panic i64 i = 0; i < ps.len; i++) {{
        total = total + ps[i].x + ps[i].y else {{ ret -1; }};
    }}
    ret total;
}}

ngc void blocks{k}() {{
    Point{k}[] * many = alloc<Point{k}>(10) else {{ ret; }};
    for (panic i64 i = 0; i < many.len; i++) {{
        many[i].x = i + {k};
        many[i].y = 1;
    }}
    print(`sum{k} ${{sum{k}(many)}}\\n`);
    if (many is Undefined) {{ ret; }}
    free(many);
}}

ngc void globals{k}() {{
    origin{k}.x = 7;
    Point{k} * a = &origin{k};
    a.x = 40 + {k};
    panic i64 v = a.x + origin{k}.y else {{ ret; }};
    str s = `global{k} ${{v}}`;
    if (v > 100) {{
        print(s + " big\\n");
    }} else {{
        print(s + " small\\n");
    }}
}}

ngc void run{k}() {{
    board{k}[3][3] = 1;
    board{k}[3][4] = 1;
    board{k}[3][5] = 1;
    globals{k}();
    blocks{k}();
}}
'''


def made_up(blocks):
    """A program of the block repeated, with a main that runs each copy."""
    calls = "".join(f"    run{k}();\n" for k in range(blocks))
    return HEAD + "".join(BLOCK.format(k=k) for k in range(blocks)) + f"\nngc panic i64 main() {{\n{calls}    ret 0;\n}}\n"


def made_up_prints(blocks):
    lines = []
    for k in range(blocks):
        v = 40 + k
        lines.append(f"global{k} {v} {'big' if v > 100 else 'small'}")
        lines.append(f"sum{k} {sum(i + k + 1 for i in range(10))}")
    return "\n".join(lines) + "\n"


def best(launcher, path, out, runs):
    times = []
    for _ in range(runs):
        start = time.perf_counter()
        r = subprocess.run([launcher, "build", path, "-o", out], capture_output=True)
        times.append(time.perf_counter() - start)
        if r.returncode != 0:
            sys.exit(f"frc build {path} failed:\n{(r.stdout + r.stderr).decode(errors='replace')}")
    return min(times)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--runs", type=int, default=3)
    ap.add_argument("--frc", default=os.path.join(ROOT, "frc", "frc"))
    args = ap.parse_args()
    with tempfile.TemporaryDirectory() as d:
        programs = [(p, None) for p in ["examples/sum_to.fahr", "examples/life.fahr", "examples/fire.fahr", "tests/pointers.fahr"]]
        for blocks in (14, 141):
            path = os.path.join(d, f"made_up_{blocks}.fahr")
            with open(path, "w") as f:
                f.write(made_up(blocks))
            programs.append((path, made_up_prints(blocks)))
        print(f"{'program':32} {'lines':>6} {'seconds':>8}")
        for path, prints in programs:
            full = path if os.path.isabs(path) else os.path.join(ROOT, path)
            out = os.path.join(d, "out")
            t = best(args.frc, full, out, args.runs)
            if prints is not None:
                got = subprocess.run([out], capture_output=True).stdout.decode()
                if got != prints:
                    sys.exit(f"{path} printed what it should not")
            lines = sum(1 for _ in open(full))
            name = path if not os.path.isabs(path) else os.path.basename(path)
            print(f"{name:32} {lines:6} {t:8.2f}")


if __name__ == "__main__":
    main()
