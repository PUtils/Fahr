#!/usr/bin/env python3
"""Checks frc bind for C: binds small modules, builds the glue with a C program against nanoFahr's libnfvm.a, and runs it. Each type
that crosses, both ways and at the ends of its range; a refused argument and a refused requires; an Undefined result; a module's globals
kept between calls, and reset; a capability not granted, then granted; a host handler that calls back in; a program that ends; out of
fuel and resume; a closed module and one opened before fahr_clear; the bytes layer, with short, long and random input under the address
sanitizer; the manifest; and what frc bind refuses. Builds frc first, unless --no-build.

MFAHR is where microFahr's nfas is, and NANOFAHR where nanoFahr is; otherwise each is looked for next to this repository. The C part
needs a C compiler and nanoFahr's build/libnfvm.a (make lib there), and is skipped, saying so, without them.

usage: check_bind.py [--no-build]
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile

import check_frc

ROOT = check_frc.ROOT
LAUNCHER = os.path.join(ROOT, "frc", "frc")
NANOFAHR = os.environ.get("NANOFAHR", os.path.join(ROOT, "..", "nanoFahr"))
LIB = os.path.join(NANOFAHR, "build", "libnfvm.a")
HEADER_DIR = os.path.join(NANOFAHR, "hol", "vm", "rt")
CC = os.environ.get("CC", "cc")
bad = []

CALC = """\
ngc panic i64 add(panic i64 in 0..1000 a, panic i64 in 0..1000 b)
    requires a < 500
{
    ret a + b;
}

ngc clamp i16 sat(clamp i16 x, panic u8 y) {
    ret x + (y as clamp i16);
}

ngc f64 half(f64 x) {
    ret x / 2.0;
}

ngc bool big(panic u64 x) {
    ret x > 10;
}

ngc panic i64 twice(panic i64 x) {
    ret x * 2;
}

ngc modulo u32 low(modulo u64 x, modulo i8 k) {
    ret (x as modulo u32) + (k as modulo u32);
}

ngc panic i64 helper(panic i64 x) {
    ret x;
}
"""

CALC_IFAHR = """\
ngc panic i64 add(panic i64 in 0..1000 a, panic i64 in 0..1000 b);
ngc clamp i16 sat(clamp i16 x, panic u8 y);
ngc f64 half(f64 x);
ngc bool big(panic u64 x);
ngc panic i64 twice(panic i64 x);
ngc modulo u32 low(modulo u64 x, modulo i8 k);
"""

CALC_C = r"""
#include <stdio.h>
#include <string.h>
#include "calc.h"

int main(void) {
    calc_module *m;
    fahr_options o = fahr_defaults();
    fahr_status s = calc_open(&o, &m);
    int64_t r = 0;
    int16_t q = 0;
    double h = 0;
    bool b = false;
    uint32_t u = 0;
    printf("open %d\n", s);
    s = calc_add(m, 2, 3, &r); printf("add %d %lld\n", s, (long long)r);
    s = calc_add(m, 499, 999, &r); printf("add_ends %d %lld\n", s, (long long)r);
    s = calc_add(m, 500, 3, &r); printf("add_requires %d %u\n", s, calc_error(m)->param);
    s = calc_add(m, 2, 1000, &r); printf("add_range %d %u\n", s, calc_error(m)->param);
    s = calc_add(m, -1, 0, &r); printf("add_below %d %u\n", s, calc_error(m)->param);
    s = calc_sat(m, 32760, 200, &q); printf("sat_top %d %d\n", s, q);
    s = calc_sat(m, -32768, 0, &q); printf("sat_bottom %d %d\n", s, q);
    s = calc_half(m, 5.0, &h); printf("half %d %.17g\n", s, h);
    s = calc_half(m, -0.0, &h); printf("half_negzero %d %d\n", s, h == 0 && 1 / h < 0);
    s = calc_big(m, 11, &b); printf("big %d %d\n", s, b);
    s = calc_big(m, 10, &b); printf("big_no %d %d\n", s, b);
    s = calc_big(m, 18446744073709551615ULL, &b); printf("big_max %d %d\n", s, b);
    s = calc_twice(m, 21, &r); printf("twice %d %lld\n", s, (long long)r);
    s = calc_twice(m, INT64_MIN, &r); printf("twice_undefined %d\n", s);
    s = calc_low(m, 0x1FFFFFFFFULL, -1, &u); printf("low %d %u\n", s, u);
    /* The bytes layer */
    uint8_t in[4200], out[64];
    size_t len = 0;
    memset(in, 0, sizeof in);
    fahr_put64(in, 7); fahr_put64(in + 8, 8);
    s = fahr_call(calc_base(m), 1, in, 16, out, sizeof out, &len); printf("bytes %d %zu %lld\n", s, len, (long long)fahr_get64(out));
    s = fahr_call(calc_base(m), 1, in, 8, out, sizeof out, &len); printf("bytes_short %d\n", s);
    s = fahr_call(calc_base(m), 1, in, 24, out, sizeof out, &len); printf("bytes_long %d\n", s);
    s = fahr_call(calc_base(m), 0, in, 16, out, sizeof out, &len); printf("bytes_export0 %d\n", s);
    s = fahr_call(calc_base(m), 99, in, 16, out, sizeof out, &len); printf("bytes_export99 %d\n", s);
    s = fahr_call(calc_base(m), 1, in, 16, out, 4, &len); printf("bytes_small_out %d\n", s);
    /* Random words to every export: each ends with a status, and nothing is read or written past a buffer */
    unsigned long long seed = 88172645463325252ULL;
    int odd = 0;
    for (int i = 0; i < 3000; i++) {
        seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17;
        uint32_t e = 1 + (uint32_t)(seed % 6);
        for (int w = 0; w < 2; w++) {
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17;
            fahr_put64(in + 8 * w, seed);
        }
        size_t n = e == 3 || e == 4 || e == 5 ? 8 : 16;
        s = fahr_call(calc_base(m), e, in, n, out, (size_t)(seed % 12), &len);
        if (s != FAHR_OK && s != FAHR_REFUSED && s != FAHR_UNDEFINED && s != FAHR_TOO_LARGE) odd++;
    }
    printf("random %d\n", odd);
    s = calc_add(m, 2, 3, &r); printf("after_random %d %lld\n", s, (long long)r);
    calc_close(m);
    s = calc_add(m, 2, 3, &r); printf("closed %d\n", s);
    calc_module *n2;
    s = calc_open(&o, &n2);
    fahr_clear();
    s = calc_add(n2, 2, 3, &r); printf("stale %d\n", s);
    s = calc_open(&o, &n2); printf("reopen %d\n", s);
    s = calc_add(n2, 2, 3, &r); printf("add_again %d %lld\n", s, (long long)r);
    return 0;
}
"""

CALC_WANT = {
    "open": "0", "add": "0 5", "add_ends": "0 1498", "add_requires": "3 2", "add_range": "3 1", "add_below": "3 0",
    "sat_top": "0 32767", "sat_bottom": "0 -32768", "half": "0 2.5", "half_negzero": "0 1", "big": "0 1", "big_no": "0 0",
    "big_max": "0 1", "twice": "0 42", "twice_undefined": "1", "low": "0 4294967294",
    "bytes": "0 8 15", "bytes_short": "15", "bytes_long": "15", "bytes_export0": "13", "bytes_export99": "13", "bytes_small_out": "8",
    "random": "0", "after_random": "0 5", "closed": "11", "stale": "10", "reopen": "0", "add_again": "0 5",
}

COUNTER = """\
host void print(read modulo u8[] text) = 1;

global {
    ngc clamp i64 count = 0;
}

ngc clamp i64 bump(clamp i64 by) {
    count = count + by;
    ret count;
}

ngc void hello() {
    print("hi\\n");
}

ngc panic i64 stop(panic i64 in 0..10 x) {
    assert x > 5;
    ret x;
}

ngc panic i64 spin(panic i64 in 0..1000000 n) {
    panic i64 in 0..1000001 t = 0;
    for (panic i64 i = 0; i < n; i++) {
        t = i + 1;
    }
    ret t;
}
"""

COUNTER_C = r"""
#include <stdio.h>
#include "counter.h"

static counter_module *again;
static int printed;

static uint64_t my_print(void *ctx, uint32_t cap, uint64_t arg, const uint8_t *in, uint64_t in_len, uint8_t *out,
                         uint64_t out_limit, uint64_t *out_len) {
    int64_t r;
    (void)ctx; (void)arg; (void)out; (void)out_limit;
    printed = cap == 1 && in_len == 3 && in[0] == 'h' && in[1] == 'i';
    *out_len = 0;
    printf("reenter %d\n", counter_bump(again, 1, &r));
    return 0;
}

int main(void) {
    counter_module *m, *n;
    fahr_options o = fahr_defaults();
    int64_t r = 0;
    fahr_status s = counter_open(&o, &m);
    printf("open %d\n", s);
    counter_bump(m, 5, &r);
    s = counter_bump(m, 7, &r); printf("kept %d %lld\n", s, (long long)r);
    s = counter_hello(m); printf("ungranted %d %u\n", s, counter_error(m)->cap);
    s = counter_stop(m, 3, &r); printf("ended %d %llu\n", s, (unsigned long long)counter_error(m)->code);
    s = counter_stop(m, 7, &r); printf("stop %d %lld\n", s, (long long)r);
    s = counter_reset(m); counter_bump(m, 1, &r); printf("reset %d %lld\n", s, (long long)r);
    fahr_set_fuel(counter_base(m), 50);
    s = counter_spin(m, 1000, &r); printf("fuel %d\n", s);
    int tries = 0;
    while (s == FAHR_OUT_OF_FUEL && tries < 10000) { s = counter_resume(m, 50); tries++; }
    printf("resumed %d %lld %d\n", s, (long long)r, tries > 1);
    s = counter_resume(m, 50); printf("nothing %d\n", s);
    fahr_grant(&o, 1, my_print, NULL);
    s = counter_open(&o, &n);
    again = n;
    s = counter_hello(n); printf("granted %d %d\n", s, printed);
    return 0;
}
"""

COUNTER_WANT = {
    "open": "0", "kept": "0 12", "ungranted": "5 1", "ended": "7 126", "stop": "0 7", "reset": "0 1", "fuel": "4",
    "resumed": "0 1000 1", "nothing": "14", "reenter": "9", "granted": "0 1",
}


def bind(folder, name, *extra):
    return subprocess.run([LAUNCHER, "bind", os.path.join(folder, name), *extra], capture_output=True, text=True, timeout=600)


def project(files):
    d = tempfile.mkdtemp()
    with open(os.path.join(d, "fahr.config"), "w") as f:
        f.write("underentry print 70;\n")
    for n, text in files.items():
        with open(os.path.join(d, n), "w") as f:
            f.write(text)
    return d


def compare(label, out, want):
    got = {}
    for line in out.splitlines():
        k, _, v = line.partition(" ")
        got[k] = v
    for k, v in want.items():
        if got.get(k) != v:
            bad.append(f"{label}: {k}: got {got.get(k)!r}, want {v!r}")


def run_c(label, d, prefix, c_text, want):
    with open(os.path.join(d, "main.c"), "w") as f:
        f.write(c_text)
    exe = os.path.join(d, "main")
    cmd = [CC, "-std=c11", "-Wall", "-Wextra", "-Werror", "-g", "-fsanitize=address,undefined", "-fno-sanitize-recover=all",
           "-I", os.path.join(d, "out"), "-I", HEADER_DIR, os.path.join(d, "main.c"), os.path.join(d, "out", prefix + ".c"),
           os.path.join(d, "out", "fahr_rt.c"), LIB, "-lpthread", "-o", exe]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        bad.append(f"{label}: the glue does not compile:\n{r.stderr}")
        return
    r = subprocess.run([exe], capture_output=True, text=True, timeout=300)
    if r.returncode != 0:
        bad.append(f"{label}: exited {r.returncode}:\n{r.stdout}{r.stderr}")
    compare(label, r.stdout, want)


if "--no-build" not in sys.argv:
    check_frc.build()
c_ok = os.path.exists(LIB) and shutil.which(CC) is not None
if not c_ok:
    print(f"check_bind: no {LIB} or no C compiler, so the C part is skipped; make lib in nanoFahr builds the library")

# calc: the interface says which functions; helper is left out
d = project({"calc.fahr": CALC, "calc.ifahr": CALC_IFAHR})
os.makedirs(os.path.join(d, "out"))
r = bind(d, "calc.fahr", "-o", os.path.join(d, "out"))
if r.returncode != 0:
    bad.append(f"bind calc: exit {r.returncode}: {r.stdout}{r.stderr}")
else:
    for f in ["calc.h", "calc.c", "fahr_rt.h", "fahr_rt.c", "calc.bind.json"]:
        if not os.path.exists(os.path.join(d, "out", f)):
            bad.append(f"bind calc: no {f}")
    if any(n.startswith(".frcbind") for n in os.listdir(d)):
        bad.append("bind calc: left its bind form behind")
    h = open(os.path.join(d, "out", "calc.h")).read()
    if "calc_helper" in h:
        bad.append("bind calc: bound helper, which the interface leaves out")
    if "fahr_status calc_add(calc_module *fahr_self, int64_t a, int64_t b, int64_t *out);" not in h:
        bad.append("bind calc: calc_add's C signature is not as expected")
    lines = [json.loads(l) for l in open(os.path.join(d, "out", "calc.bind.json"))]
    if lines[0].get("what") != "module" or lines[0].get("exports") != 6 or lines[0].get("bind_cap") != 32:
        bad.append(f"bind calc: manifest head {lines[0]}")
    add = [l for l in lines if l.get("name") == "add"]
    if not add or add[0]["requires"] != ["a < 500"] or add[0]["in_bytes"] != 16 or add[0]["result"]["undefined"] is not True:
        bad.append(f"bind calc: manifest add {add}")
    if c_ok:
        run_c("calc", d, "calc", CALC_C, CALC_WANT)
shutil.rmtree(d)

# counter: --export, a global, a host call, assert, a long loop
d = project({"counter.fahr": COUNTER})
os.makedirs(os.path.join(d, "out"))
r = bind(d, "counter.fahr", "--export", "bump,hello,stop,spin", "-o", os.path.join(d, "out"))
if r.returncode != 0:
    bad.append(f"bind counter: exit {r.returncode}: {r.stdout}{r.stderr}")
else:
    if '#define COUNTER_CAPABILITIES "1"' not in open(os.path.join(d, "out", "counter.h")).read():
        bad.append("bind counter: the header does not list capability 1")
    if c_ok:
        run_c("counter", d, "counter", COUNTER_C, COUNTER_WANT)
shutil.rmtree(d)

# What is refused, and why
REFUSED = [
    ("a str", "ngc panic i64 f(read str s) { ret 0; }\n", "f", "cannot be bound yet"),
    ("an array", "ngc panic i64 f(read panic i64[] a) { ret 0; }\n", "f", "cannot be bound yet"),
    ("edit", "ngc void f(edit panic i64 a) { a = 1; }\n", "f", "lent to edit"),
    ("a struct result", "struct P { panic i64 x; }\nngc P f() { P p = 0; ret p; }\n", "f", "cannot be bound yet"),
    ("a main", "ngc panic i64 f() { ret 0; }\nngc panic i64 main() { ret 0; }\n", "f", "has a main"),
    ("no such function", "ngc panic i64 f() { ret 0; }\n", "g", "has no function g"),
    ("a requires frc cannot show", "ngc panic i64 f(panic i64 in 0..9 a, panic i64 in 0..9 b)\n    requires a < b\n{ ret 0; }\n", "f",
     "does not build"),
]
for label, src, export, want in REFUSED:
    d = project({"m.fahr": src})
    r = bind(d, "m.fahr", "--export", export, "-o", d)
    if r.returncode == 0 or want not in r.stderr:
        bad.append(f"refuse {label}: exit {r.returncode}, stderr {r.stderr!r}")
    if any(n.startswith(".frcbind") for n in os.listdir(d)):
        bad.append(f"refuse {label}: left its bind form behind")
    shutil.rmtree(d)

d = project({"m.fahr": "ngc panic i64 f() { ret 0; }\n"})
r = bind(d, "m.fahr")
if r.returncode == 0 or "no interface" not in r.stderr:
    bad.append(f"no interface: exit {r.returncode}, stderr {r.stderr!r}")
r = bind(d, "m.fahr", "--export", "f", "--prefix", "9x")
if r.returncode == 0 or "cannot start a C name" not in r.stderr:
    bad.append(f"bad prefix: exit {r.returncode}, stderr {r.stderr!r}")
r = bind(d, "m.fahr", "--export", "f", "--lang", "cobol")
if r.returncode == 0 or "no binding for cobol" not in r.stderr:
    bad.append(f"bad lang: exit {r.returncode}, stderr {r.stderr!r}")
shutil.rmtree(d)

if bad:
    print("\n".join(bad))
    sys.exit(1)
print("frc bind: every check passed" + ("" if c_ok else ", but the C part was skipped"))
