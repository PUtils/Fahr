#!/usr/bin/env python3
"""Checks frc's reader. Builds frc with mfc, and compares the tree it makes of each example in docs/grammar.md, each program in examples/ and programs made up from
the rules with the tree check_grammar.py's parser finds. frc has to refuse each example marked as refused, at the same token.

usage: check_frc.py [--random N] [--seed S]    MFC is where mfc is, and otherwise it is looked for next to this repository
"""
import glob
import os
import random
import re
import subprocess
import sys

import check_grammar as grammar
from config_cases import CASES, OPTIONS
from contract_cases import CONTRACTS
from proof_cases import PROOFS

ROOT = grammar.ROOT
sys.path.insert(0, os.path.join(ROOT, "frc"))
MFC = os.environ.get("MFC", os.path.join(ROOT, "..", "microFahr", "build", "mfc"))
FRC = os.path.join(ROOT, "build", "frc")
FILES = ["tables", "store", "text", "tokens", "parse", "types", "config", "exprs", "strs", "strcode", "stmts", "hol", "prove", "vows", "follow", "proofs", "emit", "circle", "gen", "wide", "strgen", "lists", "maps", "threads", "futures", "pointers", "modules", "code", "main"]
NAMES = {"fahr": "a.fahr", "ifahr": "a.ifahr", "fahr-config": "fahr.config"}


def build():
    subprocess.run([sys.executable, os.path.join(ROOT, "frc", "tables.py"), "--check"], check=True)
    os.makedirs(os.path.dirname(FRC), exist_ok=True)
    if os.path.exists(FRC):
        # macOS stops a program whose file was written over.
        os.remove(FRC)
    subprocess.run([MFC] + [os.path.join(ROOT, "frc", f + ".mfahr") for f in FILES] + ["-o", FRC], check=True)


def run(command, name, src):
    r = subprocess.run([FRC], input=f"{command}\n{name}\n".encode() + src.encode(), capture_output=True, timeout=300)
    return r.returncode, r.stdout.decode(errors="replace")


# Each is a value, or is not, and the two parsers have to agree on which.
ODD = ["a < b + c", "a < b, c > d", "0x_1", "0b_1", "xs[() => { g(); }](1)", "[() => { g(); }, b]", "1_000", "1_", "_1", "1__0", "0x", "0xG", "0xAB_CD", "0b101", "0b102", "0b", "0b1_0", "12ab", "1.5", "1.5e3", "1.", ".5", "1..2", "'a'", "'ab'", "''", "'\\''", "'é'", "'\\u{1F600}'", "'\\u{}'",
       "'\\q'", '"a\\"b"', '"a\\q"', '"é\\u{e9}"', '"open', 'c"s"', 'c "s"', "`a${b}`", "`a\\`b`", "`a\nb`", "a-b", "a-1", "a--b", "a - b", "a-", "my-long-name", "a /* b */ + c", "a // b\n + c",
       "a /* b", "a >> 1", "a > > 1", "a >>> 1", "a |>> 1", "a <<| 1", "a <==> b", "a ==> b", "a => b", "a ~ b", "~~a", "!!a", "a $ b", "a # 1", "a#1#2", "a##b", "é", "a? ", "(a?)", "a?.b", "a ? b : c", "\ta\r\n"]


# The same for whole programs.
WHOLE = ["@THREE (for (;;))\nngc void f() { THREE { } }", "@S (1 + 2)\n@T (S * S)\nngc void f() { x = T * 3; }", "@BLOCK ({ a(); })\nngc void f() { BLOCK BLOCK }", "@SET (a = 1)\nngc void f() { SET; }",
         "@P (())\nngc void f() P { }", "ngc void f() { xs[() => { g(); }](1); }", "ngc void f() { xs[() => { g(); }] = 1; }", "ngc void f() { xs[() => { g(); }]++; }", "ngc void f() { a.b(() => { g(); }).c(1); }",
         "ngc void f() { a.b[c.d(1)].e(() => { ret; })?; }", "ngc void f() { x = y { }; }", "ngc Box f(Box a) { } struct Box { }", "ngc list<file> f(file a, read file b) { a.file(); }",
         "import a { Box, box, @BOX };\nngc Box f(a.Kind k) { x = a.Kind.one; y = BOX; }", "ngc void f() { lang nano { { } } { } }", "ngc void f() { lang nano { { } }", "ngc void f<T : A + B, U>(T a) { }", ""]

# Mistakes with a message of their own, and a part of it.
TOLD = {"ngc void f() { i64 x = 3; }": "1:16: error: this does not say what happens to a number that does not fit", "void f() { }": "1:1: error: this function does not say where its memory is",
        "clamp i8 f() { }": "1:1: error: this function does not say where its memory is", "ngc void f() { x = a < b < c; }": "comparisons do not chain",
        "ngc void f() { if (a == b == c) { } }": "comparisons do not chain", "gc ngc void f() { }": "1:4: error: a function is gc or ngc, and not both",
        "hot ngc hot void f() { }": "1:9: error: this word is already", "ngc unbound void f() { }": "1:5: error: only a recursive function can be unbound",
        "recursive void f() { }": "1:1: error: this function does not say where its memory is", "ngc void f() { x = 3 +; }": "1:23: error: expected a value here, not ;",
        "ngc void f() {\n  if (a) b = 1;\n}": "2:10: error: expected { here, not b", "ngc void f() { x = 1 ": "expected ; here, not the end of the file", "ngc void f() { x = 'ab'; }": "not one character",
        "ngc void f() { x = \"ab; }": "no closing", "@A (1)\n@A (2)": "2:2: error: this label is already defined", "@A ()\n": "this label has no value",
        "@N (3 +)\nngc void f() {\n  x = N;\n}": "3:7: error: expected a value here, not )"}


# Wrong names and types: the source, and a part of what is said. $ stands for a function's start, ngc void f() {
WRONG = {
    "$ x = 1; }": "1:16: error: this name is not declared: x", "$ panic i64 a = b; }": "not declared: b", "$ g(); }": "1:16: error: this function is not declared: g",
    "$ panic i64 a = 1; panic i64 a = 2; }": "1:43: error: this name is already taken: a", "$ panic i64 f = 1; }": "already taken: f",
    "global { ngc bool g; } $ bool g = true; }": "already taken: g", "$ { panic i64 a = 1; } a = 2; }": "not declared: a", "$ for (panic i64 i = 0; i < 3; i++) { } i = 1; }": "not declared: i",
    "ngc void g(panic i64 a, bool a) { }": "already taken here", "struct P { bool a; bool a; }": "already taken here", "struct P { P p; }": "a struct cannot hold itself",
    "$ P p = 0; } struct P { bool a; }": "", "ngc P g() { P p = 0; ret p; } struct P { bool a; }": "this type is not declared above here",
    "$ panic i64 a = true; }": "this is bool, and goes to panic i64", "$ bool a = 1; }": "this is a number, and goes to bool", "$ panic i64 a = 1; panic i32 b = a; }": "this is panic i64, and goes to panic i32. Cast it with as",
    "$ panic i64 a = 1; panic u8 b = 2; bool c = a < b; }": "these two do not go together: panic i64 and panic u8. Cast one with as", "$ panic i64 a = 1; if (a) { } }": "a condition is a bool, and this is panic i64",
    "$ if (1) { } }": "a condition is a bool, and this is a number", "$ bool a = true + 1; }": "this has to be an integer, and is bool", "$ bool a = not 1; }": "this has to be a bool, and is a number", "$ bool a = 1 and true; }": "this has to be a bool, and is a number",
    "$ panic u8 a = 256; }": "this number does not fit in panic u8", "$ panic i8 a = -128; }": "does not fit in panic i8", "$ modulo i8 a = -128; }": "", "$ modulo u8 a = 256; }": "does not fit in modulo u8", "$ panic u8 a = -1; }": "does not fit",
    "$ i64 in 0..10 a = 10; }": "does not fit in i64 in 0..10", "$ i64 in 0..10 a = 9; a = a + 100 - 100; }": "", "$ i64 in 0..10 a = 9; a = a + 100; }": "this is not proved to be inside i64 in 0..10", "$ panic i64 a = 9223372036854775808; }": "does not fit in panic i64", "$ modulo u64 a = 18446744073709551615; }": "",
    "$ modulo u64 a = 18446744073709551616; }": "this number does not fit in modulo u64", "$ panic u8 a = 1; a = a + 300; }": "1:40: error: this number does not fit in panic u8", "$ panic i64 a = 5 / 0; }": "this divides by zero",
    "$ clamp i16 a = 1; modulo i16 b = 2; bool c = a + b > 0; }": "these have different overflow modes, and nothing says which one to use", "$ clamp i16 a = 1; modulo i16 b = 2; panic i16 c = a + b; }": "",
    "$ clamp i16 a = 1; modulo i16 b = 2; bool c = a < b; }": "different overflow modes", "$ clamp i16 a = 1; modulo i16 b = 2; panic u8[9] x = 0; x[a + b] = 1; }": "different overflow modes",
    "$ clamp i16 a = 1; modulo i16 b = 2; panic i64 c = (a + b) as i64; }": "different overflow modes", "$ i64 in 5..5 a = 5; }": "this range is empty", "$ panic u8 in 0..300 a = 5; }": "this range does not fit in its type",
    "$ panic i64 n = 3; panic u8[n] a = 0; }": "this has to be a number known when the program is compiled", "$ panic u8[0] a = 0; }": "an array's length is from 1", "$ panic u8[] a = 0; }": "length can be left out only", "@N (2)\n$ panic u8[N * N - 1] a = 0; a[2] = 1; }": "",
    "@N (2)\n$ panic u8[N * N - 1] a = 0; a[3] = 1; }": "this is outside the array, whose length is 3", "$ panic u8[3] a = 0; a[true] = 1; }": "this has to be an integer, and is bool", "$ panic u8 a = 0; a[0] = 1; }": "only an array has elements, and this is panic u8",
    "$ i64 in 1..5[3] a = 0; }": "this cannot be cleared: a range in it leaves 0 out", "global { ngc i64 in 1..5 a; }": "this range leaves 0 out", "global { ngc i64 in 1..5 a = 1; }": "", "global { ngc panic i64 a = 1; ngc panic i64 b = a; }": "a global starts as a constant",
    "struct P { bool a; } $ P p = 0; p.b = true; }": "P has no b", "struct P { bool a; } $ P p = 0; p.a = 3; }": "this is a number, and goes to bool", "struct P { bool a; } struct Q { bool a; } $ P p = 0; Q q = p; }": "this is P, and goes to Q",
    "struct P { i64 in 2..3 a; } $ P p = 0; }": "leaves 0 out", "$ panic u8[3] a = 0; panic u8[4] b = a; }": "this is panic u8[3], and goes to panic u8[4]", "$ ret 1; }": "this function is void", "ngc panic i64 g() { ret; }": "so ret needs a value",
    "ngc panic i64 g() { ret true; }": "this is bool, and goes to panic i64", "ngc panic i64 g(panic i64 a) { ret if (a) 1 else 2; }": "a condition is a bool", "ngc clamp i64 g() { unbound ret if (true) 1; }": "this can give Undefined",
    "$ panic u8 a = true ? 1 : 2; }": "", "$ panic u8 a = true ? 1 : 300; }": "1:40: error: this number does not fit in panic u8", "$ panic u8 a = (true ? 1 : true ? 300 : 2); }": "does not fit in panic u8", "$ bool a = true ? 1 : 2; }": "this is a number, and goes to bool",
    "enum E { a(panic i64 in 0..9 x), b, c } enum F { a, z } ngc void g(E e) { match (e) { a v => { } b => { } } }": "this match does not name every case: c",
    "enum E { a(panic i64 in 0..9 x), b, c } enum F { a, z } ngc void g(E e) { match (e) { a v => { } b => { } c => { } else => { } } }": "a match names every case, and has no else",
    "enum E { a(panic i64 in 0..9 x), b, c } enum F { a, z } ngc void g(E e) { match (e) { a v => { v.x = 1; } b => { } c => { } } }": "this was lent to read, so it cannot be written",
    "enum E { a(panic i64 in 0..9 x), b, c } enum F { a, z } ngc void g(E e) { match (e) { a v => { } b w => { } c => { } } }": "this case has nothing in it to give a name to",
    "enum E { a(panic i64 in 0..9 x), b, c } enum F { a, z } ngc void g(E e) { match (e) { a v if (v.x > 1) => { } b => { } c => { } } }": "this match does not name every case: a",
    "enum E { a(panic i64 in 0..9 x), b, c } enum F { a, z } ngc void g(E e) { match (e) { F.z => { } } }": "this is not the enum of the value matched",
    "enum E { a(panic i64 in 0..9 x), b, c } enum F { a, z } ngc void g(E e) { E q = E.a(1, 2); }": "a has 1 value, and is given 2",
    "enum E { a(panic i64 in 0..9 x), b, c } enum F { a, z } ngc void g(E e) { panic i64 y = 1; y = a; }": "more than one enum has a case of this name",
    "enum E { a(panic i64 in 0..9 x), b, c } enum F { a, z } ngc void g(E e) { E q = z; }": "this is F, and goes to E",
    "ngc option<panic i64> f() { ret none; } ngc panic i64 g() { panic i64 x = f()?; ret x; }": "? gives none back, so the function gives an option",
    "ngc option<panic i64> f() { ret none; } ngc result<panic i64, str> g() { panic i64 x = f()?; ret ok(x); }": "? gives none back, so the function gives an option",
    "ngc result<panic i64, str> f() { ret ok(1); } ngc result<panic i64, panic u8> g() { panic i64 x = f()?; ret ok(x); }": "? gives the err back, which is str, and the function's err is panic u8",
    "ngc panic i64 g() { panic i64 x = 3?; ret x; }": "? is for an option or a result",
    "ngc throws(str) void g() { throw \"a\"; } ngc void f() { g(); }": "this can throw str, which nothing catches",
    "ngc void f() { throw \"a\"; }": "this can throw str, which nothing catches",
    "ngc throws(str) void main() { }": "main cannot throw",
    "ngc void f() { try { } catch (str e) { } catch (str d) { } }": "an earlier catch has this type",
    "ngc throws(str) void f() { throw 3; }": "no catch or throws here takes an integer",
    "ngc throws(str, str) void f() { }": "this type is already said to be thrown",
    "ngc void f() { bool b = true; over(b, modulo); }": "over is for an integer, or an array of them",
    "ngc void f() { over(q, modulo); }": "over is for a variable",
    "ngc void f() { P p = 0; over(p.b, modulo); } struct P { modulo i16 a; bool b; }": "over is for an integer, or an array of them",
    "ngc void f() { P p = 0; over(p.z, modulo); } struct P { modulo i16 a; }": "P has no z",
    "ngc void f() { P p = 0; over(p.q.a, modulo); } struct Q { modulo i16 a; } struct P { Q q; }": "over on this: it changes a variable or a field of one",
    "ngc void f() { again: f(); goto again; }": "a goto back is a loop, so it ends",
    "ngc void f() { goto nowhere; }": "there is no label of this name in the function",
    "ngc void f() { unbound goto later; later: f(); }": "a goto forward is not a loop",
    "ngc void f() { panic i64 x = 0; x: f(); }": "this name is already taken: x",
    "ngc void f() { panic i8 a = 1; panic u16 b = a as bits u16; }": "a bit cast keeps every bit, so both types have the same bitSize",
    "ngc void f() { panic i8 in 0..9 a = 1; panic u8 b = a as bits u8; }": "a bit cast is from a type whose every bit pattern is a value",
    "ngc void f() { panic u8 b = 3 as bits u8; }": "a number has no bits of its own",
    "struct P { panic i64 x; } $ P p = 0; panic i64 b = p as bits panic i64; }": "not a struct",
    "ngc void f() { panic i8 in 0..9[4] a = 0; panic u8 b = a as bits u8; }": "a bit cast is from an integer, a float, or an array of them",
    "ngc void f() { panic u8[2] a = 0; panic u32 b = a as bits u32; }": "a bit cast keeps every bit, so both types have the same bitSize",
    "struct P { panic i64 x; } trait A { ngc panic i64 f(read self); } impl A for P { } $ }": "this impl has no f, which the trait has",
    "struct P { panic i64 x; } trait A { ngc panic i64 f(read self); } impl A for P { ngc panic i64 f(edit self) { ret 1; } } $ }": "this is not as the trait has it",
    "struct P { panic i64 x; } impl P { ngc panic i64 f(read self) { ret 1; } } $ P p = 0; panic i64 y = p.g(); }": "P has no method g",
    "struct P { panic i64 x; } struct Q { panic i64 x; } impl P { ngc panic i64 f(read self) { ret 1; } } $ Q q = 0; panic i64 y = q.f(); }": "Q has no method f",
    "struct P { panic i64 x; } impl P { ngc panic i64 f(read self) { ret 1; } ngc panic i64 f(read self) { ret 2; } } $ }": "this type already has a method of this name",
    "struct P { panic i64 x; } impl P { ngc panic i64 f(panic i64 a, read self) { ret 1; } } $ }": "self is the first parameter",
    "ngc panic i64 g(read self) { ret 1; } $ }": "self is a parameter of a method, in an impl or a trait",
    "struct P { panic i64 x; } impl P { ngc void g(read self) { self.x = 2; } } $ }": "this was lent to read, so it cannot be written",
    "ngc void f() { f32 a = 1.5; modulo u64 b = a as bits modulo u64; }": "a bit cast keeps every bit, so both types have the same bitSize",
    "ngc void f() { f64 a = 2.7; panic i64 b = a as panic i64; }": "a float becomes an integer with round(x, way), which says how",
    "ngc void f() { f64 a = 2.7; panic i64 b = round(a); }": "round takes a float and the way to round it",
    "ngc T m<T>(T a, T b) { if (a > b) { ret a; } ret b; } $ clamp i64 y = m(3, 4); }": "the arguments do not give T a type: write the types, as in m<T>(...)",
    "ngc T m<T>(T a, T b) { if (a > b) { ret a; } ret b; } $ clamp i16 a = 1; clamp i64 b = 2; clamp i64 y = m(a, b); }": "the arguments give T two types",
    "ngc T m<T>(T a, T b) { if (a > b) { ret a; } ret b; } $ clamp i64 y = m<clamp i64, bool>(3, 4); }": "m takes 1 type",
    "ngc clamp i64 g() { ret 1; } $ clamp i64 y = g<bool>(); }": "this function is not generic, so it takes no types",
    "ngc T m<T, T>(T a) { ret a; } $ }": "this type parameter is named twice",
    "struct S { clamp i64 x; } ngc T m<T : S>(T a) { ret a; } $ }": "a type parameter is bound by a trait, and this is not one",
    "struct S { clamp i64 x; } trait A { ngc clamp i64 f(read self); } impl A for S { ngc clamp i64 f(read self) { ret 1; } } ngc clamp i64 g<T : A>(read T x) { ret x.f(); } $ clamp i64 y = 3; clamp i64 z = g(y); }": "a type given for T does not implement A",
    "struct P<A, B> { A a; B b; } $ P p = 0; }": "P takes types: write them after it, as in P<T>",
    "struct P<A, B> { A a; B b; } $ P<bool> p = 0; }": "P takes 2 types",
    "struct L<T> { L<T> next; } $ L<bool> l = 0; }": "a struct cannot hold itself",
    "$ list<panic i64> xs = [1]; for (panic i64 x in xs) { xs.push(x); } }": "a loop over xs walks it as it is, so nothing in it can change how many elements it has",
    "ngc void g(edit list<bool> xs) { } $ list<bool> xs = []; for (bool x in xs) { g(xs); } }": "nothing in it can change how many elements it has",
    "ngc void g(list<bool> xs) { }": "",
    "struct S { list<bool> xs; }": "",
    "ngc list<bool> g() { list<bool> xs = []; ret xs; }": "",
    "$ list<bool> xs = []; list<bool> ys = []; xs = ys; }": "",
    "$ list<bool> xs = 0; }": "a list starts with its elements, as in = [1, 2], or = [] for none",
    "$ list<str> xs = []; }": "",
    "$ list<list<bool>> xs = []; }": "", "$ list<list<bool>> xs = []; for (list<bool> x in xs) { } }": "walk them with for (edit ...)",
    "$ list<bool, bool> xs = []; }": "list has one type: list<T>",
    "$ list<bool> xs = [1]; }": "goes to bool",
    "$ list<bool> xs = []; xs.push(1); }": "goes to bool",
    "$ list<bool> xs = []; for (panic i64 x in xs) { } }": "the elements are bool, and this is panic i64",
    "ngc void g(read list<bool> xs) { xs.clear(); }": "this was lent to read",
    "$ list<bool> xs = []; option<bool> o = xs.get(); }": "get takes 2 arguments, and is given 1",
    "$ map<panic i64, bool> m = 0; for (panic i64 k, bool v in m) { m.set(k, v); } }": "a loop over m walks it as it is",
    "$ map<panic i64, bool> m = 0; for (edit panic i64 k, bool v in m) { } }": "", "ngc void g(read map<panic i64, bool> m) { for (edit panic i64 k, bool v in m) { } }": "this was lent to read",
    "$ map<panic i64, bool> m = 0; for (panic i64 k, panic i64 v in m) { } }": "the keys and values are panic i64 and bool, and these are panic i64 and panic i64",
    "$ list<bool> xs = []; for (panic i64 k, bool v in xs) { } }": "for (K k, V v in m) walks a map, and this is list<bool>",
    "$ map<str, bool> m = 0; }": "", "$ panic i64[2] a = [1, 2, 3]; }": "this has 3 elements, and the array 2", "$ panic i64[2] a = 0; sort(a, fast); }": "after what is sorted come a method", "$ panic i64[2] a = 0; sort(a, count); }": "count sorts integers in a range", "$ panic i64[2] a = 0; sort(a, desc, desc); }": "this was said already", "ngc void s(edit modulo i64[] a) { sort(a, merge); }\nngc panic i64 main() { ret 0; }": "this can throw Undefined, which nothing catches", "$ panic i64[2] a = 0; panic i64[2] b = 0; b = sorted(a); }": "a sorted copy that is not the value of a declaration", "$ reverse(\"k\") { } }": "reverse ships its code encrypted and decrypts it as it runs, and nanoFahr has no decrypting runtime for that yet",
    "$ map<f64, bool> m = 0; }": "frc cannot compile this yet: a map whose keys are not integers",
    "$ map<bool, str> m = 0; }": "",
    "$ map<bool> m = 0; }": "map has two types: map<K, V>",
    "$ map<bool, bool> m = [true]; }": "a map starts with its entries, as in = { 1: 2 }, or = 0 for none",
    "$ map<bool, bool> m = { true: 1 }; }": "goes to bool",
    "$ map<bool, bool> m = 0; m.push(true); }": "map<bool, bool> has no method push",
    "$ map<bool, bool> m = 0; map<bool, bool> n = 0; m = n; }": "",
    "struct S { map<bool, bool> m; }": "",
    "global { ngc map<bool, bool> g; }": "", "$ goto inside; { list<panic i64> xs = []; inside: xs.clear(); } }": "this goes to where an arena, a list or a map is",
    "ngc void g(map<bool, bool> m) { }": "", "ngc list<bool> made() { list<bool> xs = []; ret xs; } ngc void g(list<bool> xs) { } $ g(made()); }": "a list or a map given back is put in a variable",
    "ngc map<bool, bool> g() { map<bool, bool> m = 0; ret m; }": "",
    "$ list<map<bool, bool>> xs = []; }": "", "$ list<list<bool>> xs = []; bool g = match (xs.get(0)) { some v => true, none => false, }; }": "reading out of a list or a map an element with lists or maps in it",
    "ngc void g(read map<bool, bool> m) { m.set(true, false); }": "this was lent to read",
    "$ map<bool, bool> m = 0; bool b = m.get(true); }": "goes to bool",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ panic i64 y = a(1); }": "this is future<panic i64>, and goes to panic i64",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ a(1); }": "this future is never awaited: await f(...), or keep it as future<T> x = f(...) and await x",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ future<panic i64> x = a(1); }": "this future is never awaited: await it in the block it is made in",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ future<panic i64> x = a(1); panic i64 p = await x; panic i64 q = await x; }": "this future is awaited already, and a future is awaited once",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ future<panic i64> x = a(1); for (i64 in 0..3 i = 0; i < 2; i++) { panic i64 p = await x; } }": "a future is awaited in the block it is made in, not in a loop, an if or a block inside it",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ future<panic i64> x = a(1); if (true) { panic i64 p = await x; } }": "a future is awaited in the block it is made in",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ future<panic i64> x = a(1); future<panic i64> y = x; panic i64 p = await x; }": "a future starts as a call to an async function: future<T> x = f(...)",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ future<panic i64> x; }": "a future starts as a call to an async function",
    "async ngc panic i64 a(panic i64 x) { ret x; } ngc panic i64 b(panic i64 x) { ret x; } $ future<panic i64> x = b(1); }": "this is panic i64, and goes to future<panic i64>",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ future<panic i64> x = a(1) else { ret; }; panic i64 p = await x; }": "making a future cannot fail, so it needs no else",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ panic i64 p = await 3; }": "await waits for a future: a future<T> variable, or a call to an async function",
    "async ngc panic i64 a(panic i64 x) { ret x; } ngc panic i64 b(panic i64 x) { ret x; } $ panic i64 p = await b(1); }": "await waits for a future, and this is not a call to an async function",
    "async ngc void v() { } $ panic i64 p = await v(); }": "this future gives nothing",
    "async ngc void v() { } async ngc panic i64 a(panic i64 x) { ret x; } $ panic i64[2] r = await all(a(1), v()); }": "all gives an array, so its futures give one type, and this gives void after panic i64",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ panic i64[2] r = await all(); }": "all waits for one future or more",
    "async ngc panic i64 a(panic i64 x) { ret x; } struct S { future<panic i64> f; }": "a future is kept only in a variable of the function that makes it, so it is not in a struct",
    "async ngc panic i64 a(panic i64 x) { ret x; } global { ngc future<panic i64> g; }": "so it is not a global",
    "async ngc panic i64 a(panic i64 x) { ret x; } ngc future<panic i64> g() { ret a(1); }": "a function gives a future when it is async: async T f(...) gives future<T>",
    "async ngc panic i64 a(panic i64 x) { ret x; } ngc void g(future<panic i64> f) { }": "a future is awaited by the function that makes it, so it is not given to another",
    "$ future<panic i64, bool> x; }": "future has one type: future<T>",
    "$ future<str> x; }": "frc cannot compile this yet: a future of what is not a word",
    "async ngc void main() { }": "main is not async: the program ends when main does",
    "async ngc throws(bool) void g() { throw true; }": "an async function that throws says wait async",
    "wait async ngc void g() { }": "wait and err say where a throw comes out, and this function throws nothing: say async alone",
    'wait async ngc throws(str) void g() { throw "a"; }': "frc cannot compile this yet: an async function that throws what is not a word",
    'async ngc str g() { ret "a"; }': "frc cannot compile this yet: an async function that gives what is not a word",
    "async ngc void g(read str s) { }": "frc cannot compile this yet: an async function given more than words",
    "async ngc void v() { } $ spawn v(); }": "spawn starts a function that is not async",
    "wait async ngc throws(bool) void g() { throw true; } $ await g(); }": "this can throw bool, which nothing catches",
    "err async ngc throws(bool) void g() { throw true; } async ngc void v() { } $ future<void> x = g(); await v(); await x; }": "1:108: error: this can throw bool",
    "async ngc panic i64 a(panic i64 x) { ret x; } $ panic i64 p = a(1){3}; }": "a call to an async function gives a future, which has no fallback: await it",
    "$ chan<bool> a = 0; }": "this is a number, and goes to chan<bool>",
    "$ chan<bool> a; }": "a channel starts as channel(n), which holds n values, or channel(), which holds none",
    "$ chan<str> a = channel(1); }": "frc cannot compile this yet: a channel of what is not a word",
    "$ chan<bool, bool> a = channel(1); }": "chan has one type: chan<T>",
    "$ panic i64 n = 3; chan<bool> a = channel(n); }": "frc cannot compile this yet: a channel whose capacity is not a number from 0 to 65536 written there",
    "$ chan<bool> a = channel(1, 2); }": "channel takes one number, how many values it holds",
    "$ chan<bool> a = channel(1) else { ret; }; }": "making a channel cannot fail, so it needs no else",
    "$ chan<bool> a = channel(1); a = channel(2); }": "frc cannot compile this yet: channel(n) outside a declaration",
    "$ chan<bool> a = channel(1); a.send(1); }": "this is a number, and goes to bool",
    "$ chan<bool> a = channel(1); panic i64 b = a.recv(); }": "this is bool, and goes to panic i64",
    "struct S { chan<bool> c; }": "frc cannot compile this yet: a channel or a thread in a struct",
    "global { ngc chan<bool> g; }": "frc cannot compile this yet: a global channel or thread",
    "ngc chan<bool> g() { chan<bool> c = channel(); ret c; }": "frc cannot compile this yet: a function that gives a channel or a thread",
    "$ thread<void> t; }": "1:29: error: a thread starts as spawn f(...)",
    "$ thread<str> t = spawn g(); } ngc str g() { ret \"a\"; }": "frc cannot compile this yet: a thread that gives back what is not a word",
    "ngc void w(chan<bool> c) { } $ chan<bool> c = channel(); thread<bool> t = spawn w(c); }": "w gives void, and the thread is thread<bool>",
    "ngc void w(chan<bool> c) { } $ chan<bool> c = channel(); thread<void> t = spawn w(c, c); }": "w takes 1 argument, and is given 2",
    "ngc void w(chan<bool> c) { } $ chan<bool> c = channel(); thread<void> t = spawn w(c) else { ret; }; }": "starting a thread cannot fail, so it needs no else",
    "ngc void g(read str s) { } $ spawn g(\"a\"); }": "frc cannot compile this yet: giving a thread more than words",
    "ngc void g(edit panic i64 x) { } $ panic i64 a = 0; spawn g(a); }": "frc cannot compile this yet: giving a thread more than words",
    "host void h() = 1; $ spawn h(); }": "spawn starts a function of the program",
    "$ spawn () => { }; }": "frc cannot compile this yet: spawn with a closure",
    "global { ngc panic i64 count = 0; } ngc void h() { panic i64 a = count; } ngc void g() { h(); } $ spawn g(); }": "a thread shares nothing but its channels, and g or what it calls uses the global count",
    "ngc throws(str) void g() { throw \"a\"; } $ spawn g(); }": "frc cannot compile this yet: spawning a function that throws",
    "ngc void g<T>(T a) { } $ spawn g(1); }": "frc cannot compile this yet: spawning a generic function",
    "$ join(5); }": "join waits for a thread, and this is a number",
    "$ join(); }": "join takes one thread",
    "ngc void f() { f64 a = 2.7; panic i64 up = 1; panic i64 b = round(a, up); }": "this is not a way to round",
    "ngc void f() { panic i64 a = 2; panic i64 b = round(a, floor); }": "round is for a float",
    "ngc void f() { bool a = true; panic i64 b = bitSize(a, a); }": "this takes one value",
    "enum S { a(panic i64 x), b } ngc void f(read S s) { panic i64 n = s as panic i64; }": "only an enum whose cases hold nothing has numbers for as",
    "enum C { a, b = 2 } ngc void f(read C s) { panic u8 n = s as u8; }": "a has no number, so as gives Undefined for it, which u8 cannot hold",
    "enum C { a = 300 } ngc void f(read C s) { panic u8 n = s as u8; }": "a is 300, which does not fit in u8",
    "enum S { a(panic i64 x), b } ngc void f(read S s) { switch (s) { default: { } } }": "a switch is on an integer, a bool, a str or an enum whose cases hold nothing",
    "ngc panic i64 in 0..9 g() { ret 1; } ngc void f() { panic i64 a = g(){1}; }": "this call always gives a value, so it has no fallback",
    "ngc result<panic i64, str> g() { ret ok(1); } ngc void f() { result<panic i64, str> a = g(){err \"x\"}; }": "{err ...} makes a none an err",
    "ngc option<panic i64> g() { ret none; } ngc void f() { panic i64 a = g(){bool true}; }": "the fallback is what the call gives, which is panic i64",
    "ngc option<panic i64> g() { ret none; } ngc void f() { panic i64 a = g(){true}; }": "this is bool, and goes to panic i64",
    "ngc throws(str) void g() { throw \"a\"; } ngc void f() { try { g(); } catch (str e) { g(); } }": "this can throw str, which nothing catches",
    "$ break switch; }": "this is not inside a switch", "$ fallthrough; }": "fallthrough is the last statement of a case's block",
    "$ panic i64 a = 1; switch (a) { case 1: { fallthrough; a = 2; } } }": "fallthrough is the last statement", "$ bool b = true; switch (b) { case 1..2: { } } }": "only integers have ranges",
    "$ panic i64 a = 1; panic i64 b = switch (a) { case 1 => 2 }; }": "has default or else", "$ panic i64 a = 1; switch (a) { case true: { } } }": "this is bool, and goes to panic i64",
    "$ panic i64 a = 1; panic i64 b = 1 + switch (a) { case 1 => 2, else => 3 }; }": "this kind of expression",
    "$ break; }": "this is not inside a loop", "$ while (true) { break a; } }": "no loop around this has that name", "$ a: while (true) { } while (true) { break a; } }": "no loop around this has that name", "$ a: while (true) { a: while (true) { } } }": "already taken: a",
    "$ unbound while (true) { if (true) { continue; } } }": "", "$ panic u8 a = 1 else { ret; }; }": "panic u8 is never Undefined", "$ panic i64 a = 1 skip; }": "which this function's type does not have", "ngc panic i64 g() { panic i64 a = 1 skip; ret a; }": "",
    "ngc void g(panic i64 a) { } $ g(); }": "g takes 1 argument, and is given 0", "ngc void g(panic i64 a) { } $ g(true); }": "this is bool, and goes to panic i64", "ngc void g(panic i64 a) { } $ panic i64 x = g(1); }": "this is void, and goes to panic i64",
    "ngc void g(edit panic i64 a) { } $ g(1); }": "only a variable, or part of one, can be lent", "ngc void g(edit panic i64 a) { } $ clamp i64 x = 1; g(x); }": "this is clamp i64, and is lent as panic i64", "ngc void g(read panic i64 a) { } $ clamp i64 x = 1; g(x); }": "this is clamp i64, and is lent as panic i64", "ngc void g(read clamp i64 a) { } $ panic i64 in 0..9 x = 1; g(x); }": "",
    "ngc void g(read panic i64 a) { a = 1; }": "this was lent to read, so it cannot be written", "ngc void g(edit bool a) { } ngc void h(read bool a) { g(a); }": "this was lent to read, so it cannot be lent to edit",
    "ngc void g(read panic u8[] a) { } $ panic u8[3] x = 0; g(x); g(\"hi\"); }": "", "ngc void g(read panic i8[] a) { } $ g(\"hi\"); }": "text goes only to read u8[]", "ngc void g(read panic u8[3] a) { } $ panic u8[4] x = 0; g(x); }": "is lent as panic u8[3]",
    "$ f = 1; }": "this is not a variable", "$ panic i64 a = 1; a(); }": "this is not a function", "$ void a; }": "void is only for a function", "host void a() = 1; host void b() = 1;": "this capability already has a name", "host void a(i64 in 0..3 x) = 1;": "a host cannot keep a range",
    "$ bool a = true; a++; }": "only an integer can be counted", "$ f() + 1; }": "expected", "$ future<bool> a = 0; }": "a future starts as a call to an async function", "trait T<U> { }": "frc cannot compile this yet: a trait with type parameters", "enum E<T> { a }": "frc cannot compile this yet: generic enums", "$ panic u8[2] a = 0; panic i128 b = 1; a[b] = 1; }": "frc cannot compile this yet: an index in i128 to u256",
    # Pointers, alloc and arenas
    "$ panic i64 x = 1; panic i64 * p = &x; }": "only a global, or part of one, has an address", "gc void g() { panic i64[] * p = alloc<panic i64>(2) else { ret; }; free(p); }": "free is for ngc",
    "global { ngc panic i64 g; } $ panic i64 * p = &g; free(p); }": "free takes what alloc gives", "ngc void g(panic i64 * p) { panic i64 v = *p else { ret; }; }": "could be Undefined, and is followed",
    "$ panic i64[] * p = alloc<panic i64>(2) else { ret; }; *p = 1; }": "write one of them, like p[i] = v", "global { ngc arena a; } gc void g() { a.reset(); }": "reset is for ngc",
    "ngc void g() { } $ panic i64[] * p = alloc<panic i64>(2) else { ret; }; g(); p[0] = 1; }": "could be Undefined, and is followed", "ngc void g(panic i64 * p, panic i64 * q) { if (p == q) { } }": "could be Undefined, and is compared",
    "$ panic i64[] * p = alloc<str>(2) else { ret; }; }": "this is ptr<str[]>, and goes to ptr<panic i64[]>", "$ panic i64[] * p = alloc<panic i64>(2) else { ret; }; p[2] = 1; }": "not proved to be inside the array",
    "$ arena a; }": "", "struct B { arena a; }": "an arena in a struct", "ngc void g(arena a) { }": "an arena is lent with edit", "global { ngc arena a; } $ arena b = a; }": "an arena starts empty",
    "ngc void g(edit arena a) { a.reset(); }": "", "ngc bool g(panic i64 * p, panic i64 * q) { ret p == q; }": "could be Undefined, and is compared",
    "ngc bool g(panic i64 * p, panic i64 * q) { if (p is Undefined or q is Undefined) { ret false; } ret p == q; }": "", "ngc bool g(panic i64 * p, panic i64 * q) { ret p < q; }": "compared only with ==",
    "ngc void g(panic i64 * p) { pin(p); }": "could be Undefined, and is pinned", "ngc void g(panic i64 x) { pin(x); }": "only a pointer is pinned", "$ f64 s = scatter(1); }": "scatter takes nothing", "$ f64 s = scatter(); }": "",
    "ngc void g(edit panic i64 x) { defrag(); }": "not called where something is lent", "ngc void g() { defrag(); } ngc void h() { g(); } ngc void k(read str s) { h(); }": "this could call defrag",
    "$ defrag(3); }": "defrag takes nothing, or an arena", "$ goto inside; { arena a; inside: a.reset(); } }": "this goes to where an arena, a list or a map is, past where it starts", "global { ngc arena a; } $ defrag(a); defrag(); }": "",
    "global { ngc arena a; ngc arena b; } $ a = b; }": "an arena is not written", "ngc void g(panic i64 * q) { *q = 1; }": "could be Undefined, and is written through",
    "ngc panic i64 h() { ret 1; } ngc void g(panic i64 * q) { if (q is Undefined) { ret; } *q = h(); }": "is written through", "ngc void g(panic i64 * q) { if (q is Undefined) { ret; } *q = 2; }": "",
    "struct P { panic i64 x; } ngc panic i64 h() { ret 1; } ngc void g(P * q) { if (q is Undefined) { ret; } q.x = h(); }": "is followed", "struct P { panic i64 x; ptr<P> next; }": "",
    "ngc void g(i64 in 0..9 n) { panic i64[] * p = alloc<panic i64>(n) else { ret; }; panic i64 * q = p; }": "could have no elements", "$ panic i64[] * p = alloc<panic i64>(4) else { ret; }; panic i64 * q = p; }": "", "$ panic i64[] * p = alloc<panic i64>(4) else { ret; }; if (p.len > 0) { panic i64 * q = p; } }": "",
}


class Tree:
    """The one reading of some tokens, as the text frc prints."""

    def __init__(self, rules, toks):
        self.p, self.toks, self.rests = grammar.Parser(rules, toks), toks, {}

    def parts(self, e, i, j):
        """What e is from token i to token j: a list of parts, each a token's text or a rule's name with its parts."""
        op, arg = e
        if op == "rule":
            inner = self.parts(self.p.rules[arg], i, j)
            return inner if len(inner) == 1 else [(arg, inner)]
        if op in ("lit", "class"):
            return [t[1] for t in self.toks[i:j]]
        if op == "opt":
            return [] if i == j else self.parts(arg, i, j)
        if op == "alt":
            return next(self.parts(part, i, j) for part in arg if j in self.p.ends(part, i))
        if op == "many":
            out = []
            while i < j:
                for k in sorted(self.p.ends(arg, i)):
                    if j in self.p.ends(e, k):
                        out += self.parts(arg, i, k)
                        i = k
                        break
            return out
        if not arg:
            return []
        rest = self.rests.setdefault(id(arg), ("seq", arg[1:]))
        self.p.kept.append(arg)
        k = next(k for k in self.p.ends(arg[0], i) if j in self.p.ends(rest, k))
        return self.parts(arg[0], i, k) + self.parts(rest, k, j)

    def text(self, start):
        out = []

        def show(part):
            if isinstance(part, str):
                out.append(part)
            else:
                out.append("(" + part[0])
                for p in part[1]:
                    show(p)
                out.append(")")
        show((start, self.parts(self.p.rules[start], 0, len(self.toks))))
        return "\n".join(out) + "\n"


class Maker:
    """Makes up programs from the rules."""
    WORDS = {"NAME": ["a", "b", "my-value", "by", "slow", "err", "index", "file", "many"], "TYPENAME": ["Box", "list", "Kind"], "INTTYPE": ["i8", "u64"], "FLOATTYPE": ["f64", "f8p"],
             "BIGTYPE": ["infi", "inff20"], "INT": ["0", "0x1F", "7_000"], "FLOAT": ["1.5"], "CHAR": ["'a'", "'\\n'"], "STRING": ['"s"', '"a\\"b"'], "CSTRING": ['c"s"'],
             "TEMPLATE": ["`${a}`"], "TRY": ["?"], "RAW": ["{ {} x }"]}

    def __init__(self, rules, rng):
        self.rules, self.rng = rules, rng
        self.cost = {n: 99 for n in rules}
        for _ in rules:
            for n, e in rules.items():
                self.cost[n] = min(self.cost[n], self.least(e) + 1)

    def least(self, e):
        """How deep e goes at the least."""
        op, arg = e
        if op == "rule":
            return self.cost[arg]
        if op == "seq":
            return max(map(self.least, arg), default=0)
        return min(map(self.least, arg)) if op == "alt" else 0

    def make(self, e, deep):
        op, arg = e
        self.left -= 1
        if self.left < 0:
            deep = 0
        if op == "lit":
            return [arg]
        if op == "class":
            return [self.rng.choice(self.WORDS[arg])]
        if op == "rule" and arg == "words":
            # Words that fit together, as check_grammar.py's words_ok has it.
            some = [["recursive"], ["recursive", "unbound"], ["hot"], ["nondet"], ["wait", "async"], ["throws", "(", "str", ",", "bool", ")"]]
            out = [[self.rng.choice(["gc", "ngc"])]] + ([self.rng.choice(some)] if self.rng.random() < 0.4 else [])
            self.rng.shuffle(out)
            return [t for word in out for t in word]
        if op == "rule":
            return self.make(self.rules[arg], deep - 1)
        if op == "seq":
            return [t for part in arg for t in self.make(part, deep)]
        if op == "alt":
            fit = [p for p in arg if self.least(p) <= deep]
            return self.make(self.rng.choice(fit) if fit else min(arg, key=self.least), deep)
        if self.least(arg) > deep:
            return []
        return [t for _ in range(self.rng.choice([0, 0, 1] if op == "opt" else [0, 1, 1, 2])) for t in self.make(arg, deep)]


MODULES = {
    "main.fahr": "",
    "host.fahr": "",
    "private.fahr": "private.fahr:2:42: error: twice is not public: geometry.ifahr does not declare it",
    "missing.fahr": "missing.fahr:2:42: error: geometry has no nope",
    "nowhere.fahr": "frc: no module nowhere: there is no ./nowhere.ifahr",
    "twice.fahr": "twice.fahr:2:8: error: geometry is imported twice",
    "circle.fahr": "frc: these modules import each other: circle.a -> circle.b -> circle.a",
    "clash.fahr": "clash.fahr:2:16: error: area is brought in from two modules",
    "label.fahr": "frc cannot compile this yet: a label from another module",
    "unmatched.fahr": "half.ifahr:1:10: error: half.ifahr declares gone, and half.fahr does not",
}


def made_up(rules, count, rng):
    """Programs from the rules, and the same with a token left out, doubled, changed or moved."""
    maker = Maker(rules, rng)
    starts = list(grammar.STARTS.items())
    out = []
    while len(out) < count:
        kind, start = rng.choice(starts + starts[:1] * 3)
        maker.left = 1500
        toks = maker.make(rules[start], rng.randint(12, 34))
        # A ? that passes an error up is one only in front of some tokens, so any other is left out.
        toks = [t for t, after in zip(toks, toks[1:] + [";"]) if t != "?" or after in grammar.AFTER_TRY or start == "config" or ":" in toks]
        if not 3 < len(toks) < 250:
            continue
        if rng.random() < 0.4:
            i, j = rng.randrange(len(toks)), rng.randrange(len(toks))
            how = rng.randrange(4)
            if how == 0:
                del toks[i]
            elif how == 1:
                toks.insert(i, toks[i])
            elif how == 2:
                toks[i] = toks[j]
            else:
                toks[i], toks[j] = toks[j], toks[i]
        lines = [" ".join(toks[k:k + 12]) for k in range(0, len(toks), 12)]
        tail = "\nstruct Box { bool a ; }\nenum Kind { one }\n" if kind != "fahr-config" else "\n"
        out.append((f"made up, {len(out) + 1}", kind, "\n".join(lines) + tail))
    return out


def expected(rules, keywords, src, start):
    """How many readings there are, and the tree, or the line of the token that does not fit."""
    try:
        toks = grammar.lex(src, keywords)
    except grammar.Bad:
        return 0, None
    t = Tree(rules, toks)
    n = t.p.ends(("rule", start), 0).get(len(toks), 0)
    if n == 1:
        return 1, t.text(start)
    far = t.p.far
    return n, toks[far][2] if far < len(toks) else src.rstrip().count("\n") + 1


def main():
    sys.setrecursionlimit(100000)
    args = sys.argv[1:]
    count = int(args[args.index("--random") + 1]) if "--random" in args else 200
    seed = int(args[args.index("--seed") + 1]) if "--seed" in args else 1
    build()
    import tables
    rules, keywords = tables.load()
    with open(os.path.join(ROOT, "docs", "grammar.md"), encoding="utf8") as f:
        page = f.read()
    cases = [(f"grammar.md, {kind} example {n}", kind, code)
             for n, (kind, code) in enumerate(re.findall(r"```((?:i?fahr|fahr-config)(?:-refused)?)\n(.*?)```", page, re.S), 1)]
    for path in sorted(glob.glob(os.path.join(ROOT, "examples", "*.fahr"))):
        with open(path, encoding="utf8") as f:
            cases.append((os.path.relpath(path, ROOT), "fahr", f.read()))
    cases += [(f"odd value {value!r}", "fahr", f"ngc void f() {{ x = {value}; }}\n") for value in ODD]
    cases += [(f"program {code!r}", "fahr", code + "\n") for code in WHOLE]
    fixed = len(cases)
    cases += made_up(rules, count, random.Random(seed))
    bad, refusals = [], 0
    for code, part in [*WRONG.items(), *PROOFS.items()]:
        status, out = run("check", "a.fahr", code.replace("$", "ngc void f() {") + "\n")
        if status != int(part != "") or part not in out or part and (not out.startswith("a.fahr:") or out.count("\n") != 1):
            bad.append(f"{code!r}: should {'say ' + repr(part) if part else 'be all right'}, and gives {status} and {out!r}")
    for code, part in CONTRACTS.items():
        status, out = run("check", "a.fahr", code.replace("$", "ngc void f() {") + "\n")
        if status != int(part != "" and not part.startswith("warning: ")) or part not in out or not part and out:
            bad.append(f"{code!r}: should {'say ' + repr(part) if part else 'be all right'}, and gives {status} and {out!r}")
    for config, name, part in OPTIONS:
        status, out = run(f"options {name}", "fahr.config", config + "\n")
        if out != part + "\n" if status == 0 else part not in out or not out.startswith("fahr.config:"):
            bad.append(f"fahr.config {config!r} for {name}: should give {part!r}, and gives {status} and {out!r}")
    for options, code, part in CASES:
        status, out = run(f"check {options}", "a.fahr", code.replace("$", "ngc void f() {") + "\n")
        if status != int(part != "") or part not in out:
            bad.append(f"{code!r} with {options!r}: should {'say ' + repr(part) if part else 'be all right'}, and gives {status} and {out!r}")
    for code, part in TOLD.items():
        status, out = run("read", "a.fahr", code + "\n")
        if status != 1 or part not in out or not out.startswith("a.fahr:") or out.count("\n") != 1:
            bad.append(f"{code!r}: should say {part!r}, and gives {status} and {out!r}")
    for k, (name, kind, code) in enumerate(cases):
        marked = kind.endswith("-refused")
        kind = kind.removesuffix("-refused")
        status, out = run("tree", NAMES[kind], code)
        n, want = expected(rules, keywords, code, grammar.STARTS[kind])
        where = f"{name}, seed {seed}" if k >= fixed else name
        if n > 1:
            bad.append(f"{where}: the grammar has {n} readings of it:\n{code}")
        elif n == 0:
            refusals += 1
            if status != 1 or not out.startswith(f"{NAMES[kind]}:"):
                bad.append(f"{where}: should be refused, and gives {status} and {out[:200]!r}:\n{code}")
            elif marked and want is not None and int(out.split(":")[1]) != want:
                bad.append(f"{where}: the error is on line {out.split(':')[1]}, not {want}: {out}")
        elif status != 0 or marked:
            bad.append(f"{where}: refused: {out}{code}" if status else f"{where}: should be refused")
        elif out != want:
            a, b = out.split("\n"), want.split("\n")
            d = next((d for d in range(min(len(a), len(b))) if a[d] != b[d]), min(len(a), len(b)))
            bad.append(f"{where}: part {d} of the tree differs: frc has {a[d - 3:d + 3]}, and the grammar {b[d - 3:d + 3]}")
    # Modules, which the launcher finds: tests/modules has a program, the modules it imports, and programs that import them wrongly
    for name, part in MODULES.items():
        r = subprocess.run([os.path.join(ROOT, "frc", "frc"), "check", name], cwd=os.path.join(ROOT, "tests", "modules"), capture_output=True, text=True, timeout=300)
        out = r.stdout + r.stderr
        if r.returncode != int(part != "") or part not in out or not part and out:
            bad.append(f"tests/modules/{name}: should {'say ' + repr(part) if part else 'be all right'}, and gives {r.returncode} and {out!r}")
    if bad:
        sys.exit("\n".join(bad[:10] + [f"{len(bad)} of {len(cases)} are wrong"]))
    print(f"frc: {fixed} programs and examples and {count} made-up ones, each with the tree it should have, or refused, as {refusals} are. {len(WRONG)} checks of names and types, {len(PROOFS)} of proofs, {len(CONTRACTS)} of contracts and loops, and {len(OPTIONS) + len(CASES)} of fahr.config and recursion, and {len(MODULES)} of modules")


if __name__ == "__main__":
    main()
