#!/usr/bin/env python3
"""Checks what a host gives back when it is more than a word: a str, a fixed array, a struct, an enum, an option and a result, and an f64
in r0. Each program is built by frc and run on nanoFahr's VM by a small C host, made here against build/libnfvm.a, that answers each
call with bytes given to it. Every type comes back as it was sent, at the ends of its range; and each wrong answer, of each kind, halts
the program with 123 before it goes on. Builds frc first, unless --no-build.

MFAHR is where microFahr's nfas is, and NANOFAHR where nanoFahr is; otherwise each is looked for next to this repository. It needs a C
compiler and nanoFahr's build/libnfvm.a (make lib there), and is skipped, saying so, without them.

usage: check_host.py [--no-build]
"""
import os
import shutil
import struct
import subprocess
import sys
import tempfile

import check_frc

ROOT = check_frc.ROOT
LAUNCHER = os.path.join(ROOT, "frc", "frc")
TOOLS = os.environ.get("MFAHR", os.path.join(ROOT, "..", "microFahr", "build"))
NANOFAHR = os.environ.get("NANOFAHR", os.path.join(ROOT, "..", "nanoFahr"))
LIB = os.path.join(NANOFAHR, "build", "libnfvm.a")
HEADER_DIR = os.path.join(NANOFAHR, "hol", "vm", "rt")
CC = os.environ.get("CC", "cc")
FAULT = 123

bad = []

# A host that runs an .nfb: capability 1 prints, and each other call is answered with the bytes and the word given for its capability and
# number, as CAP:NUMBER=HEX:WORD.
RUNNER = r"""
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "nf_vm.h"

typedef struct { uint32_t cap; uint64_t arg; uint8_t *bytes; size_t len; uint64_t word; } answer;
static answer answers[64];
static int nanswers;

static answer *find(uint32_t cap, uint64_t arg)
{
    for (int i = 0; i < nanswers; i++) {
        if (answers[i].cap == cap && answers[i].arg == arg) {
            return &answers[i];
        }
    }
    printf("[no answer for %u %llu]\n", cap, (unsigned long long)arg);
    return NULL;
}

static uint64_t host_word(void *ctx, uint32_t cap, uint64_t a0, uint64_t a1)
{
    (void)ctx;
    (void)a1;
    answer *a = find(cap, a0);
    return a != NULL ? a->word : 0;
}

static uint64_t host_io(void *ctx, uint32_t cap, uint64_t arg, const uint8_t *in, uint64_t in_len, uint8_t *out, uint64_t out_limit,
                        uint64_t *out_len)
{
    (void)ctx;
    *out_len = 0;
    if (cap == 1) {
        fwrite(in, 1, in_len, stdout);
        return 0;
    }
    if (out_limit != 4088) {
        printf("[room %llu]\n", (unsigned long long)out_limit);
    }
    answer *a = find(cap, arg);
    if (a == NULL) {
        return 0;
    }
    size_t n = a->len < out_limit ? a->len : out_limit;
    memcpy(out, a->bytes, n);
    *out_len = n;
    return a->word;
}

static uint64_t get64(const uint8_t *p)
{
    uint64_t v = 0;
    for (int i = 7; i >= 0; i--) {
        v = v << 8 | p[i];
    }
    return v;
}

int main(int argc, char **argv)
{
    FILE *f = fopen(argv[1], "rb");
    if (f == NULL) {
        return 2;
    }
    fseek(f, 0, SEEK_END);
    size_t len = (size_t)ftell(f);
    fseek(f, 0, SEEK_SET);
    uint8_t *b = malloc(len);
    if (b == NULL || fread(b, 1, len, f) != len) {
        return 2;
    }
    fclose(f);
    uint64_t code_len = get64(b + 8), mem_size = get64(b + 16), io_cap = get64(b + 24), ncaps = get64(b + 32);
    uint64_t data_len = get64(b + 40), modules = get64(b + 48);
    uint32_t caps[64];
    for (uint64_t i = 0; i < ncaps && i < 64; i++) {
        memcpy(&caps[i], b + 56 + i * 4, 4);
    }
    size_t code_off = 56 + ncaps * 4;
    for (int i = 2; i < argc && nanswers < 64; i++) {
        answer *a = &answers[nanswers++];
        char *colon = strchr(argv[i], ':'), *eq = strchr(argv[i], '='), *last = strrchr(argv[i], ':');
        a->cap = (uint32_t)strtoul(argv[i], NULL, 10);
        a->arg = strtoull(colon + 1, NULL, 10);
        a->word = strtoull(last + 1, NULL, 10);
        a->len = (size_t)(last - eq - 1) / 2;
        a->bytes = malloc(a->len + 1);
        for (size_t j = 0; j < a->len; j++) {
            char two[3] = {eq[1 + 2 * j], eq[2 + 2 * j], 0};
            a->bytes[j] = (uint8_t)strtoul(two, NULL, 16);
        }
    }
    if (nf_init((uint64_t)64 << 20) != 0) {
        return 2;
    }
    nf_instance *inst = nf_new(code_len, mem_size, caps, ncaps, io_cap, modules);
    if (inst == NULL) {
        return 2;
    }
    memcpy(nf_code(inst), b + code_off, code_len * 8);
    if (data_len > 0) {
        memcpy(nf_mem(inst), b + code_off + code_len * 8, data_len);
    }
    nf_set_host(inst, host_word, host_io, NULL);
    nf_state *k = nf_state_of(inst);
    k->fuel = 1000000000ULL;
    nf_run(inst);
    printf("[halt %llu]\n", (unsigned long long)k->halt_code);
    for (int i = 0; i < nanswers; i++) {
        free(answers[i].bytes);
    }
    free(b);
    return 0;
}
"""


def word(v):
    return struct.pack("<q" if v < 0 else "<Q", v)


def text(t):
    b = t.encode() if isinstance(t, str) else t
    return word(len(b)) + b


TYPES = """\
host void print(read str text) = 1;

struct Point {
    panic i32 x;
    panic i32 y;
    bool seen;
}

struct Named {
    str name;
    Point at;
    panic u8[3] rgb;
    clamp i64 in 0..10 small;
}

enum Shape {
    circle(panic i64 r),
    rect(panic i64 w, panic i64 h),
    empty
}
"""

GOOD = TYPES + """
host str text(panic i64 which) = 40;
host panic i64[3] three(panic i64 which) = 41;
host Point point(panic i64 which) = 42;
host Named named(panic i64 which) = 43;
host Shape shape(panic i64 which) = 44;
host result<panic i64, str> query(panic i64 which) = 45;
host option<panic i64> maybe(panic i64 which) = 46;
host f64 half(panic i64 which) = 47;
host Point[2] points(panic i64 which) = 48;
host str[2] words(panic i64 which) = 49;
host result<panic i64, str> ask(read str q) = 50;
host modulo u8 low(panic i64 which) = 51;

ngc panic i64 area(read Shape s) {
    ret match (s) {
        circle c => 3 * c.r * c.r,
        rect q => q.w * q.h,
        empty => 0,
    };
}

ngc void say(read result<panic i64, str> q) {
    match (q) {
        ok v => { print("ok " + v.value.toStr() + "\\n"); }
        err e => { print("err " + e.value + "\\n"); }
    }
}

ngc panic i64 main() {
    str s = text(0);
    print("text " + s + " " + s.len.toStr() + "\\n");
    str e = text(1);
    print("empty " + e.len.toStr() + "\\n");
    str f = text(2);
    print("four " + f.len.toStr() + "\\n");
    panic i64[3] t = three(0);
    print("three " + t[0].toStr() + " " + t[1].toStr() + " " + t[2].toStr() + "\\n");
    Point p = point(0);
    print("point " + p.x.toStr() + " " + p.y.toStr() + " " + p.seen.toStr() + "\\n");
    Named n = named(0);
    print("named " + n.name + " " + n.at.x.toStr() + " " + n.at.seen.toStr() + " " + n.rgb[0].toStr() + " " + n.rgb[2].toStr() + " " + n.small.toStr() + "\\n");
    Shape a = shape(0);
    Shape b = shape(1);
    Shape c = shape(2);
    print("shape " + area(a).toStr() + " " + area(b).toStr() + " " + area(c).toStr() + "\\n");
    result<panic i64, str> q0 = query(0);
    say(q0);
    result<panic i64, str> q1 = query(1);
    say(q1);
    result<panic i64, str> q2 = ask("q");
    say(q2);
    option<panic i64> m = maybe(0);
    match (m) {
        some v => { print("some " + v.value.toStr() + "\\n"); }
        none => { print("none\\n"); }
    }
    option<panic i64> m2 = maybe(1);
    match (m2) {
        some v => { print("some " + v.value.toStr() + "\\n"); }
        none => { print("none\\n"); }
    }
    clamp i64 h = round(half(0) * 4.0, banker);
    print("half " + h.toStr() + "\\n");
    Point[2] ps = points(0);
    print("points " + ps[0].x.toStr() + " " + ps[1].y.toStr() + " " + ps[1].seen.toStr() + "\\n");
    str[2] ws = words(0);
    print("words " + ws[0] + " " + ws[1] + "\\n");
    print("low " + low(0).toStr() + "\\n");
    ret 0;
}
"""

GOOD_ANSWERS = {
    "40:0": text("h\u00e9llo"),
    "40:1": text(""),
    "40:2": text("\U0001F600\u07ff\uffff\U0010ffff"),
    "41:0": word(3) + word(1) + word(-2) + word(3),
    "42:0": word(2147483647) + word(-2147483647) + word(1),
    "43:0": text("ann") + word(7) + word(8) + word(0) + word(3) + word(0) + word(20) + word(255) + word(9),
    "44:0": word(0) + word(2),
    "44:1": word(1) + word(3) + word(4),
    "44:2": word(2),
    "45:0": word(0) + word(42),
    "45:1": word(1) + text("no such row"),
    "46:0": word(0) + word(9),
    "46:1": word(1),
    "48:0": word(2) + word(1) + word(2) + word(0) + word(3) + word(4) + word(1),
    "49:0": word(2) + text("one") + text("two"),
    "50:0": word(1) + text("asked"),
}

GOOD_WANT = """\
text h\u00e9llo 6
empty 0
four 13
three 1 -2 3
point 2147483647 -2147483647 true
named ann 7 false 0 255 9
shape 12 12 0
ok 42
err no such row
err asked
some 9
none
half 10
points 1 4 true
words one two
low 200
[halt 0]
"""

# Each wrong answer: the type the host gives back, and the bytes. The program prints before and after the call, and must halt with 123
# between them.
WRONG = [
    ("not UTF-8: a byte that starts nothing", "str", text(b"a\xffb")),
    ("not UTF-8: a continuation first", "str", text(b"\x80")),
    ("not UTF-8: a surrogate", "str", text(b"\xed\xa0\x80")),
    ("not UTF-8: two bytes for one", "str", text(b"\xc1\xbf")),
    ("not UTF-8: three bytes for two", "str", text(b"\xe0\x9f\xbf")),
    ("not UTF-8: four bytes for three", "str", text(b"\xf0\x8f\xbf\xbf")),
    ("not UTF-8: past U+10FFFF", "str", text(b"\xf4\x90\x80\x80")),
    ("not UTF-8: cut short", "str", text(b"\xe2\x82")),
    ("not UTF-8: a continuation missing", "str", text(b"\xe2\x82A")),
    ("a str longer than what is left", "str", word(5) + b"abc"),
    ("a str longer than the room", "str", word(5000) + b"abc"),
    ("nothing at all", "str", b""),
    ("half a word", "panic i64[3]", b"\x03\x00\x00\x00"),
    ("a count that is not N", "panic i64[3]", word(2) + word(1) + word(2)),
    ("a count past what is there", "panic i64[3]", word(3) + word(1) + word(2)),
    ("bytes left over", "panic i64[3]", word(3) + word(1) + word(2) + word(3) + word(0)),
    ("an i32 past its type", "Point", word(2147483648) + word(0) + word(0)),
    ("an i32 below its type", "Point", word(-2147483649) + word(0) + word(0)),
    ("a bool that is 2", "Point", word(1) + word(2) + word(2)),
    ("a u8 past its type", "Named", text("a") + word(0) + word(0) + word(0) + word(3) + word(256) + word(0) + word(0) + word(0)),
    ("a u8 that is negative", "Named", text("a") + word(0) + word(0) + word(0) + word(3) + word(-1) + word(0) + word(0) + word(0)),
    ("a field past its range", "Named", text("a") + word(0) + word(0) + word(0) + word(3) + word(0) + word(0) + word(0) + word(10)),
    ("a field below its range", "Named", text("a") + word(0) + word(0) + word(0) + word(3) + word(0) + word(0) + word(0) + word(-1)),
    ("a str in a struct not UTF-8", "Named", text(b"\xff") + word(0) + word(0) + word(0) + word(3) + word(0) + word(0) + word(0) + word(0)),
    ("a case number past the cases", "Shape", word(3)),
    ("a negative case number", "Shape", word(-1)),
    ("a case without its payload", "Shape", word(1) + word(3)),
    ("an err that is not UTF-8", "result<panic i64, str>", word(1) + text(b"\xc0\x80")),
    ("a result case past err", "result<panic i64, str>", word(2) + word(0)),
    ("a none with more after it", "option<panic i64>", word(1) + word(0)),
    ("an array of str one short", "str[2]", word(2) + text("one")),
]


def build(folder, name, source):
    path = os.path.join(folder, name + ".fahr")
    with open(path, "w") as f:
        f.write(source)
    r = subprocess.run([LAUNCHER, "asm", path], capture_output=True, text=True, cwd=folder)
    if r.returncode != 0:
        bad.append(f"{name}: frc asm exit {r.returncode}:\n{r.stdout[:2000]}{r.stderr[:2000]}")
        return None
    asm = os.path.join(folder, name + ".nfahr")
    with open(asm, "w") as f:
        f.write(r.stdout)
    nfb = os.path.join(folder, name + ".nfb")
    r = subprocess.run([os.path.join(TOOLS, "nfas"), asm, "-o", nfb], capture_output=True, text=True)
    if r.returncode != 0:
        bad.append(f"{name}: nfas exit {r.returncode}:\n{r.stdout}{r.stderr}")
        return None
    return nfb


def run(runner, nfb, answers):
    args = [f"{k}={v.hex()}:{w}" for k, (v, w) in answers.items()]
    r = subprocess.run([runner, nfb] + args, capture_output=True, text=True, timeout=120)
    if r.returncode != 0:
        bad.append(f"{os.path.basename(nfb)}: the host exited {r.returncode}:\n{r.stdout}{r.stderr}")
    return r.stdout


if "--no-build" not in sys.argv:
    check_frc.build()
if not (os.path.exists(LIB) and shutil.which(CC) is not None and os.path.exists(os.path.join(TOOLS, "nfas"))):
    print(f"check_host: no {LIB}, no nfas in {TOOLS} or no C compiler, so nothing is run; make lib in nanoFahr builds the library")
    sys.exit(0)

d = tempfile.mkdtemp(prefix="check_host.")
runner = os.path.join(d, "runner")
with open(os.path.join(d, "runner.c"), "w") as f:
    f.write(RUNNER)
r = subprocess.run([CC, "-std=c11", "-Wall", "-Wextra", "-Werror", "-g", "-fsanitize=address,undefined", "-fno-sanitize-recover=all",
                    "-I", HEADER_DIR, os.path.join(d, "runner.c"), LIB, "-lpthread", "-o", runner], capture_output=True, text=True)
if r.returncode != 0:
    print(f"check_host: the host does not compile:\n{r.stderr}")
    sys.exit(1)

nfb = build(d, "good", GOOD)
if nfb:
    answers = {k: (v, 0) for k, v in GOOD_ANSWERS.items()}
    answers["47:0"] = (b"", struct.unpack("<Q", struct.pack("<d", 2.5))[0])
    answers["51:0"] = (b"", 200)
    out = run(runner, nfb, answers)
    if out != GOOD_WANT:
        bad.append(f"good: got\n{out}want\n{GOOD_WANT}")

for i, (label, type_, answer) in enumerate(WRONG):
    source = TYPES + f"""
host {type_} get(panic i64 which) = 40;

ngc panic i64 main() {{
    print("before\\n");
    {type_} v = get(0);
    print("after\\n");
    ret 0;
}}
"""
    nfb = build(d, f"wrong{i}", source)
    if nfb:
        out = run(runner, nfb, {"40:0": (answer, 0)})
        if out != f"before\n[halt {FAULT}]\n":
            bad.append(f"{label}: got {out!r}, want a halt with {FAULT} after before")

shutil.rmtree(d)
if bad:
    print("check_host:\n" + "\n".join(bad))
    sys.exit(1)
print(f"check_host: every type a host gives back, and {len(WRONG)} wrong answers each halting with {FAULT}")
