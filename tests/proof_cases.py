"""Small programs about what has to be proved: the source, and a part of what frc says, or nothing where it takes the program. $ stands for a function's start, ngc void f() {
The first two are holes that microFahr's checker had. tests/check_frc.py runs them."""

A = "global { ngc panic u8[4] a; } "
G = "global { ngc i64 in 0..1000 g; ngc panic u8[4] a; } ngc bool w() { g = 900; ret true; } "
KNOWN = "if (a is Undefined) { ret 0; } "
INSIDE = "this index is not proved to be inside the array, whose length is"

PROOFS = {
    G + "$ if (g < 4 and w()) { a[g] = 1; } }": INSIDE + " 4",
    A + "ngc void h(i64 in 0..1000 n) { i64 in 0..1000 i = n; if (i > 3) { ret; } else { i = 900; } a[i] = 1; }": INSIDE,
    G + "$ if (w() and g < 4) { a[g] = 1; } }": "",
    G + "$ if (g < 4) { bool b = w(); a[g] = 1; } }": INSIDE,
    A + "ngc void h(i64 in 0..1000 n) { if (n > 3) { ret; } else { a[n] = 1; } a[n] = 2; }": "",

    # One too far
    A + "ngc void h(i64 in -9..99 n) { if (n >= 0 and n <= 4) { a[n] = 1; } }": INSIDE,
    A + "ngc void h(i64 in -9..99 n) { if (n >= 0 and n <= 3) { a[n] = 1; } }": "",
    A + "ngc void h(i64 in -9..99 n) { if (n > -2 and n < 4) { a[n] = 1; } }": INSIDE,
    A + "ngc void h(i64 in -9..99 n) { if (n > -1 and n < 4) { a[n] = 1; } }": "",
    A + "ngc void h(i64 in -9..99 n) { if (4 < n or n < 0) { ret; } a[n] = 1; }": INSIDE,
    A + "ngc void h(i64 in -9..99 n) { if (4 <= n or n < 0) { ret; } a[n] = 1; }": "",
    A + "$ for (panic i64 i = 0; i <= 4; i++) { a[i] = 1; } }": INSIDE,
    A + "$ for (panic i64 i = 0; i < 5; i++) { a[i] = 1; } }": INSIDE,
    A + "$ for (panic i64 i = 0; i < 4; i++) { a[i] = 1; } }": "",
    A + "$ for (panic i64 i = 3; i >= 0; i--) { a[i] = 1; } for (panic i64 i = 4; i > 0; i--) { a[i - 1] = 1; } }": "",
    A + "$ for (panic i64 i = 3; i >= -1; i--) { a[i] = 1; } }": INSIDE,

    # Overflow modes
    "$ panic u8 a = 200; panic u8 b = a + 100; }": "this could go past the ends of panic u8",
    "$ clamp u8 a = 200; a = a + 100; modulo u8 b = 200; b = b + 100; assertive u8 c = 200; c = c + 100; }": "",
    "$ clamp u8 a = 200; a = a - 250; panic u8[1] x = 0; x[a] = 1; }": "",
    "$ clamp u8 a = 200; a = a - 195; panic u8[5] x = 0; x[a] = 1; }": INSIDE + " 5",
    "ngc void g(clamp i64 in 0..5 a) { panic u8[5] x = 0; a = a * 7; x[a] = 1; }": "",
    "ngc void g(modulo i64 in 0..5 a) { panic u8[5] x = 0; a = a * 7; x[a] = 1; }": "",
    "ngc void g(i64 in 0..5 a) { a = a * 7; }": "this is not proved to be inside i64 in 0..5",
    "ngc void g(i64 in 0..5 a) { a = a * 7 / 8; }": "",
    "ngc void g(panic i64 a) { clamp i64 b = a; }": "this could be Undefined, and goes to clamp i64, which cannot hold it",
    "ngc void g(panic i8 a) { if (a is Undefined) { ret; } modulo i8 b = a; b = b * 2; if (b < 3) { } }": "",
    "ngc void g(modulo i8 a) { panic i8 b = a; if (b < 3) { } }": "this could be Undefined, and is used in a comparison",
    "ngc void g(modulo i8 a) { if (a > -128) { panic i8 b = a; if (b < 3) { } } }": "",

    # Conditions inside expressions
    "ngc panic i64 g(panic i64 a) { " + KNOWN + "ret if (a > 0) 10 / a else 0; }": "",
    "ngc panic i64 g(panic i64 a) { " + KNOWN + "ret a > 0 ? 10 / a : 10 / (a - 1); }": "this could be Undefined, and is a divisor",
    "ngc panic i64 g(i64 in -9..9 a) { ret a > 0 ? 10 / a : 10 / (a - 1); }": "",
    "ngc panic i64 g(panic i64 a) { " + KNOWN + "ret 10 / a; }": "this divisor is not proved to be other than 0",
    "ngc panic i64 g(panic i64 a) { if (a is Undefined or a <= 0) { ret 0; } ret 10 / a; }": "",

    # A value on every way
    "ngc panic i64 g(bool b) { panic i64 x; if (b) { x = 1; } ret x; }": "this does not have a value on every way to here: x",
    "ngc panic i64 g(bool b) { panic i64 x; if (b) { x = 1; } else { x = 2; } ret x; }": "",
    "ngc panic i64 g(bool b) { panic i64 x; if (b) { x = 1; } else { ret 0; } ret x; }": "",
    "ngc panic i64 g(bool b) { panic i64 x; if (b) { ret 0; } else { x = 1; } ret x; }": "",
    "ngc panic i64 g(bool b) { panic i64 x; unbound while (b) { x = 1; } ret x; }": "does not have a value",
    "ngc panic i64 g(bool b) { if (b) { ret 1; } }": "g can come to its end without giving anything back",
    "ngc panic i64 g(bool b) { if (b) { ret 1; } else { ret 2; } }": "",
    "ngc panic i64 g(panic i64 a) { panic i64 b = a else { a = 1; }; ret b; }": "an else after a value has to leave",

    "global { ngc panic i32 g; } $ g--; if (g is Undefined) { ret; } if (g >= 0) { } }": "",
    "ngc void h(panic i8 a) { a++; panic i8 b = -a; if (b is Undefined) { ret; } if (b >= 0) { } }": "",

    # Calls
    "ngc panic i64 g() { ret h(); } ngc panic i64 h() { ret g(); }": "this call can lead back to the same function",
    "ngc void g() { g(); }": "recursion is off",
    "ngc void g() { } ngc void h() { g(); g(); } $ g(); h(); }": "",
    A + "ngc void e(edit panic u8[] p) { a[0] = 1; } $ e(a); }": "this global is lent to e, and e uses it by its own name too",
    A + "ngc void d() { a[0] = 1; } ngc void e(read panic u8[] p) { d(); } $ e(a); }": "this global is lent to e, and d writes it by its own name",
    A + "ngc void e(read panic u8[] p) { panic u8 x = a[0]; } $ e(a); }": "",
    "ngc void e(edit panic i64 a, read panic i64 b) { } $ panic i64 x = 1; e(x, x); }": "this is lent twice",
    "ngc void e(read panic i64 a, read panic i64 b) { } $ panic i64 x = 1; e(x, x); }": "",
    "ngc void g(read panic u8[] a, read panic u8[] b) { for (panic i64 i = 0; i < a.len; i++) { panic u8 c = b[i]; } }": "Test it first, like if (i in 0..a.len)",
    "host void h(panic i64 a) = 1; ngc void g(panic i64 a) { h(a); }": "this could be Undefined, and goes to a host call",

    # Bits
    "ngc void g(panic u8 a) { panic u8 b = a << 3; b = b >> 7; }": "",
    "ngc void g(panic u8 a) { panic u8 b = a << 8; }": "this amount is not proved to be smaller",
    "ngc void g(panic i64 n, modulo u8 a) { if (n is Undefined) { ret; } a = a << n; }": "this amount is not proved",
    "ngc void g(panic i64 n, modulo u8 a) { if (n is Undefined) { ret; } if (n in 0..8) { a = a << n; } }": "",

    # A u64 can be past an i64
    "ngc void g(modulo u64 a) { panic i64 b = a as panic i64; if (b < 3) { ret; } }": "this could be Undefined, and is used in a comparison",
    "ngc void g(modulo u64 a) { if (a < 5000000000000000000) { panic i64 b = a as panic i64; if (b < 3) { ret; } } }": "this could be Undefined",
    "ngc void g(modulo u64 a) { if (a < 1000) { panic i64 b = a as panic i64; if (b < 3) { ret; } } }": "",
    "ngc void g(modulo u64 a) { panic u8[4] x = 0; modulo i64 b = a as modulo i64; if (b < 4) { x[b] = 1; } }": INSIDE,
    "ngc void g(modulo u64 a) { panic u8[4] x = 0; clamp i64 b = a as clamp i64; if (b < 4) { x[b] = 1; } }": "",
    "ngc void g(modulo i64 a) { if (a >= 0) { panic u64 b = a as panic u64; b = b / 2; } }": "",
}
