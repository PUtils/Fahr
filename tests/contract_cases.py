"""Contracts, and loops that have to end: a program, and a part of what frc says, or nothing. A part that starts with warning: is for a program that frc takes.
tests/check_frc.py runs these."""

END = "nothing shows that this loop ends"
KEEP = "is not shown to keep what f requires: "
SHOW = "warning: frc cannot show this, and does not use it"
UNDEF = "this could be Undefined"
INSIDE = "this index is not proved to be inside the array"
F = "ngc panic i64 f(panic i64 n) "
AT = "ngc void f(edit panic u8[] a, panic i64 i) requires i in 0..a.len { a[i] = 1; } "
LOOP = "for (panic i64 i = 0; i < 10; i++) "

CONTRACTS = {
    # requires holds in the function, and is shown at each call.
    F + "requires n >= 0 and n < 4 { panic u8[4] a = 0; a[n] = 1; ret 0; } ngc void g() { panic i64 x = f(3); }": "",
    F + "requires n >= 0 and n < 5 { panic u8[4] a = 0; a[n] = 1; ret 0; }": INSIDE,
    F + "requires n in 0..4 { ret 0; } ngc void g() { panic i64 x = f(4); }": KEEP + "n in 0..4",
    F + "requires n in 0..4 { ret 0; } ngc void g(i64 in 0..9 k) { if (k < 4) { panic i64 x = f(k); } }": "",
    F + "requires n in 0..4 { ret 0; } ngc void g(i64 in 0..9 k) { if (k < 5) { panic i64 x = f(k); } }": KEEP,
    F + "requires n in 0..4 { ret 0; } ngc void g(panic i64 k) { panic i64 x = f(k); }": KEEP,
    F + "requires not (n < 0 or n > 3) { panic u8[4] a = 0; a[n] = 1; ret 0; } ngc void g() { panic i64 x = f(3); x = f(0); }": "",
    F + "requires not (n < 0 or n > 3) { ret 0; } ngc void g() { panic i64 x = f(4); }": KEEP,
    F + "requires n < 0 or n > 3 { ret 0; } ngc void g() { panic i64 x = f(4); x = f(-1); }": "",
    F + "requires n < 0 or n > 3 { ret 0; } ngc void g() { panic i64 x = f(3); }": KEEP,
    F + "requires n < 0 implies n == -1 { ret 0; } ngc void g() { panic i64 x = f(3); x = f(-1); }": "",
    F + "requires n < 0 implies n == -1 { ret 0; } ngc void g() { panic i64 x = f(-2); }": KEEP,
    F + "requires n is Undefined or n > 3 { ret 0; } ngc void g() { panic i64 x = f(4); }": "",
    F + "requires not (n is Undefined) { if (n > 3) { } ret 0; } ngc void g(panic i64 k) { panic i64 x = f(k); }": KEEP,
    F + "requires n > 0 { n = 0; panic u8[4] a = 0; ret 4 / n; }": "this divisor",
    F + "requires n > 0 { ret 4 / n; }": "",
    "ngc panic i64 f(panic i64 a, panic i64 b) requires a > 3 requires b < 3 { ret 0; } ngc void g() { panic i64 x = f(4, 3); }": KEEP + "b < 3",
    AT + "ngc void g() { panic u8[5] b = 0; f(b, 4); }": "", AT + "ngc void g() { panic u8[5] b = 0; f(b, 5); }": KEEP, AT + "ngc void g() { panic u8[5] b = 0; f(b, -1); }": KEEP,
    AT + "ngc void g(edit panic u8[] c) { for (panic i64 j = 0; j < c.len; j++) { f(c, j); } }": "",
    AT + "ngc void g(edit panic u8[] c, edit panic u8[] d) { for (panic i64 j = 0; j < c.len; j++) { f(d, j); } }": KEEP,
    AT + "ngc void g(edit panic u8[] c) { for (panic i64 j = 0; j <= c.len; j++) { f(c, j); } }": KEEP,
    "ngc void f(read panic u8[] a) requires a.len > 3 { } ngc void g() { panic u8[4] b = 0; f(b); }": "", "ngc void f(read panic u8[] a) requires a.len > 3 { } ngc void g() { panic u8[3] b = 0; f(b); }": KEEP,
    "ngc void f(read panic u8[] a) requires a.len > 3 { panic u8 b = a[3]; }": INSIDE,
    "ngc panic i64 main() requires 1 < 0 { ret 0; }": "a program starts here",

    # ensures is shown where something is given back, and holds after a call.
    F + "ensures ret > 5 { ret 6; } ngc void g() { panic i64 x = f(3); if (x > 2) { } panic i64 y = 1 / x; }": "",
    F + "ensures ret > 5 { ret n; }": SHOW,
    F + "ensures ret > 5 { ret n; } ngc void g() { panic i64 x = f(3); if (x > 2) { } }": UNDEF,
    F + "ensures ret > 5 { if (n is Undefined) { ret 6; } ret if (n > 5) n else 7; } ngc void g() { panic i64 x = f(3); if (x > 2) { } }": "",
    F + "ensures ret > 5 { if (n is Undefined) { ret 5; } ret if (n > 5) n else 7; }": SHOW,
    F + "requires n in 0..10 ensures ret in n..20 { ret n + 1; } ": SHOW,
    F + "requires n in 0..10 ensures ret in 1..11 { ret n + 1; } ngc void g() { panic u8[11] a = 0; a[f(9)] = 1; }": "",
    F + "requires n in 0..10 ensures ret in 1..11 { ret n + 1; } ngc void g() { panic u8[10] a = 0; a[f(9)] = 1; }": INSIDE,
    F + "ensures n is Undefined or ret >= 0 { ret if (n is Undefined) -1 else 1; }": SHOW,
    "ngc panic i64 f(panic i64 n) ensures n > 3 { n = 4; ret 0; } ngc void g(panic i64 k) { panic i64 x = f(k); panic i64 y = 1 / k; }": UNDEF,
    "ngc panic i64 f(i64 in 0..9 n) ensures ret > n { n = 0; ret 1; } ngc void g() { panic i64 x = f(8); panic u8[3] a = 0; if (x is Undefined) { ret; } if (x < 9) { a[x - 8] = 1; } }": INSIDE,
    "global { ngc i64 in 0..9 t; } ngc void f() ensures t > 3 { t = 4; } ngc void g() { f(); }": "", "global { ngc i64 in 0..9 t; } ngc void f() ensures t > 3 { if (t < 3) { ret; } t = 4; }": SHOW,

    # A parameter that the function writes is not the argument any more, and one lent to edit is not what it was.
    "ngc panic i64 f(i64 in 0..9 n) ensures ret > n { n = 0; ret 1; } ngc void g() { panic i64 x = f(8); panic u8[12] a = 0; if (x is Undefined) { ret; } if (x < 20) { a[x - 9] = 1; } }": INSIDE,
    "ngc panic i64 f(edit i64 in 0..9 n) ensures ret > n { n = 0; ret 1; } ngc void g() { i64 in 0..9 k = 8; panic i64 x = f(k); panic u8[12] a = 0; if (x < 20) { a[x - 9] = 1; } }": INSIDE,
    "ngc panic i64 f(i64 in 0..9 n) ensures ret > n { ret n + 1; } ngc void g() { panic i64 x = f(8); }": SHOW,
    "ngc panic i64 f(read panic i64 n) requires n == 8 ensures ret == n { ret 8; } ngc void g() { panic i64 k = 8; panic u8[9] a = 0; a[f(k)] = 1; }": "",
    # Undefined is not a number that fits.
    "ngc void f(panic i8 n) requires n <= 127 { if (n > 1) { } } ngc void g(panic i8 k) { f(k); }": KEEP,

    # An invariant is shown before the loop and after each turn.
    "$ panic i64 c = 0; " + LOOP + "invariant c >= 0 { if (c < 100) { c = c + 2; } } if (c == 3) { } }": "",
    "$ panic i64 c = 0; " + LOOP + "{ if (c is Undefined) { ret; } if (c < 100) { c = c + 2; } } if (c == 3) { } }": UNDEF,
    "$ panic i64 c = -1; " + LOOP + "invariant c >= 0 { if (c < 100) { c = 2; } } }": UNDEF, "$ i64 in -9..9 c = -1; " + LOOP + "invariant c >= 0 { c = 2; } }": SHOW,
    "$ i64 in -9..9 c = 1; " + LOOP + "invariant c >= 0 { c = -2; } }": SHOW, "$ i64 in -9..9 c = 1; panic u8[9] a = 0; " + LOOP + "invariant c >= 0 { a[c] = 1; c = 8 - c; } a[c] = 1; }": "",
    "$ i64 in -9..9 c = 1; panic u8[9] a = 0; " + LOOP + "invariant c >= 0 { a[c] = 1; if (i == 3) { c = -1; continue; } } }": INSIDE,
    "$ i64 in -9..9 c = 1; panic u8[9] a = 0; " + LOOP + "invariant c >= 0 { a[c] = 1; if (i == 3) { c = -1; break; } } }": "",
    "$ i64 in -9..9 c = 1; panic u8[9] a = 0; " + LOOP + "invariant c >= 0 { if (i == 3) { c = -1; break; } } a[c] = 1; }": INSIDE,
    # The second holds only with the first, and the first does not hold.
    "$ i64 in -9..9 c = 1; i64 in -9..9 d = 1; " + LOOP + "invariant c >= 0 invariant d >= 0 { d = c; c = -1; } panic u8[9] a = 0; a[d] = 1; }": INSIDE,
    "$ i64 in -9..9 c = 1; i64 in -9..9 d = 1; " + LOOP + "invariant c >= 0 invariant d >= 0 { d = c; c = 5; } panic u8[9] a = 0; a[d] = 1; }": "",
    "$ i64 in 0..9 c = 1; outer: " + LOOP + "invariant c < 5 { for (panic i64 j = 0; j < 3; j++) { c = 7; if (j == 1) { continue outer; } c = 3; } } panic u8[5] a = 0; a[c] = 1; }": INSIDE,
    "$ i64 in -9..9 c = 1; i64 in -9..9 d = 1; panic u8[9] a = 0; " + LOOP + "invariant c >= 0 invariant d >= 0 { a[d] = 1; d = c; c = -1; } }": INSIDE,
    # After a loop with no break, its condition does not hold.
    "$ i64 in 0..20 i = 0; while (i < 10) { i = i + 1; } panic i64 y = 1 / i; }": "", "$ i64 in 0..20 i = 0; while (i < 10) { if (i == 0) { break; } i = i + 1; } panic i64 y = 1 / i; }": "this divisor",

    "$ i64 in -9..9 c = -1; i64 in 0..9 i = 0; while (i < 5) invariant c >= 0 { i = i + 1; } panic u8[9] a = 0; a[c] = 1; }": INSIDE,
    "$ i64 in -9..9 c = -1; panic u8[9] a = 0; i64 in 0..9 i = 0; while (i < 5) invariant c >= 0 { a[c] = 1; c = 2; i = i + 1; } }": INSIDE,
    "$ i64 in -9..9 c = 1; panic u8[9] a = 0; i64 in 0..9 i = 0; while (i < 5) invariant c >= 0 { a[c] = 1; c = 2; i = i + 1; } }": "",

    # What both ways through an if say
    "ngc void h(bool b) { i64 in 0..9 c = 0; if (b) { c = 3; } panic i64 x = 4 / c; }": "this divisor", "ngc void h(bool b) { i64 in 0..9 c = 3; if (b) { c = 0; } panic i64 x = 4 / c; }": "this divisor",
    "ngc void h(bool b, panic i64 p) { if (b) { p = 1; } if (p < 3) { } }": UNDEF, "ngc void h(bool b, panic i64 p) { if (b) { p = 1; } else { p = 2; } if (p < 3) { } }": "",
    "ngc void h(bool b, panic i64 p) { panic i64 q = 1; if (b) { q = p; } if (q < 3) { } }": UNDEF,
    "ngc void h(bool b) { i64 in 0..9 c = 2; if (b) { c = 1; } panic u8[4] a = 0; a[c] = 1; }": "", "ngc void h(bool b) { i64 in 0..9 c = 8; if (b) { c = 1; } panic u8[4] a = 0; a[c] = 1; }": INSIDE,
    "ngc void h(bool b) { i64 in 0..9 c = 8; if (b) { c = 1; } else { c = 3; } panic u8[4] a = 0; a[c] = 1; }": "", "ngc void h(bool b) { i64 in 0..9 c = 8; if (b) { b = false; } else { c = 3; } panic u8[4] a = 0; a[c] = 1; }": INSIDE,
    "ngc void h(bool b) { i64 in 0..9 c = 8; if (b) { c = 1; if (b) { c = 5; } } else { c = 3; } panic u8[4] a = 0; a[c] = 1; }": INSIDE,
    "ngc void h(bool b, i64 in 0..9 c) { if (b) { c = 1; } else { if (c > 2) { ret; } } panic u8[4] a = 0; a[c] = 1; }": "",

    # Loops that end
    "$ unbound while (true) { } }": "", "$ while (true) { } }": END, "$ while (true) { ret; } }": "", "ngc void h(bool b) { while (b) { b = not b; } }": END, "ngc void h(bool b) { unbound while (b) { b = not b; } }": "",
    "$ i64 in 0..20 i = 0; while (i < 10) { i++; } }": "", "$ i64 in 0..20 i = 0; while (i < 10) { if (i > 3) { i++; } } }": END, "$ i64 in 0..20 i = 0; while (i < 10) { if (i > 3) { i++; } i++; } }": "", "$ i64 in 0..11 i = 0; while (i < 10) { if (i > 3) { i++; } i++; } }": "this is not proved",
    "$ i64 in 0..20 i = 0; while (i < 10) { if (i == 3) { continue; } i++; } }": END, "$ i64 in 0..20 i = 19; while (i > 0) { i--; } }": "", "$ i64 in 0..20 i = 1; while (i > 0) { if (i < 19) { i++; } } }": END,
    "$ i64 in 0..20 i = 19; while (i > 0) { i = i / 2; } }": "", "$ i64 in 0..20 i = 19; while (i >= 0) { i = i / 2; } }": END, "$ modulo u8 i = 0; while (i < 255) { i++; } }": "", "$ for (modulo u8 i = 0; i <= 255; i++) { } }": END,
    "$ clamp i8 i = 0; while (i <= 127) { i = i + 1; } }": END, "ngc void h(panic u8[4] a) { panic i64 i = 0; while (i < a.len) invariant i >= 0 { i = i + 1; } }": "",
    "$ i64 in 0..20 lo = 0; i64 in 0..20 hi = 9; while (lo < hi) decreases hi - lo { if (lo == 3) { hi = 0; } else { lo = lo + 1; } } }": SHOW,
    "$ i64 in 0..20 lo = 0; i64 in 0..20 hi = 19; while (lo < hi) decreases hi - lo { lo = lo + 1; } }": "", "$ i64 in 0..20 lo = 0; i64 in 0..20 hi = 19; while (lo < hi) decreases lo - hi { lo = lo + 1; } }": SHOW,
    "$ for (i64 in 0..20 i = 0; i < 10; i++) { i = 3; } }": END, "ngc void e(edit i64 in 0..20 a) { a = 0; } $ i64 in 0..20 i = 0; while (i < 10) { e(i); if (i > 9) { ret; } i++; } }": END, "ngc void e(edit i64 in 0..20 a) { a = 0; } $ for (i64 in 0..20 i = 0; i < 10; i++) { e(i); } }": "this is not proved", "ngc void e(edit i64 in 0..20 a) { a = 0; } $ i64 in 0..20 i = 0; while (i < 10) { e(i); } }": END, "$ i64 in 0..20 i = 0; for (; i < 10; i++) { if (i == 5) { continue; } } }": "",

    # What frc does not check yet, once for each function
    "ngc void f(read panic i64[] a) requires forall (i in 0..a.len) a[i] > 0 ensures old(a[0]) == 1 ensures g(a) { }": "warning: this has a call, forall, exists or old, which frc does not check yet, as do 2 more here",
    F + "requires n + 1 { ret 0; }": "a contract is a bool", F + "requires m > 1 { ret 0; }": "not declared: m",
    "$ reverse(\"00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff\") { } }": "warning: the key is in the program, next to the code it locks",
    "$ panic i32 s = 1; try { reverse(from(s)) { } } catch (Undefined) { } }": "warning: this value has few bits, so the key made from it is easy to guess",
}
