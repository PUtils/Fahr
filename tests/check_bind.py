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

ARR = """\
ngc panic i64 sum4(read panic i32[4] xs) {
    panic i64 s = 0;
    for (panic i32 x in xs) {
        s = s + x as i64;
    }
    ret s;
}

ngc void double3(edit panic i64[3] xs) {
    for (panic i64 i = 0; i < 3; i++) {
        xs[i] = xs[i] * 2;
    }
}

ngc bool any2(bool[2] bs) {
    if (bs[0]) {
        ret true;
    }
    ret bs[1];
}

ngc f64 mix(f64[2] a, panic i64 in 0..10 k, edit modulo u8[3] b) {
    for (panic i64 i = 0; i < 3; i++) {
        b[i] = b[i] + (k as modulo u8);
    }
    ret a[0] + a[1];
}
"""

ARR_C = r"""
#include <stdio.h>
#include <string.h>
#include "arr.h"

int main(void) {
    arr_module *m;
    fahr_options o = fahr_defaults();
    fahr_status s = arr_open(&o, &m);
    int64_t r = 0;
    bool b = false;
    double h = 0;
    printf("open %d\n", s);
    int32_t a[4] = {1, -2, 30, 2147483647};
    s = arr_sum4(m, a, &r); printf("sum4 %d %lld\n", s, (long long)r);
    int64_t d[3] = {5, -7, 100};
    s = arr_double3(m, d); printf("double3 %d %lld %lld %lld\n", s, (long long)d[0], (long long)d[1], (long long)d[2]);
    int64_t big[3] = {1, INT64_MAX, 3};
    s = arr_double3(m, big); printf("double3_undefined %d %lld %lld\n", s, (long long)big[0], (long long)big[1]);
    bool bs[2] = {false, true};
    s = arr_any2(m, bs, &b); printf("any2 %d %d\n", s, b);
    double fa[2] = {1.5, 2.25};
    uint8_t ub[3] = {1, 254, 7};
    s = arr_mix(m, fa, 3, ub, &h); printf("mix %d %.17g %u %u %u\n", s, h, ub[0], ub[1], ub[2]);
    s = arr_mix(m, fa, 11, ub, &h); printf("mix_range %d %u %u\n", s, arr_error(m)->param, ub[0]);
    s = arr_sum4(m, NULL, &r); printf("null %d\n", s);
    /* The bytes layer: a wrong count, an element out of its type, and a short input */
    uint8_t in[64], out[64];
    size_t len = 0;
    memset(in, 0, sizeof in);
    fahr_put64(in, 3);
    s = fahr_call(arr_base(m), 1, in, 40, out, sizeof out, &len); printf("bytes_count %d %u\n", s, arr_error(m)->param);
    fahr_put64(in, 4); fahr_put64(in + 16, 2147483648ULL);
    s = fahr_call(arr_base(m), 1, in, 40, out, sizeof out, &len); printf("bytes_element %d %u\n", s, arr_error(m)->param);
    s = fahr_call(arr_base(m), 1, in, 32, out, sizeof out, &len); printf("bytes_short %d\n", s);
    memset(in, 0, sizeof in);
    fahr_put64(in, 2); fahr_put64(in + 24, 4); fahr_put64(in + 32, 3); fahr_put64(in + 40, 256);
    s = fahr_call(arr_base(m), 4, in, 64, out, sizeof out, &len); printf("bytes_u8 %d %u\n", s, arr_error(m)->param);
    fahr_put64(in + 40, 9);
    s = fahr_call(arr_base(m), 4, in, 64, out, sizeof out, &len);
    printf("bytes_mix %d %zu %llu %llu\n", s, len, (unsigned long long)fahr_get64(out + 8), (unsigned long long)fahr_get64(out + 16));
    return 0;
}
"""

ARR_WANT = {
    "open": "0", "sum4": "0 2147483676", "double3": "0 10 -14 200", "double3_undefined": "1 1 9223372036854775807", "any2": "0 1",
    "mix": "0 3.75 4 1 10", "mix_range": "3 1 4", "null": "15", "bytes_count": "3 0", "bytes_element": "3 0", "bytes_short": "15",
    "bytes_u8": "3 2", "bytes_mix": "0 40 3 13",
}

TEXT = """\
ngc panic i64 size(read str s) {
    ret s.len;
}

ngc str shout(read str s) {
    ret s.upper() + "!";
}

ngc str grow(panic i64 in 0..20000 n) {
    ret "abcd".repeat(n);
}

ngc panic i64 total(read panic i32[] xs) {
    panic i64 t = 0;
    for (panic i32 x in xs) {
        t = t + x as i64;
    }
    ret t;
}

ngc void bump(edit panic i64[] xs) {
    for (panic i64 i = 0; i < xs.len; i++) {
        xs[i] = xs[i] + 1;
    }
}

ngc panic i64 mixed(read str a, panic u8 k, read modulo u8[] b, read str c) {
    ret a.len * 100 + (k as i64) * 10 + b.len + c.len;
}
"""

TEXT_C = r"""
#include <stdio.h>
#include <string.h>
#include "text.h"

int main(void) {
    text_module *m;
    fahr_options o = fahr_defaults();
    fahr_status s = text_open(&o, &m);
    int64_t r = 0;
    fahr_str t = {0};
    printf("open %d\n", s);
    s = text_size(m, "h\xc3\xa9llo", 6, &r); printf("size %d %lld\n", s, (long long)r);
    s = text_size(m, "a\0b", 3, &r); printf("size_nul %d %lld\n", s, (long long)r);
    s = text_size(m, "", 0, &r); printf("size_empty %d %lld\n", s, (long long)r);
    s = text_size(m, NULL, 0, &r); printf("size_null_empty %d %lld\n", s, (long long)r);
    s = text_size(m, NULL, 1, &r); printf("size_null %d\n", s);
    /* Not UTF-8: a byte no code point starts with, a surrogate, a long form, one past U+10FFFF, a code point cut short */
    s = text_size(m, "\xff", 1, &r); printf("bad_byte %d %u\n", s, text_error(m)->param);
    s = text_size(m, "\xed\xa0\x80", 3, &r); printf("bad_surrogate %d\n", s);
    s = text_size(m, "\xc0\x80", 2, &r); printf("bad_long %d\n", s);
    s = text_size(m, "\xf4\x90\x80\x80", 4, &r); printf("bad_past %d\n", s);
    s = text_size(m, "\xe2\x82", 2, &r); printf("bad_cut %d\n", s);
    s = text_size(m, "\xf0\x9f\x98\x80", 4, &r); printf("good_four %d %lld\n", s, (long long)r);
    static char big[5000];
    memset(big, 'a', sizeof big);
    s = text_size(m, big, 4080, &r); printf("size_most %d %lld\n", s, (long long)r);
    s = text_size(m, big, 4081, &r); printf("size_past %d\n", s);
    s = text_shout(m, "stra\xc3\x9f" "e \xf0\x9f\x98\x80", 12, &t);
    printf("shout %d %zu %d\n", s, t.len, s == 0 && strcmp(t.data, "STRASSE \xf0\x9f\x98\x80!") == 0);
    fahr_free(t.data);
    t.data = NULL;
    s = text_grow(m, 3, &t); printf("grow %d %zu %d\n", s, t.len, s == 0 && strcmp(t.data, "abcdabcdabcd") == 0);
    fahr_free(t.data);
    t.data = NULL;
    s = text_grow(m, 0, &t); printf("grow_empty %d %zu %d\n", s, t.len, s == 0 && t.data[0] == 0);
    fahr_free(t.data);
    t.data = NULL;
    s = text_grow(m, 19999, &t); printf("grow_large %d\n", s);
    int32_t xs[5] = {1, 2, 3, -4, 2147483647};
    s = text_total(m, xs, 5, &r); printf("total %d %lld\n", s, (long long)r);
    s = text_total(m, NULL, 0, &r); printf("total_empty %d %lld\n", s, (long long)r);
    s = text_total(m, NULL, 1, &r); printf("total_null %d\n", s);
    static int32_t many[511];
    for (int i = 0; i < 511; i++) many[i] = i;
    s = text_total(m, many, 510, &r); printf("total_most %d %lld\n", s, (long long)r);
    s = text_total(m, many, 511, &r); printf("total_past %d\n", s);
    int64_t ys[3] = {10, -1, 41};
    s = text_bump(m, ys, 3); printf("bump %d %lld %lld %lld\n", s, (long long)ys[0], (long long)ys[1], (long long)ys[2]);
    int64_t zs[2] = {1, INT64_MAX};
    s = text_bump(m, zs, 2); printf("bump_undefined %d %lld %lld\n", s, (long long)zs[0], (long long)zs[1]);
    uint8_t bs[4] = {1, 2, 3, 4};
    s = text_mixed(m, "ab", 2, 7, bs, 4, "xyz", 3, &r); printf("mixed %d %lld\n", s, (long long)r);
    s = text_mixed(m, "ab", 2, 7, bs, 4, "\x80", 1, &r); printf("mixed_bad %d %u\n", s, text_error(m)->param);
    /* The bytes layer: a str longer than what is left, a count past it, an element out of its type, an input past the room */
    uint8_t in[4100], out[64];
    size_t len = 0;
    memset(in, 0, sizeof in);
    fahr_put64(in, 30); memcpy(in + 8, "abc", 3);
    s = fahr_call(text_base(m), 1, in, 11, out, sizeof out, &len); printf("bytes_str_short %d %u\n", s, text_error(m)->param);
    fahr_put64(in, 3);
    s = fahr_call(text_base(m), 1, in, 11, out, sizeof out, &len); printf("bytes_str %d %lld\n", s, (long long)fahr_get64(out));
    s = fahr_call(text_base(m), 1, in, 12, out, sizeof out, &len); printf("bytes_str_long %d\n", s);
    fahr_put64(in, 4); fahr_put64(in + 8, 1);
    s = fahr_call(text_base(m), 4, in, 16, out, sizeof out, &len); printf("bytes_list_short %d %u\n", s, text_error(m)->param);
    fahr_put64(in, 511);
    s = fahr_call(text_base(m), 4, in, 4088, out, sizeof out, &len); printf("bytes_list_count %d\n", s);
    fahr_put64(in, 1); fahr_put64(in + 8, 2147483648ULL);
    s = fahr_call(text_base(m), 4, in, 16, out, sizeof out, &len); printf("bytes_list_element %d\n", s);
    s = fahr_call(text_base(m), 4, in, 4089, out, sizeof out, &len); printf("bytes_past_room %d\n", s);
    s = fahr_call(text_base(m), 4, in, 0, out, sizeof out, &len); printf("bytes_nothing %d\n", s);
    /* Random inputs of random lengths to every export: each ends with a status, and nothing is read or written past a buffer */
    static uint8_t rout[70000];
    unsigned long long seed = 88172645463325252ULL;
    int odd = 0;
    for (int i = 0; i < 2000; i++) {
        seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17;
        uint32_t e = 1 + (uint32_t)(seed % 6);
        size_t n = (size_t)(seed >> 8) % 48;
        for (size_t w = 0; w < n; w++) {
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17;
            in[w] = (uint8_t)(seed % 3 == 0 ? seed >> 20 : (seed >> 20) % 6);
        }
        s = fahr_call(text_base(m), e, in, n, rout, sizeof rout, &len);
        if (s != FAHR_OK && s != FAHR_REFUSED && s != FAHR_UNDEFINED && s != FAHR_TOO_LARGE) odd++;
    }
    printf("random %d\n", odd);
    s = text_size(m, "abc", 3, &r); printf("after_random %d %lld\n", s, (long long)r);
    return 0;
}
"""

TEXT_WANT = {
    "open": "0", "size": "0 6", "size_nul": "0 3", "size_empty": "0 0", "size_null_empty": "0 0", "size_null": "15", "bad_byte": "3 0",
    "bad_surrogate": "3", "bad_long": "3", "bad_past": "3", "bad_cut": "3", "good_four": "0 4", "size_most": "0 4080", "size_past": "8",
    "shout": "0 13 1", "grow": "0 12 1", "grow_empty": "0 0 1", "grow_large": "8", "total": "0 2147483649", "total_empty": "0 0",
    "total_null": "15", "total_most": "0 129795", "total_past": "8", "bump": "0 11 0 42", "bump_undefined": "1 1 9223372036854775807",
    "mixed": "0 277", "mixed_bad": "3 3", "bytes_str_short": "3 0", "bytes_str": "0 3", "bytes_str_long": "15", "bytes_list_short": "3 0",
    "bytes_list_count": "3", "bytes_list_element": "3", "bytes_past_room": "8", "bytes_nothing": "3", "random": "0", "after_random": "0 3",
}


SHAPES = """\
struct Point {
    panic i32 x;
    panic i32 y;
    bool seen;
}

struct Named {
    str name;
    Point at;
    panic u8[3] rgb;
}

enum Shape {
    circle(panic i64 r),
    rect(panic i64 w, panic i64 h),
    empty
}

enum Color { red, green, blue }

enum Http : u16 { ok = 200, not_found = 404 }

ngc Point flip(Point p) {
    Point q = p;
    q.x = p.y;
    q.y = p.x;
    q.seen = not p.seen;
    ret q;
}

ngc panic i64 area(read Shape s) {
    ret match (s) {
        circle c => 3 * c.r * c.r,
        rect q => q.w * q.h,
        empty => 0,
    };
}

ngc Shape grow(read Shape s, panic i64 k) {
    ret match (s) {
        circle c => Shape.circle(c.r * k),
        rect q => Shape.rect(q.w * k, q.h),
        empty => Shape.empty,
    };
}

ngc Named greet(read Named n) {
    Named m = n;
    m.rgb[0] = n.rgb[2];
    ret m;
}

ngc result<panic i64, str> measure(read str s) {
    if (s.len == 0) { ret err("empty"); }
    ret ok(s.len);
}

ngc option<panic i64> half(option<panic i64> o) {
    ret match (o) {
        some v => some(v.value / 2),
        none => none,
    };
}

ngc Point tally(edit panic i64[3] xs) {
    Point p = 0;
    p.x = 7;
    xs[0] = xs[1] + xs[2];
    ret p;
}

ngc Http other(Http h) {
    ret match (h) {
        ok => Http.not_found,
        not_found => Http.ok,
    };
}

ngc Color next(Color c) {
    ret match (c) {
        red => Color.green,
        green => Color.blue,
        blue => Color.red,
    };
}
"""

SHAPES_C = r"""
#include <stdio.h>
#include <string.h>
#include "shapes.h"
int main(void) {
    shapes_module *m;
    uint8_t in[256], out[256];
    size_t len = 0;
    fahr_options o = fahr_defaults();
    fahr_status s = shapes_open(&o, &m);
    printf("open %d\n", s);
    shapes_Point p = {3, -4, true}, q = {0};
    s = shapes_flip(m, &p, &q); printf("flip %d %d %d %d\n", s, q.x, q.y, q.seen);
    shapes_Shape sh = {shapes_Shape_rect, {.rect = {6, 7}}};
    int64_t a = 0;
    s = shapes_area(m, &sh, &a); printf("area %d %lld\n", s, (long long)a);
    sh.which = shapes_Shape_circle; sh.as.circle.r = 2;
    s = shapes_area(m, &sh, &a); printf("area_c %d %lld\n", s, (long long)a);
    sh.which = shapes_Shape_empty;
    s = shapes_area(m, &sh, &a); printf("area_e %d %lld\n", s, (long long)a);
    sh.which = (shapes_Shape_case)7;
    s = shapes_area(m, &sh, &a); printf("area_bad %d\n", s);
    shapes_Shape g = {0};
    sh.which = shapes_Shape_rect; sh.as.rect.w = 5; sh.as.rect.h = 9;
    s = shapes_grow(m, &sh, 3, &g); printf("grow %d %d %lld %lld\n", s, g.which, (long long)g.as.rect.w, (long long)g.as.rect.h);
    sh.which = shapes_Shape_circle; sh.as.circle.r = INT64_MAX;
    s = shapes_grow(m, &sh, 3, &g); printf("grow_undef %d\n", s);
    shapes_Named n = {{(char *)"caf\xc3\xa9", 5}, {1, 2, false}, {10, 20, 30}}, r = {0};
    s = shapes_greet(m, &n, &r); printf("greet %d %.*s %zu %d %d %u %u %u\n", s, (int)r.name.len, r.name.data, r.name.len, r.at.x, r.at.y, r.rgb[0], r.rgb[1], r.rgb[2]);
    shapes_Named_free(&r);
    n.name.data = (char *)"\xff"; n.name.len = 1;
    s = shapes_greet(m, &n, &r); printf("greet_bad %d\n", s);
    shapes_result_i64_str res;
    s = shapes_measure(m, "abc", 3, &res); printf("measure %d %d %lld\n", s, res.ok, (long long)res.as.ok);
    s = shapes_measure(m, "", 0, &res); printf("measure_err %d %d %.*s\n", s, res.ok, (int)res.as.err.len, res.as.err.data);
    shapes_result_i64_str_free(&res);
    shapes_option_i64 oi = {true, 9}, oo = {false, 0};
    s = shapes_half(m, &oi, &oo); printf("half %d %d %lld\n", s, oo.some, (long long)oo.value);
    oi.some = false;
    s = shapes_half(m, &oi, &oo); printf("half_none %d %d\n", s, oo.some);
    shapes_Color c = shapes_Color_blue, d = shapes_Color_blue;
    s = shapes_next(m, &c, &d); printf("next %d %d\n", s, d);
    shapes_Http h = shapes_Http_ok, h2 = shapes_Http_ok;
    s = shapes_other(m, &h, &h2); printf("other %d %d\n", s, (int)h2);
    h = (shapes_Http)201;
    s = shapes_other(m, &h, &h2); printf("other_bad %d\n", s);
    fahr_put64(in, 1);
    s = fahr_call(shapes_base(m), 9, in, 8, out, sizeof out, &len); printf("bytes_http %d %lld\n", s, (long long)fahr_get64(out));
    int64_t xs[3] = {1, 2, 3};
    s = shapes_tally(m, xs, &q); printf("tally %d %d %lld %lld\n", s, q.x, (long long)xs[0], (long long)xs[2]);
    c = (shapes_Color)3;
    s = shapes_next(m, &c, &d); printf("next_bad %d\n", s);
    fahr_put64(in, 3); fahr_put64(in + 8, (uint64_t)(int64_t)-4); fahr_put64(in + 16, 1);
    s = fahr_call(shapes_base(m), 1, in, 24, out, sizeof out, &len); printf("bytes_point %d %zu %lld %lld %lld\n", s, len, (long long)fahr_get64(out), (long long)fahr_get64(out + 8), (long long)fahr_get64(out + 16));
    fahr_put64(in + 16, 2);
    s = fahr_call(shapes_base(m), 1, in, 24, out, sizeof out, &len); printf("bytes_bool %d %u\n", s, shapes_error(m)->param);
    fahr_put64(in + 16, 0); fahr_put64(in, (uint64_t)1 << 31);
    s = fahr_call(shapes_base(m), 1, in, 24, out, sizeof out, &len); printf("bytes_i32 %d %u\n", s, shapes_error(m)->param);
    fahr_put64(in, 3);
    s = fahr_call(shapes_base(m), 1, in, 16, out, sizeof out, &len); printf("bytes_short %d\n", s);
    s = fahr_call(shapes_base(m), 1, in, 32, out, sizeof out, &len); printf("bytes_long %d\n", s);
    fahr_put64(in, 5);
    s = fahr_call(shapes_base(m), 2, in, 8, out, sizeof out, &len); printf("bytes_tag %d\n", s);
    fahr_put64(in, 1); fahr_put64(in + 8, 6);
    s = fahr_call(shapes_base(m), 2, in, 16, out, sizeof out, &len); printf("bytes_case_short %d\n", s);
    fahr_put64(in + 16, 7);
    s = fahr_call(shapes_base(m), 2, in, 24, out, sizeof out, &len); printf("bytes_case %d %lld\n", s, (long long)fahr_get64(out));
    fahr_put64(in, 2);
    s = fahr_call(shapes_base(m), 2, in, 8, out, sizeof out, &len); printf("bytes_empty %d %lld\n", s, (long long)fahr_get64(out));
    fahr_put64(in, 1); fahr_put64(in + 8, 3); memcpy(in + 16, "abc", 3); fahr_put64(in + 19, 0); fahr_put64(in + 27, 0); fahr_put64(in + 35, 0);
    fahr_put64(in + 43, 3); fahr_put64(in + 51, 1); fahr_put64(in + 59, 2); fahr_put64(in + 67, 256);
    s = fahr_call(shapes_base(m), 4, in, 75, out, sizeof out, &len); printf("bytes_u8 %d\n", s);
    fahr_put64(in + 43, 2);
    s = fahr_call(shapes_base(m), 4, in, 75, out, sizeof out, &len); printf("bytes_count %d\n", s);
    shapes_close(m);
    fahr_clear();
    return 0;
}
"""

SHAPES_WANT = {
    "open": "0", "flip": "0 -4 3 0", "area": "0 42", "area_c": "0 12", "area_e": "0 0", "area_bad": "15", "grow": "0 1 15 9",
    "grow_undef": "1", "greet": "0 caf\u00e9 5 1 2 30 20 30", "greet_bad": "3", "measure": "0 1 3", "measure_err": "0 0 empty",
    "half": "0 1 4", "half_none": "0 0", "next": "0 0", "next_bad": "15", "bytes_point": "0 24 -4 3 0", "bytes_bool": "3 0",
    "bytes_i32": "3 0", "bytes_short": "3", "bytes_long": "15", "bytes_tag": "3", "bytes_case_short": "3", "bytes_case": "0 42",
    "bytes_empty": "0 0", "bytes_u8": "3", "bytes_count": "3", "tally": "0 7 5 3", "other": "0 404", "other_bad": "15", "bytes_http": "0 0",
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

# arr: fixed arrays, read, copied and lent to edit
d = project({"arr.fahr": ARR})
os.makedirs(os.path.join(d, "out"))
r = bind(d, "arr.fahr", "--export", "sum4,double3,any2,mix", "-o", os.path.join(d, "out"))
if r.returncode != 0:
    bad.append(f"bind arr: exit {r.returncode}: {r.stdout}{r.stderr}")
else:
    h = open(os.path.join(d, "out", "arr.h")).read()
    for want in ["fahr_status arr_sum4(arr_module *fahr_self, const int32_t *xs, int64_t *out);",
                 "fahr_status arr_double3(arr_module *fahr_self, int64_t *xs);",
                 "fahr_status arr_mix(arr_module *fahr_self, const double *a, int64_t k, uint8_t *b, double *out);"]:
        if want not in h:
            bad.append(f"bind arr: no {want}")
    lines = [json.loads(l) for l in open(os.path.join(d, "out", "arr.bind.json"))]
    mix = [l for l in lines if l.get("name") == "mix"]
    if not mix or mix[0]["in_bytes"] != 64 or mix[0]["out_bytes"] != 40 or mix[0]["params"][2].get("edit") is not True \
            or mix[0]["params"][0].get("count") != 2 or mix[0]["params"][2].get("element") != "u8":
        bad.append(f"bind arr: manifest mix {mix}")
    if c_ok:
        run_c("arr", d, "arr", ARR_C, ARR_WANT)
shutil.rmtree(d)

# text: str in and out, T[] read and lent to edit, and the cursor over an input of any length
d = project({"text.fahr": TEXT})
os.makedirs(os.path.join(d, "out"))
r = bind(d, "text.fahr", "--export", "size,shout,grow,total,bump,mixed", "-o", os.path.join(d, "out"))
if r.returncode != 0:
    bad.append(f"bind text: exit {r.returncode}: {r.stdout}{r.stderr}")
else:
    h = open(os.path.join(d, "out", "text.h")).read()
    for want in ["fahr_status text_size(text_module *fahr_self, const char *s, size_t s_len, int64_t *out);",
                 "fahr_status text_shout(text_module *fahr_self, const char *s, size_t s_len, fahr_str *out);",
                 "fahr_status text_total(text_module *fahr_self, const int32_t *xs, size_t xs_count, int64_t *out);",
                 "fahr_status text_bump(text_module *fahr_self, int64_t *xs, size_t xs_count);"]:
        if want not in h:
            bad.append(f"bind text: no {want}")
    lines = [json.loads(l) for l in open(os.path.join(d, "out", "text.bind.json"))]
    total = [l for l in lines if l.get("name") == "total"]
    if lines[0].get("in_room") != 4088 or not total or total[0]["in_bytes"] is not None or total[0]["params"][0].get("most") != 510:
        bad.append(f"bind text: manifest {lines[0]} {total}")
    if c_ok:
        run_c("text", d, "text", TEXT_C, TEXT_WANT)
shutil.rmtree(d)

# shapes: structs, enums with and without payloads, option and result, in and out, in C and in the bytes layer
d = project({"shapes.fahr": SHAPES})
os.makedirs(os.path.join(d, "out"))
r = bind(d, "shapes.fahr", "--export", "flip,area,grow,greet,measure,half,next,tally,other", "-o", os.path.join(d, "out"))
if r.returncode != 0:
    bad.append(f"bind shapes: exit {r.returncode}: {r.stdout}{r.stderr}")
else:
    h = open(os.path.join(d, "out", "shapes.h")).read()
    for want in ["typedef struct shapes_Point {", "    shapes_Shape_case which;", "        struct { int64_t w; int64_t h; } rect;",
                 "    uint8_t rgb[3];", "void shapes_Named_free(shapes_Named *v);", "typedef struct shapes_result_i64_str {",
                 "typedef struct shapes_option_i64 {", "typedef enum shapes_Color {", "    shapes_Http_ok = 200,", "    shapes_Http_not_found = 404", "    shapes_Shape_rect = 1,",
                 "fahr_status shapes_grow(shapes_module *fahr_self, const shapes_Shape *s, int64_t k, shapes_Shape *out);"]:
        if want not in h:
            bad.append(f"bind shapes: no {want}")
    lines = [json.loads(l) for l in open(os.path.join(d, "out", "shapes.bind.json"))]
    types = {l["name"]: l for l in lines if l.get("what") == "type"}
    grow = [l for l in lines if l.get("name") == "grow"]
    if set(types) != {"Point", "Shape", "Named", "result<panic i64, str>", "option<panic i64>", "Color", "Http"} \
            or [c["number"] for c in types["Http"]["cases"]] != [200, 404] or [c["tag"] for c in types["Http"]["cases"]] != [0, 1] \
            or [c["tag"] for c in types["Shape"]["cases"]] != [0, 1, 2] or not grow \
            or grow[0]["result"].get("value") != types["Shape"]["type"] or grow[0]["params"][0].get("wire") != "value":
        bad.append(f"bind shapes: manifest {types} {grow}")
    if c_ok:
        run_c("shapes", d, "shapes", SHAPES_C, SHAPES_WANT)
shutil.rmtree(d)

# two modules: the bound module imports a struct and a function from another, which is built with it
d = project({"geometry.ifahr": "struct Shape { panic i64 w; panic i64 h; }\nngc panic i64 area(read Shape s);\n",
             "geometry.fahr": "struct Shape { panic i64 w; panic i64 h; }\nngc panic i64 helper(panic i64 x) { ret x; }\n"
                              "ngc panic i64 area(read Shape s) { ret helper(s.w * s.h); }\n",
             "uses.fahr": "import geometry { area, Shape };\nngc panic i64 helper() { ret 1; }\n"
                          "ngc panic i64 use(read Shape s) { ret area(s) + helper(); }\n"})
os.makedirs(os.path.join(d, "out"))
r = bind(d, "uses.fahr", "--export", "use", "-o", os.path.join(d, "out"))
if r.returncode != 0:
    bad.append(f"bind two modules: exit {r.returncode}: {r.stdout}{r.stderr}")
elif c_ok:
    run_c("two modules", d, "uses", r"""
#include <stdio.h>
#include "uses.h"
int main(void) {
    uses_module *m;
    fahr_options o = fahr_defaults();
    fahr_status s = uses_open(&o, &m);
    printf("open %d\n", s);
    uses_Shape sh = {6, 7};
    int64_t r = 0;
    s = uses_use(m, &sh, &r); printf("use %d %lld\n", s, (long long)r);
    uses_close(m);
    fahr_clear();
    return 0;
}
""", {"open": "0", "use": "0 43"})
shutil.rmtree(d)

# What is refused, and why
REFUSED = [
    ("an array of str", "ngc panic i64 f(read str[] a) { ret 0; }\n", "f", "cannot be bound yet"),
    ("a str lent to edit", "ngc void f(edit str s) { s = \"a\"; }\n", "f", "lent to edit that is not an array"),
    ("a requires about a T[]", "ngc panic i64 f(read panic i64[] a)\n    requires a.len > 0\n{ ret 0; }\n", "f", "requires about its T[] parameter a"),
    ("fahr_bind_text outside a bind form", "ngc str f(read modulo u8[4] b) { ret fahr_bind_text(b, 0, 1); }\n", "f", "not declared: fahr_bind_text"),
    ("edit of a number", "ngc void f(edit panic i64 a) { a = 1; }\n", "f", "lent to edit that is not an array"),
    ("arguments past 4088 bytes", "ngc panic i64 f(read panic i64[600] a) { ret 0; }\n", "f", "more than the 4088"),
    ("an array in an enum's case", "enum E { a(panic i64[2] xs), b }\nngc panic i64 f(read E e) { ret 0; }\n", "f", "an array in an enum's case"),
    ("two cases one number in C", "enum M : u16 { a = 5, b, c = 1 }\nngc panic i64 f(M m) { ret 0; }\n", "f", "would both be 1 in C"),
    ("a struct that cannot be cleared", "struct P { panic i64 in 1..9 x; }\nngc panic i64 f(read P p) { ret p.x; }\n", "f", "cannot be cleared"),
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
