<h1><img src="logo/fahr-mark.svg" alt="" height="32"> Fahr</h1>

**Status: designed, 2026-12-03. [The compiler](../frc/README.md) compiles Fahr's core, and not yet the rest.** This page is what is decided about Fahr: its syntax, what it means, its library and its tools. The shape of a
program is in [the grammar](grammar.md), and [the core's meaning](../hol) is being defined in HOL4. A few questions are [still open](#what-is-still-open).

Links to nanoFahr go to its `main` branch. Links to microFahr's proof work go to its `pr1nted/prover-in-mfc` branch, where it is.

## How decisions are made

**Fahr's syntax and semantics are designed, not derived.** This page lays out options, their costs and a recommendation, and a
recommendation is input to a decision, not the decision. An item is under [Decided](#decided) only if it has been decided, here or
on a page that records decisions. Anything else is open.

## What Fahr is

The language above [nanoFahr](https://github.com/PUtils/nanoFahr). It compiles to nanoFahr bytecode, and runs inside its sandbox.
[microFahr](https://github.com/PUtils/microFahr) is its first thin slice, built to find out what real code needs, and Fahr extends it.

**microFahr is minimal on purpose.** That is why it has no `switch` or `case`, no bitwise operators, no `const` and no generics. Fahr
adds most such things on top, along with what microFahr left for Fahr: `gc` and `ngc`, overflow modes, loops that must end, inline `lang`
blocks, hot reload, modules and threads. ENOUGH!, the
planned engine, is to be written in Fahr.

## The rule

From [nanoFahr's roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#rule-equivalence-is-a-theorem):

> A language above nanoFahr is equivalent to what it compiles to only once that compiler has a proof that it preserves behaviour.

For Fahr this means two things:

- **Fahr's meaning is a definition in HOL4 from the start.** Not prose that is formalised later. microFahr's
  [proof plan](https://github.com/PUtils/microFahr/blob/pr1nted/prover-in-mfc/proof/README.md) already says Fahr extends the same
  definitions, and its `slice` theory is the start of them. A reference page states a fact about the definition.
- **Until a compiler is proved against that definition, Fahr "compiles to" nanoFahr bytecode.** It is not "equivalent to" it.
  Passing tests and self-hosting do not change that. Isolation does not depend on it: a compiler bug gives a wrong program, not an
  escape.

## Decided

Each section says when it was decided.

### Fahr extends microFahr

**Decided 2026-11-22.** Fahr is an extension of microFahr. microFahr is minimal on purpose, and Fahr adds to it, such as
`switch` and `case` and bitwise operators. This matches microFahr's
[design](https://github.com/PUtils/microFahr/blob/main/docs/design.md), which says everything valid in microFahr should stay valid in
Fahr, and its [proof plan](https://github.com/PUtils/microFahr/blob/pr1nted/prover-in-mfc/proof/README.md), which says Fahr extends
the same definitions.

**What carries over,** as a result:

| Work | In Fahr |
|---|---|
| `slice` in HOL4: `i64` with `Undefined`, locals, `if`, `while`, read-only arrays, calls, and `compiled_program_correct` | The core of Fahr's definition |
| `sliceRules`: `while_rule`, `while_terminates`, call rules, `interp` | Kept, extended |
| `mfc --proofs`: items, invariants, generated loop checks proved with no proof written | Kept, as Fahr's front end grows |
| The checker's rules: ranges, `Undefined`, borrows | Kept, and stated in HOL as microFahr's plan step 4 |
| 86 reference pages, checked by `tests/check_reference.py` | The base of Fahr's reference, with pages added |
| Life, the fire, `sum_to`, `count` | Test programs from day one |
| `mfc`, C built with CompCert | A base for Fahr's first compiler, which is [written in microFahr](#the-compiler-and-the-prover) and built with `mfc` |

**Where a `.mfahr` program is not yet Fahr.** Three decided rules make a valid `.mfahr` file invalid Fahr as it stands: every
function needs `gc` or `ngc`, every integer type needs its overflow mode, and a loop not proved to end is an error. In full:

| microFahr | In Fahr |
|---|---|
| Functions have no `gc` or `ngc` | Decided: every function must have one |
| `while (go) { ... }` is allowed | Decided: a loop not proved to end is an error, unless `unbound` |
| `-` continues a name, `my-value` | Decided: the same, [names](#names-and-returns) |
| Recursion refused | Decided: refused unless enabled, [recursion](#recursion) |
| A plain signed type spreads `Undefined`, a plain unsigned one must be proved not to wrap | Decided: every integer type has its [overflow mode](#overflow-modes) written. `panic` does both of these |
| Arithmetic wraps if either operand is `modulo` | Decided: the [destination's mode](#overflow-modes) decides |

**Open:** whether more breaks are added. No tool that applies them is planned.

### Number widths

**Decided 2026-11-22.** Every integer and float width goes up to 256 bits, and floats go down to 8.

| Kind | Types |
|---|---|
| Signed integers | `i8`, `i16`, `i32`, `i64`, `i128`, `i256` |
| Unsigned integers | `u8`, `u16`, `u32`, `u64`, `u128`, `u256` |
| IEEE 754 floats | `f16`, `f32`, `f64`, `f128`, `f256`: binary16, binary32, binary64, binary128 and binary256 |
| 8-bit floats | `f8p` and `f8r`, below |

**The two 8-bit floats** are the formats of the OCP 8-bit floating point specification:

| Type | Format | Bits: sign, exponent, mantissa | Range | Special values |
|---|---|---|---|---|
| `f8p`, more precision | OCP E4M3 | 1, 4, 3 | ±448 | No infinity. NaN only |
| `f8r`, more range | OCP E5M2 | 1, 5, 2 | ±57344 | As IEEE: ±infinity and NaN |

IEEE P3109 is still standardising 8-bit formats, so these follow OCP's, which hardware already implements.

**How they run.** Fahr's compiler emits sequences of nanoFahr's existing instructions, and the machine does not change.

- **Floats up to `f32`** are computed in `f64` and rounded once to their width, as nanoFahr already specifies `f32`. That is exact
  for add, subtract, multiply, divide and square root, because `f64`'s 53-bit significand is at least twice as wide as theirs plus
  two, so rounding twice gives the same answer as rounding once.
- **`f128`, `f256`, `i128`, `i256`, `u128` and `u256`** are several machine words, with their operations as sequences over them.

**Wide integers** (decided 2026-12-02). `i128`, `i256`, `u128` and `u256` have the same five [overflow modes](#overflow-modes), with the same meaning. `panic`'s `Undefined` is the
lowest value, as on every signed type. Each mode's page says what it costs on several words. `as` between any two integer types follows the target's
mode when a value does not fit.

**Literals** (decided 2026-12-02). A number is written the same for every type, and where it goes decides its type. One that does not fit is a compile error in every
mode. A float literal is rounded once, straight to its type:

```
modulo u256 big = 340282366920938463463374607431768211456;
f16 x = 1.5;
modulo u8 y = 300;              // compile error
```

**Floats** (decided 2026-12-02):

- **`round(x, how)` makes a float whole.** The ways are:

| Way | Gives |
|---|---|
| `ceiling` | The next whole number up |
| `floor` | The next whole number down |
| `banker` | The nearest, and a half goes to the even one: 2.5 gives 2 |
| `close` | The nearest, and a half goes away from 0, as learned in school: 2.5 gives 3 |
| `zero` | The next whole number towards 0 |
| `away` | The next whole number away from 0 |

- **NaN going into an integer** gives 0 in `clamp` and `modulo`, `Undefined` in `panic`, and stops in `assertive`.
- **An integer that a float cannot hold exactly** is rounded to the nearest, ties to even.
- **`f8p` may have an overflow mode written on it,** as an integer does, since it has no infinity to go to past ±448: `clamp f8p x`.
- **`%` works on floats,** as C's `fmod`.
- **`sin`, `cos`, `exp`, `log` and the rest** are in the standard library, written in Fahr, and correctly rounded for `f32` and `f64`, so every machine gives
  the same bits.

**Said each time** (decided 2026-12-03):

- **`round` always names its way.** `round(x)` is a compile error.
- **It gives what it goes to,** an integer or a float: `panic i64 a = round(2.5, banker);` and `f64 b = round(2.5, banker);`.
- **A float never becomes an integer with `as`.** `2.7 as i64` is a compile error, since it does not say how to round.
- **On `f8p`,** `clamp` stays at ±448, `panic` gives NaN and `assertive` stops. `modulo` and `wassertive` are not allowed. With no mode written, the result is NaN, as its
  specification gives.

### Infinite numbers: `infi` and `inff`

**Decided 2026-11-26.** `infi` is an integer and `inff` a decimal number, and both grow as their value needs more digits. They trade
speed for convenience: every operation is a loop over digits, and every value lives in allocated memory. They have no overflow modes.

- **Digits.** Both are a growing array of `u64`, each holding 18 decimal digits, base 10^18. Decimal, so `0.1` is exact in `inff`.
  `inff` also keeps the position of its dot. Conceptually each digit is 4 bits, 0 to 9, and `1111` marks the dot.
- **Precision is part of `inff`'s type.** `inff100` keeps 100 digits after the dot, and a division or root rounds to that.
  Plain `inff` has no limit, with a compile warning. A result that never ends, such as `1 / 3` or the square root of 2, is then
  `Undefined`.
- **Memory.** In an array, a struct or a local, each value is a handle of fixed size, its length and a pointer to its digits, so an
  array of `infi` keeps a fixed element size. The digits are freed when the value goes out of scope, under `gc` and `ngc` alike.
  When memory runs out, the value is `Undefined`.
- **`Undefined`** frees every digit and keeps one reserved digit, conceptually `1110` or any value no digit uses; in base 10^18,
  a `u64` of 10^18 or more. An `Undefined` `inff` keeps two reserved digits, one for the dot and one for the reason, where there is one. It spreads through arithmetic as on the other signed types.
- **Casts** are written with `as`, both ways. A value that does not fit its target follows the target's overflow mode: an `infi`
  of 300 digits stored in a `clamp i64` gives the largest `i64`.

```
infi big = 1;
for (i64 i = 1; i <= 100; i = i + 1) {
    big = big * (i as infi);      // 100!, 158 digits
}

inff20 third = (1 as inff20) / (3 as inff20);   // 0.33333333333333333333
inff exact = (1 as inff) / (4 as inff);         // 0.25
inff never = (1 as inff) / (3 as inff);         // Undefined: never ends

clamp i64 n = big as i64;   // the largest i64, as n clamps
```

**`i4` and `u4`** are ordinary 4-bit integers with the overflow modes, `i4` from −8 to 7 and `u4` from 0 to 15. Arrays pack them
two to a byte.

**What was left** (decided 2026-12-02):

- **`=` copies the digits,** so each value has one owner. `read` and `edit` avoid the copy.
- **`inff20 + inff100`** has the larger precision, with no `as`.
- **`inffN` rounds as [`round`](#number-widths) does.**
- **`inff` as a float** is rounded to the nearest. Past the float's range it is infinity.
- **A result that never ends** is found exactly, for division and roots only: a division whose reduced divisor has a prime factor other than 2 and 5, or a root of
  a number that is not a perfect power. `exp` and the like are not defined on plain `inff`.
- **An `Undefined` `infi` or `inff` records why,** where it can: the result never ends, the memory ran out, or the limit was passed. Where no reason is known it records
  none.
- **Literals** are written as any number, and are exact.
- **A limit on digits** is set in `fahr.config`. 0 is no limit, and a value is then `Undefined` only when memory runs out:

```
default infi(1000000) all;
default infi(0) file {
    // files here
}
```

- **`infi` and `inff` in a loop give a warning** about what they cost.

**Said each time** (decided 2026-12-03):

- **There is no limit on digits** unless `fahr.config` sets one. `default infi(1000000) all;` covers `inff` too.
- **How `inffN` rounds is always stated,** or it is a compile error: around the operation, as in `round(a / b, banker)`, or for a project or a file in `fahr.config`, with
  `default round(banker) all;`.
- **`slow` in front of a loop** accepts what `infi` and `inff` cost in it, and gives no warning: `slow for (...) { }`.

### Sizes, bit casts and no unions

**Decided 2026-11-26.**

**No `union`.** A value that is one of several kinds is an [`enum`](#sum-types-match-and-switch) with payloads, whose tag says
which case is live, so the compiler, `match` and the pointer maps always know. An `enum` may hold `infi`, `inff`, `str` and structs
that contain them, and frees them by its tag. An untagged union could not, and pointers in unions were already ruled out under
[memory](#memory).

**A bit cast** reads a value's bits as another type: `x as bits u32`. Both types must have the same `bitSize` and be plain bits,
meaning every bit pattern is a value: integers, floats, `i4`, `u4`, and arrays and structs made only of them. Not `bool`, `enum`,
range types, pointers, `infi` or `inff`.

```
f32 x = 1.5;
u32 b = x as bits u32;          // 0x3FC00000
f32 y = (b + 1) as bits f32;    // the next f32 after 1.5
```

**Sizes.** A byte is 8 bits on every target.

- **`bitSize(x)`** is the number of bits a value takes in memory, padding and an `enum`'s tag included. It takes a value:
  for an `i64` it is 64, for an `i4` it is 4, and for an `i4[10]` it is 40, as arrays pack them.
- **`byteSize(x)`** is `bitSize(x)` divided by `byteBits()`, rounded up, so for an `i4` it is 1.
- **`byteBits()`** is 8, the bits in a byte. It never changes, and the compiler folds it to a constant; it is there so code says
  why it divides.
- **On `infi` and `inff`** the size counts the handle and the digits allocated now, so it is known only at runtime and changes as
  the value grows. An array or a struct counts all its digits too.

```
i64 bytes = (bitSize(header) + byteBits() - 1) / byteBits();
infi big = choose(1000, 500);
i64 used = byteSize(big);       // the handle and its digits, now
```

**Layout** (decided 2026-12-02):

- **The compiler may reorder a struct's fields to save space.**
- **The bytes in the gaps are always 0,** so two equal values have equal bits.
- **Two `i4` or `u4` in an array share a byte,** so lending one element with `edit` is a compile error, as it has no address.
- **A bit cast into a `panic` type** can make its reserved value. The result needs proof before use, as any `panic` value.
- **The byte order** that a bit cast between an array and a wider integer sees is the machine's, unless `fahr.config` says otherwise:

```
endian machine all;         // the default
endian little all;
endian big file {
    // files here
}
```

nanoFahr is little-endian on every processor it runs on, so `machine` and `little` are the same there, and a program gives the same bits everywhere. They would
differ only for a target that is not nanoFahr.

**A struct's order** (decided 2026-12-03):

- **How the compiler reorders fields is its own choice,** and may change between its versions. So `bitSize` of a struct may change too, and no program should store it.
- **`ordered struct` keeps the order written,** laid out as C does, for a file format or C code:

```
ordered struct Header {
    modulo u8 kind;
    modulo u32 size;        // 3 bytes of 0 in front
}
```

- **A bit cast of a struct** sees its fields in the order written, with no gaps, whatever the order in memory.

### Struct literals

**Decided 2026-12-13.** A struct is written with its fields named, in any order: `Point { x: 1, y: 2 }`. Every field is given, so a
field added to the struct is a compile error at every literal that leaves it out, as a case added to an enum is at every `match`.

```
Point p = Point { y: 2, x: 1 };
Line l = Line { from: Point { x: 0, y: 0 }, to: p };
```

A field's value follows the field's type, as any destination does. Where the type is known, `{ x: 1, y: 2 }` with no name is not
allowed: the name keeps a struct literal apart from a map's `{ "a": 1 }`.

### Bit operations

**Decided 2026-11-22.** C-like, with changes.

| Written as | Meaning |
|---|---|
| `&`, `\|` | Logical and and or, as in microFahr. Not bitwise |
| `&&`, `\|\|` | Bitwise and and or: the reverse of C |
| `<<`, `>>` | Shifts, as in C |
| `<<\|`, `\|>>` | Rotate left and right: bits that leave one end come back at the other |
| `^` | Bitwise xor, as in C |
| `~` | Bitwise not, as in C. `!` stays logical not, as in microFahr |
| `x#n` | Bit `n` of `x`, as a `bool`. `n` past the type's width is a compile error |
| `x##n` | Bit `n` of `x`, with `n` wrapped round the width, so it always compiles |
| `x with #n = v` | A copy of `x` with bit `n` set to `v` |

There is an option to swap the meanings of `&`, `|` and `&&`, `||`, for programmers who prefer C's: `cbit`, in the
[project config](#the-project-config).

**Rotate.** With `u8 x = 0b1000_0001`, `x <<| 1` is `0b0000_0011`, and `x |>> 1` is `0b1100_0000`.

**One bit.**

```
bool b = x#3;            // reads bit 3
x#3 = true;              // sets it
x#3 = false;             // clears it
x#3 = !x#3;              // flips it
u8 y = x with #3 = true;    // a copy of x with bit 3 set
```

**The bit index.** A constant `n` past the type's width is a compile error in `x#n`. An index that is not a constant, `x#i`, needs
`i` proved in range, as an array index does, or it is a compile error. `x##n` and `x##i` wrap the index instead, and always compile.

**Precedence,** as in Rust, so bit operations bind tighter than comparisons. Highest first:

| | Operators |
|---|---|
| 1 | `x#n`, `x##n`, postfix |
| 2 | Unary `!`, `~`, `-`, then `as` |
| 3 | `*`, `/`, `%` |
| 4 | `+`, `-` |
| 5 | `<<`, `>>`, `<<\|`, `\|>>` |
| 6 | `&&`, bitwise and |
| 7 | `^` |
| 8 | `\|\|`, bitwise or |
| 9 | `==`, `!=`, `<`, `<=`, `>`, `>=`, `is`, `in`, which do not chain; then `not` |
| 10 | `&`, logical and |
| 11 | `\|`, logical or |
| 12 | `implies`, then `iff` |
| 13 | `?:`, which chains to the right |
| 14 | `with`, whose value reaches to the end: `x with #3 = a \| b` |

So `x && 1 == 0` is `(x && 1) == 0`, where C reads it as `x && (1 == 0)`.

**A known trap.** `&&` and `||` mean bitwise here and logical in C, so a C programmer's `a && b` means something else in Fahr.
This is noted, not a reason to change it, and the swap option is the answer for those who want C's meanings.

**What each does at the edges** (decided 2026-12-02):

- **A shift or rotate by the width or more** is a compile error unless the amount is proved smaller.
- **`<<` follows no overflow mode.** Bits fall off the end, whatever the type's mode: with `clamp u8 x = 200;`, `x << 1` is 144.
- **`>>` on a signed type keeps the sign,** so `-8 >> 1` is -4.
- **An `Undefined` operand gives `Undefined`,** as in arithmetic.
- **`^` is exclusive or,** confirmed.
- **`with` takes a `bool`,** and works with both indexes: `x with #3 = true` and `x with ##i = true`.
- **Setting a bit of a number with a range** (decided 2027-01-01), by `x#n = v` or `with`, is a write like any other: with no mode,
  the result is proved in range or it is a compile error, and with a mode, the mode handles it.

Only `fahr.config` says whether a file uses `cbit`. The file itself does not.

### Three-valued bits: `tbool`

**Decided 2026-12-25.** A `tbool` position is true, false or unknown. Many positions are shown as `10-01`, with `-` for an unknown
one. It is a type of its own, for any program, and has nothing to do with [`secret`](#encrypted-regions-crypt-and-secret).

- **Two planes** (decided 2027-01-01). A known-zero plane and a known-one plane, packed as tightly as they go. An unknown position
  has neither bit set. There is no bit whose value does not matter. Both bits set is the one invalid state, and no operation or
  constructor ever makes it.
- **The type and its literals** (decided 2027-01-01). One `tbool` is one position, and a sequence is an ordinary array, as
  `tbool[8]`. A literal has a prefix, as hex does: `0t10-01`, with `-` for unknown and the leftmost digit the highest position.
- **A library type, not new instructions.** frc lowers each operation to the word operations nanoFahr already has, a few per 64
  positions, and to the SIMD module's bit operations for bulk work. The machine and its proofs gain nothing; each operation is
  proved to give its three-valued table.
- **Kleene's logic** (decided 2026-12-25). Not unknown is unknown. False and anything is false, and true and unknown is unknown. True or
  anything is true, and false or unknown is unknown. Xor with unknown is unknown. `a ==> b` is `not a or b`, so unknown implies
  unknown is unknown.
- **The strict cast** (decided 2027-01-01) gives an ordinary binary value, in two forms. `x as u8`, or another width, is refused at
  compile time unless frc proves every position known. `known(x)` gives an `option`, checked at run time.
- **The random cast** gives every unknown position a random value, each one uniform, through the `entropy` host call. Being a host
  call, it leaves the machine deterministic.
- **The fill** (decided 2027-01-02). `fill(x)` is the random cast, a host call on `entropy`. `fill(x, seed)` is pure, with a `u64`
  seed, and gives the same result on every run and every frc: word `w` of the planes takes SplitMix64 of `seed + w`, and each unknown
  position takes that word's bit at its place. Both give the same type back, with every position known and proved known, so
  `fill(a) as u8` compiles. A known position never changes.

**The rest of the surface** (decided 2027-01-02). Below, `a` and `b` are `tbool[N]`, and `t` is one `tbool`.

- **Operators.** On one `tbool`, the logical spellings: `!` and `not`, `&` and `and`, `|` and `or`. On a `tbool[N]`, the bitwise
  spellings, position by position: `~`, `&&`, `||`. `^`, `==>`, `implies`, `<==>` and `iff` work on both. `&` and `|` on a `tbool`
  evaluate both sides.
- **Whole arrays.** An operator works on a whole `tbool[N]` only, and both lengths must be the same at compile time.
- **One position.** A one-digit literal, as `0t1`, is a `tbool`, and a longer one is a `tbool[N]`. `tbool` and `tbool[1]` are
  different types. `true` and `false` go into a `tbool` with no cast. Unknown is written `0t-`; there is no keyword for it.
- **`==` and `!=`** compare the state in every position and give a `bool`. Kleene's equality is `<==>`.
- **A `tbool` is not a condition.** `if (t)` is refused: write `t == 0t1`, or use `known`.
- **Indexing** is as for any array: `a[i]` is a `tbool`, `a[i] = 0t-` writes it, and `for (tbool p in a)` and `a.len` work. The
  index is proved in range. `a[0]` is the lowest position, the literal's rightmost digit.
- **Shifts, rotates, `#n` and `with`** are refused on `tbool` in this version.
- **Printing.** `${a}` gives `10-01`, with no prefix and the highest position first, as the literal has it.
- **The strict cast's widths.** `a as uW` needs N equal to W, and works for any integer type of that width, signed ones too. Position
  `i` becomes bit `i`. `t as bool` casts one position.
- **What is proved known.** A value is proved known when it is a literal with no `-`, or comes from a `bool` or from `fill`,
  through any of the operations above. frc keeps this as a fact on a variable, and a write that could
  bring in unknown drops it. Inside `match (known(a)) { some v => ... }`, `v.value` is already binary.
- **`known(x)`** gives an `option<bool>` for a `tbool`. For a `tbool[N]` it gives an `option<uN>` where N is an integer width, and an
  `option<bool[N]>` otherwise.
- **Storage.** A `tbool[N]` is the two planes, each ⌈N/64⌉ words, so its `bitSize` is 128·⌈N/64⌉. One `tbool` takes 2 bits, as an
  `i4` takes 4. `as bits` is refused on `tbool`.

### Implication and equivalence

**Decided 2026-11-23.** Each has two spellings, both valid: the words `implies` and `iff`, and the long arrows `==>` and `<==>`.
`=>` and `<=>` sit too close to `>=` and `<=`, so `=>` is used only in `match` and `switch` arms.

```
if (a implies b) { ... }   if (a ==> b) { ... }
```

### Conditional values and returns

**Decided 2026-11-22.**

- **`c ? a : b` exists,** as in C.
- **`ret if (c) a else b;`** returns `a` when `c` holds and `b` otherwise. The `else` is required.
- **`ret if (c) a else if (d) b else e;`** chains are allowed, with a warning, as they can be hard to read.
- **`unbound ret if (c) a;`** may leave out the `else`. If no condition is met, the function returns `Undefined`.
- **The caller gives a fallback at the call,** written as `foo(){i64 -1}`: if `foo` returns `Undefined`, the call gives `-1`. A call
  without a fallback gets a warning.

This costs a check that is less usual than a plain `ret`: a function with an `unbound ret if` can return `Undefined` from a line
that does not say so.

### Named loops

**Decided 2026-11-23.** `break;` and `continue;` act on the innermost loop, as in microFahr. A loop can also be given a name, so a
`break` or `continue` can leave or go on with an outer one:

```
outer: for (i64 i = 0; i < n; i++) {
    for (i64 j = 0; j < m; j++) {
        if (a[i][j] == 0) { continue outer; }
        if (a[i][j] < 0) { break outer; }
    }
}
```

There is no count form, such as `break 2;`, and `break` carries no value out of a loop.

**A loop's name is its own** (decided 2026-12-02): it cannot be a variable's, or that of a loop around it.

### `goto`

**Decided 2026-11-23 and 2026-12-02.**

- **Reach: forward and backward, within one function.** A backward `goto` counts as a loop, so the rule that loops must end applies
  to it: it needs a `decreases` the prover checks, or `unbound`, or it is refused. Either is written on the `goto`: `unbound goto again;`.
- **Syntax:** a label is written `name:`, and `goto name;` jumps to it. A label cannot share its name with a variable.
- **A loop's name is a label too,** so `goto outer;` goes to the loop's start. As in C, a `for` then starts over, with its first statement.
- **Into and out of a `switch` case or a `match` arm** is allowed, both ways.
- **Scopes: as `break`.** Jumping out of a scope closes the files and frees the arenas that scope holds. A jump to code that uses a variable
  with no value yet is a compile error, and the name in an arm, such as `c` in `circle c`, is such a variable.

```
switch (op) {
    case 0: { prepare(); goto shared; }
    case 5: { shared: run(); }
}
```

A jump into any other block, such as a loop's body or an `if`, is allowed in the same way.

### Sum types, match and switch

**Decided 2026-11-23.**

**`enum` is the sum type.** One keyword covers enums with payloads and plain ones. Payload fields are written type first, as a
declaration is:

```
enum Shape {
    circle(f64 r),
    rect(f64 w, f64 h),
    empty,
}
enum Color { red, green, blue }
Shape s = circle(2.0);
```

- **A payload with no name of its own is `.value`,** as in `ok v => { use(v.value); }`.
- **The tag is the smallest that fits,** picked by the compiler: a `u8` up to 256 cases. The payload follows the tag, sized for the
  largest case, inline as a value. `enum Shape : u16` states the tag type.
- **A plain enum can give each case a number,** and `as` gives it back. A case with no number stated gives `Undefined` under `as`:

```
enum Http : u16 { ok = 200, not_found = 404 }
u16 c = not_found as u16;   // 404
```

- **A case's name is written with its enum's, `Shape.circle`, but short where the type is known:** a match arm, a switch case, or
  any place with a known expected type, such as a declaration, a return or an argument. Only where no type is expected is the full
  name needed.

```
Shape s = circle(2.0);        // type known: Shape
ret ok(x + y);                // return type known
match (s) { circle c => { ... } ... }
```

**`match` takes an enum apart.** Each arm is a case and a name, as in graphics.md's
[channel sketch](https://github.com/PUtils/nanoFahr/blob/main/docs/design/graphics.md#writing-a-kernel). `circle c` reads like a
declaration, and the fields are `c.r`:

```
match (s) {
    circle c => { area = 3.14 * c.r * c.r; }
    rect q   => { area = q.w * q.h; }
    empty    => { area = 0.0; }
}
```

- **A match names every case.** There is no catch-all and no `else` arm, so adding a case to an enum is a compile error at every
  match that does not handle it.
- **A match never falls through.**
- **A match gives a value.** An arm is a block, as above, or a single expression that is its value. Value arms are separated by
  commas. One match cannot mix block arms and value arms; that is a compile error:

```
f64 area = match (s) {
    circle c => 3.14 * c.r * c.r,
    rect q   => q.w * q.h,
    empty    => 0.0,
};
```

- **Nested patterns put the inner case in parentheses,** and every inner case must still be covered:

```
match (find(id)) {
    some(circle c) => { draw_circle(c.r); }
    some(rect q)   => { draw_rect(q.w, q.h); }
    some(empty)    => { }
    none           => { missing(); }
}
```

- **A guard is `if (...)` after the name.** A guarded arm does not count as covering its case, so an arm without a guard is still
  needed:

```
match (s) {
    circle c if (c.r > 10.0) => { big(); }
    circle c => { small(); }
    rect q   => { ... }
    empty    => { }
}
```

**`switch` is for values,** and is separate from `match`. It takes any standard type that is not a structure: integers of every
width, floats, `bool`, `str` and plain enums. An enum with payloads goes through `match`. Among floats, NaN and `-0.0` are cases
of their own: `case NaN` matches NaN, and `-0.0` is a different case from `0.0`.

```
switch (op) {
    case 0: { prepare(); fallthrough; }
    case 1: { run(); }
}

switch (c) {
    case 0, 2, 4: { even(); }
    case 10..19:  { teens(); }
    default:      { other(); }
}
```

- **A case ends by itself.** `fallthrough;` at the end of a case runs on into the next case's body, whatever that case's values or
  range, as in Go.
- **A case takes several values,** separated by commas, and **ranges,** written with microFahr's `a..b`.
- **`default` is optional,** as in C. A value no case matches does nothing.
- **`else { ... }` may be written in place of `default:`,** and each stands for the other. Both in one switch is a compile error.
  `else` may confuse someone who expects it only after `if`, a small quirk kept because it reads well.
- **A case is written `case 0: { ... }` or `case 200 => ...`,** and both forms are valid in either kind of switch. Mixing the two
  in one switch is a warning.
- **A bare `break;` in a switch leaves the loop around it.** `break switch;` leaves only the switch:

```
for (...) {
    switch (op) {
        case 0: {
            if (done) break switch;  // leaves the switch
            step();
        }
        case 9: { break; }           // leaves the for loop
    }
}
```

- **A switch gives a value** in the same form as a match. A switch used as a value must have `default` or `else`, and cannot use
  `fallthrough`:

```
str name = switch (code) {
    case 200 => "ok",
    case 404 => "not found",
    else     => "other",
};
```

**`result<T, E>` and `option<T>`** are enums in the standard library. `result` has the cases `ok` and `err`, and `option` has `some`
and `none`. `option<T>` is also how a pointer that may be absent is written.

```
result<i64, str> toInt(read str s) { ... }

match (toInt(text)) {
    ok v  => { use(v.value); }
    err e => { print(e.value); }
}
```

**What was left** (decided 2026-12-02):

- **`as` on a case with no number** is a compile error where the compiler knows the case. Otherwise the mode of the target decides, as for a
  number that does not fit.
- **`fallthrough;` in the last case** is allowed and does nothing. It works only in a case with a block, not with `=>`.
- **`option<T *>` is one word.** `none` uses a value that no pointer has.

### Errors

**Decided 2026-11-23.** Errors are values, `result` and `option`, with three ways to handle them besides `match`. `Undefined` stays
for arithmetic.

**A postfix `?` passes an `err` or a `none` up** to the caller:

```
result<i64, str> total(read str a, read str b) {
    i64 x = toInt(a)?;
    i64 y = toInt(b)?;
    ret ok(x + y);
}
```

It is the pass-up when followed by `;`, `)`, `,`, `]`, `.`, or an operator that cannot start a value, such as `+` or `==`. Before anything
else it is `?:`, so `(toInt(t)?) - 1` needs its parentheses.

**`try` and `catch`.** Inside `try`, a `?` jumps to the matching `catch` instead of returning, with the error as a typed value, as in
Swift:

```
try {
    i64 x = toInt(a)?;
    i64 y = toInt(b)?;
    print(x + y);
} catch (str e) {
    print(e);
}
```

**`?` on an `option` in a function that returns `result`** needs the call's fallback to give the error first, and `?` passes it up.
A bare `?` on an `option` there is a compile error:

```
result<i64, str> price(i64 id) {
    item it = find(id){err "no such item"}?;
    ret ok(it.price);
}
```

**`throw`** is for an error that should unwind through callers to the nearest `catch`.

- **A function that throws says so,** with a word beside `gc` or `ngc`, in [any order](#the-words-in-front-of-a-function) unless `fahr.config`
  says otherwise:

```
ngc throws(str) i64 toInt(read str s) { ... }
```

- **An uncaught throw is a compile error,** as with Java's checked exceptions. A call to a throwing function must be inside `try`,
  or inside a function that itself `throws`. Nothing is left uncaught, so no `Undefined` comes from it.
- **Proofs let a throwing call leave early,** and treat both outcomes: the normal return, and leaving to a `catch`. The signature
  says which calls can.
- **Under `ngc`, unwinding frees everything owned by the functions it leaves.** Values that are borrowed, returned or stored
  elsewhere are not freed. Anything on the way out of `ngc` code should be ready to be freed.

**The call's fallback works on `result` and `option` too.** It gives the fallback value on `err` or `none`, as it does on
`Undefined`:

```
i64 n = toInt(text){i64 0};
i64 m = find(id){i64 -1};
i64 k = risky(){i64 -1};
```

**What was left** (decided 2026-12-02):

- **Any value that can be copied can be thrown.**
- **Several types are separated by commas:** `throws(str, IoError)`. A `try` can have several `catch` blocks, and each type thrown in it is either
  caught or declared by the function:

```
try {
    load();
} catch (str e) {
    print(e);
} catch (IoError e) {
    retry(e);
}
```

- **A host call never throws.** It gives a `result`.
- **What a host gives back is copied in, and checked as it comes** (decided 2026-12-27). A `str`, an array, a plain struct or enum, an
  `option` or a `result` comes back encoded as [the bindings](design/bindings.md#14-the-encoding) encode it, in one fixed room for
  every host, the 4088 bytes a bound call's arguments have, which the source does not say. frc checks it all on the way in: every
  length against what the host wrote and the room, every `str` is UTF-8, every number fits its type and its range, every case number
  names a case. A field of a struct may have a range, since it is checked as it comes; a range on a word answer, which is not, stays
  refused.
  An answer that does not is a fault of the host, not something the program can catch: the program halts with exit code 123, as it
  ends with 125 when it has no memory left. It is not a throw, so a host call still never throws. The checks are code frc writes at
  the call, and are not proved, as the rest of frc's code is not.
- **What a function owns, when a throw leaves it under `ngc`,** is what it allocated itself and has not stored, returned or handed over.
- **A fallback's type is optional,** since the function's is known: `parse(a, b){-1}` or `parse(a, b){i64 -1}`.
- **What counts as handling a call:** a fallback, `is Undefined`, `else`, `skip`, `match`, `?` and `try`. A call with none of them gets a warning.
- **Warnings can be errors,** with `frc`'s `--pedantic`, as in `frc both --pedantic`, or in `fahr.config`: `pedantic all;` or `pedantic file { }`.
- **A postfix `?` binds tightest,** with calls and `[ ]`: `-toInt(a)? + 1` is `(-(toInt(a)?)) + 1`.

### Any number of arguments

**Decided 2026-11-23.** `many` before the type of the last parameter takes any number of arguments. Inside the function it is an
array, with its length:

```
i64 sum(many i64 xs) {
    i64 t = 0;
    for (i64 x in xs) { t = t + x; }
    ret t;
}
sum(1, 2, 3);
sum();
```

The arguments may also be of any types. Each then carries its type at run time, and the function matches on it.

**Any types, and arrays** (decided 2026-12-02). `many any xs` takes arguments of any types, and `match` on the type tells them apart. An array is passed as
`many` with three dots after it:

```
ngc void show(many any xs) {
    for (any x in xs) {
        match (x) {
            panic i64 v => { print(v.toStr()); }
            str s       => { print(s); }
            else        => { }
        }
    }
}
show(1, "two");
sum(numbers...);
```

- **A match on a type needs an `else` arm,** since the types that may come are not listed.
- **`many` works with `read` and `edit`:** `many read Point ps`, `many edit Point ps`.

**The type tag** (decided 2026-12-13) is a number per type in the program, and the compiler keeps the map from numbers to types. Pointer maps read
the tag to find which words of an argument are pointers.

### The project config

**Decided 2026-11-22.** A project can have a `fahr.config` at its root: instructions for the compiler, written in statements in
Fahr's style.

- **It is optional.** Without it, every option has its default. The defaults, and why, are in [default.md](default.md).
- **It lists only what differs** from the defaults.
- **Each option is stated once.** A second statement of an option is an error.
- **Comments work** as in Fahr.
- **An option that can differ between files** ends in `all;` for the whole project, or `file { ... }` for the files listed.
- **It is where the project says** whether it allows `gc`, `ngc` or both, and which libraries it allows, such as whether an `ngc`
  library may be used in a `gc` project.

**`cbit`** swaps the meanings of `&&`, `||` and `&`, `|`, so that `&&` and `||` are logical and `&` and `|` bitwise, as in C:

```
cbit all;                  // for the whole project

cbit file {                // for the files listed
    // files here
}

cbit exclude file {        // for every file except those listed
    // files here
}
```

### The entry point

**Decided 2026-11-26.** A program starts at `main` in `main.fahr`, next to `fahr.config`. Functions named `main` in other files are
ordinary functions. `fahr.config` can name another start:

```
entry("tools/my, app.fahr", start);
```

- **The file is a string literal,** so commas, parentheses and spaces in its name are ordinary characters, and a quote is escaped as
  in any Fahr string. The path is relative to `fahr.config`. The function is a plain name.
- **A missing entry is a warning, not an error:** a file that does not exist, or a function not in it. The build still makes a
  program, which runs [`global { }`](#memory) and exits with code 0. That suits a library or code still being written.
- **Any signature is allowed.** The parameters are the program's arguments, filled from the command line before the entry runs.

**Arguments** are given by name or by position, as the caller prefers:

```
i64 main(str file, i64 count, bool verbose) { ... }
```

```
prog --file a.txt --count 3 --verbose
prog a.txt 3 true
```

Each is read as its parameter's type and checked before the entry starts. A `bool` given by name with no value is `true`. An
argument missing, unknown, or not of its type stops the program before the entry, printing the expected arguments.

**The return value** depends on its type:

| Returns | The program |
|---|---|
| `i64` | Exits with it as the code |
| `void` | Exits with 0 |
| `result<T, E>` | Exits with 0 on `ok`; on `err` prints the error and exits with 1 |
| Anything else | Prints it as text and exits with 0 |

**What was left** (decided 2026-12-03):

- **By name or by position, not both** in one call.
- **A parameter with no text form,** such as a struct or a pointer, is a compile error that names it.
- **A list** takes both forms: `prog a.txt b.txt` and `prog --files a.txt --files b.txt`.
- **Wrong arguments** exit with 2. A name is written as it is, `--my-value`.
- **`args()`** in the standard library gives the arguments as text, anywhere.
- **`Undefined` returned from the entry** is a compile error unless it is proved not to happen. `fahr.config` can print it instead, and say with which code to exit:

```
underentry error;           // the default
underentry print 70;        // prints that the result is Undefined, and exits with 70
```

### Strings

**Decided 2026-11-22 and 2026-11-23.**

- **`str`** is a built-in string type, always UTF-8 inside.
- **Other encodings convert at the edges.** Every encoding in the WHATWG Encoding Standard is offered, named as identifiers: `utf8`,
  `utf16le`, `utf16be`, `ascii`, `latin1`, `windows1252`, `shiftJis`, `eucKr`, `gb18030`, `big5`, and the rest.
- **`s.len`** is the length in bytes, and **`for (u32 c in s)`** walks the code points.
- **A C string** is an array of `i8` ending in 0.

```
str s = decode(raw, windows1252){str "?"};   // bytes to str; invalid bytes give the call-site fallback
u8[] out = encode(s, utf16le);                // str to bytes
```

**Literals:**

| Written as | Is |
|---|---|
| `'a'` | An ASCII character as a `u8` number, here 97. A character that is not ASCII is a compile error |
| `u32 e = 'é';` | A code point, typed by its destination |
| `c"hello"` | A C string: an `i8` array ending in 0 |
| `\n`, `\t`, `\"`, `\\`, `\u{1F600}` | Escapes |
| `` `${name} is ${age} years old` `` | A template: backticks, with values put in by `${}` |

**Joining.** `+` joins two `str`, and only two `str`: `"a" + 1` is a compile error, not JavaScript's coercion. A value becomes a
`str` with `toStr()`.

```
str a = "hello, " + name;
str b = `${name} is ${age} years old`;
str c = "n = " + n.toStr();
```

**Methods, from JavaScript, in camelCase,** borrowed for their ease of use. They are `upper()`, `lower()`, `trim()`,
`padStart(n, s)` and the replace family, and `trimStart()`, `trimEnd()`, `padEnd(n, s)`,
`repeat(n)`, `slice(a, b)`, `at(i)`, where a negative `i` counts from the end, `split(sep)`, `join(sep)` on arrays, `indexOf`,
`lastIndexOf`, `includes`, `startsWith`, `endsWith`, and `toStr()` on values. JavaScript's duplicates, `substr`, `substring` and
`charAt`, are left out.

**The replace family.** `replace` changes every match, `replaceFirst` the first, `replaceLast` the last, and `replaceIndex[n]` the
`n`th. `replaceIndex` is written with brackets, and a negative `n` is refused.

**Positions count code points:** `slice`, `at`, `indexOf` and `padStart` do. `s.len` stays bytes, and `s.count()` gives code
points.

```
"héllo".at(1)        // "é"
"héllo".slice(0, 2)  // "hé"
"héllo".len          // 6
"héllo".count()      // 5
```

**No regular expressions.** Fahr takes JavaScript's ease of use, not its regex. Instead, **readable patterns** are built from named
pieces and `+`. They are checked at compile time, run in linear time, and can be named and used inside others:

```
pattern num   = digits(1..3);
pattern ip    = num + "." + num + "." + num + "." + num;
pattern email = some(letter or digit or "._-") + "@" + some(letter or digit or ".-");
bool ok = s.matches(ip);
str[] found = s.findAll(email);
str t = s.replace(spaces(1..), " ");
```

**Under `ngc`, strings live in an arena per scope.** Every new string in a block goes into that block's arena, which is freed in one
step at the block's end. A string that must outlive the block is copied out with `keep()`:

```
ngc void f() {
    str a = s.upper();   // in f's arena
    g.name = keep(a);    // copied out to survive f
}   // arena freed
```

**A `str` with its own bound** (decided 2027-01-01). `most N` after a local `str`'s value gives it room for `N` bytes, from 1 up to
16 MiB, in place of the bound worked out for it, so a loop can build text:

```
str out = "" most 4096;
out = keep(out + piece) else { ret err(TooLong); };
```

- **Proved, or handled.** A value whose own bound is at most `N` is put there plainly. One that could be longer needs an `else` or
  `skip`, as a possibly-`Undefined` value does. When it does not fit, the variable keeps what it had and the handler runs.
- **Every write counts:** the first value, `=`, joins and templates.
- **Local `str` declarations only.** A function that gives one back gives its callers a `str` with that bound. `most` is a word
  only in this place.

**camelCase for the whole standard library,** so the sort functions are `sortBy`, `sortStable`, `sortedStable`, `sortedBy` and
`sortDesc`, and the encodings `shiftJis` and `eucKr`. This covers the library and the host calls only.

**What was left** (decided 2026-12-02):

- **`decode` always has its fallback:** `decode(raw, utf8){"?"}`.
- **`encode` gives `Undefined`** when the encoding cannot hold a character, since any replacement, such as `?`, could be in the text itself.
- **`return` keeps a string by itself,** in the caller's arena. `keep` is for storing one elsewhere.
- **Each turn of a loop has its own arena,** freed when the turn ends, so a long loop does not grow.
- **`replaceIndex[n]` counts from 0,** as arrays do. An `n` past the last match changes nothing.
- **The pieces of a pattern** are `digits`, `letter`, `letters`, `space`, `spaces`, `any`, `some(x)`, `maybe(x)`, `many(x)` and text in quotes.
- **A name after a piece captures it,** and is read as a field:

```
pattern date = digits(4) y + "-" + digits(2) m;
match (s.find(date)) {
    some d => { print(d.value.y); }
    none   => { }
}
```

- **`'a'` in a C string is cast,** `'a' as clamp i8`, as for any two types.
- **A programmer's own names are free.** The host calls become camelCase: `windowOpen`, `windowShow`, `pollEvent`, `audioPlay`.

### Parse blocks

**Decided 2026-11-25.** A parse block reads JSON, XML, CSV and similar text with no regular expression and no library call. Its
template looks like the text itself, with the wanted parts marked.

- **`lazy parse(s) { template }` or `strict parse(s) { template }`.** Exactly one of `strict` or `lazy` is required, written in
  front as `gc` and `ngc` are. `strict` cares about whitespace, and `lazy` does not.
- **`parse` is a keyword,** so no function can be named `parse`.
- **A capture is written `${i64 age}`,** a type and a name as in a declaration, with the marks of a string template. Each capture is
  a new variable after the block.
- **A template in JSON or XML is matched by structure,** and any other is plain text, matched in order.
- **`repeat(n, sep) { ... }` repeats a part.** `n` is the number of times, and an empty `n` or `-1` means no limit. `sep` is
  optional, matched between items and never after the last; CSV rows use `"\n"`. Each capture inside a `repeat` becomes a
  `list<T>` of its values, in order, and a `repeat` inside a `repeat` gives a list of lists.

```
lazy parse json (body) {
    { "name": ${str name}, "age": ${i64 age} }
}?;

lazy parse json (body) {
    [ repeat(-1, ",") { { "id": ${i64 id} } } ]
}?;

strict parse csv (text) {
    name,age
    repeat(-1, "\n") { ${str name},${i64 age} }
}?;
// gives list<str> name and list<i64> age
```

**What was left** (decided 2026-12-02):

- **A block that does not match gives a `result`,** whose error says where the match failed.
- **A capture can be** a number, a `str`, a `bool`, or anything a [`pattern`](#strings) matches.
- **`repeat` with no limit may match zero times.** With a number, it needs exactly that many.

- **A format is named:** `lazy parse json (s) { ... }`, `xml` or `csv`. With none named, the template is plain text, matched in order.
- **`strict` in JSON and XML** needs the keys in the template's order, with none extra. `lazy` takes them in any order, and skips extra ones.

**Decided 2027-01-01:**

- **`repeat` keeps all three uses:** here, in a string's `repeat(n)`, and in a [protocol](#threads-and-async), since each is only in its own place.
- **A parse block's meaning in HOL** runs in linear time, as a `pattern`'s does.

### Methods and traits

**Decided 2026-11-22 and 2026-11-23.** Structs have methods, and traits, which are interfaces a struct implements, as in Rust or Go:

```
impl Vec2 {
    f64 len(read self) { ... }
}

trait Shape {
    f64 area(read self);
}

impl Shape for Circle { ... }
```

**OOP is minimal and optional.** It is there for those who want it, and is not a central part of the language:

- no classes and no inheritance;
- free functions stay first-class;
- nothing in the language or the standard library requires methods or traits;
- code without them is just as idiomatic as code with them.

**A trait is only a bound for now** (decided 2026-12-02): no variable holds "any type with this trait".

**Function values** (decided 2026-12-02): both function pointers and closures. A function's type is written `i64 fn(i64)`:

```
panic i64 fn(panic i64) f = twice;
panic i64 y = f(21);
```

**A closure** is its parameters, `=>`, and an expression or a block. It keeps a copy of what it uses from around it, taken when it is made:

```
panic i64 n = 5;
panic i64 fn(panic i64) add = (panic i64 x) => x + n;
panic i64 fn(panic i64) twice = (panic i64 x) => { ret x * 2; };
n = 100;
panic i64 y = add(1);           // 6
```

### Lists and maps

**Decided 2026-11-22 and 2026-11-23.**

- **`list<T>`** is a built-in linked list. The compiler knows it, so `sort` and loops work on it as on arrays.
- **`map<K,V>`** is a built-in hash map.
- **`hash(x, method)`** hashes any value.

The shape of a list, whose names are under [what was left](#lists-and-maps), below:

```
list<panic i64> xs = [3, 1, 2];
xs.push(4);
for (panic i64 x in xs) { ... }
```

**Maps iterate in insertion order,** so what a program outputs never depends on the seed.

**Maps use keyed SipHash-1-3.** By default the seed comes from the `entropy` host call at start, so a build is bit for bit
reproducible and the seed still differs from run to run. `fahr.config` can state one instead. The default is in
[default.md](default.md). This replaces an earlier default of a seed made up per build, which made two builds of the same source
differ.

**`hash(x, method)` is unkeyed,** so its value can be stored.

**What was left** (decided 2026-12-02):

- **A literal** is `[3, 1, 2]` for a list or an array, and `{ "a": 1 }` for a map.
- **A list has** `push`, `pop`, `pushFront`, `popFront`, `insert`, `remove`, `get`, `clear` and `.len`. `pop`, `popFront` and `get` give an `option`.
- **A list has no `[]`** (decided 2026-12-21). `xs[0]` on a list is a compile error, and `xs.get(0)` reads the element. Brackets are for arrays, where the
  index is proved in range and reaching any element is one step; a list is walked to the element.
- **A map has** `get`, `set`, `remove`, `has` and `.len`. `get` gives an `option`.
- **A loop over elements** is `for (T x in xs)`, and `for (K k, V v in m)` over a map. It always ends, because `xs` cannot change size inside it. `x` is a
  copy, and `for (edit T x in xs)` changes the elements in place:

```
for (str name, panic i64 age in ages) { ... }
for (edit Point p in points) { p.x = 0; }
```

- **The map seed in `fahr.config`** is `seed random all;`, the default, or `seed 42 all;`, so that a test can use a fixed one.
- **`hash` always names its method:** `hash("ada", xxh3)`, with one of `xxh3`, `siphash`, `fnv1a`, `crc32`, `sha256` and `blake3`. So no method has to be kept for
  good as a default.

**Running out of room for nodes** (decided 2026-12-18). When a list or a map needs a node or a table and there is no memory left for it, the
program ends with exit code 125, with no message, as an `assertive` stop does.

**The first index** (decided 2026-12-02). An array starts at 0. `fahr.config` can change that for a project or for the files listed:

```
default array[-1] all;          // the first element is xs[-1]

default array[1] file {         // the first element is xs[1]
    // files here
}
```

It changes how a file writes its indexes, not how an array is stored, so an array can be passed between files that count differently. It covers arrays, lists and
`replaceIndex`. It does not cover strings, where `at(-1)` is the last character.

### Sort

**Decided 2026-11-22, and redesigned 2026-11-23** as several functions, so that none takes many parameters:

| Written as | What it does |
|---|---|
| `sort(xs);` | Sorts `xs` in place, by a method the compiler picks |
| `sort(xs, quick);` | Sorts `xs` in place, by the method named |
| `i64[N] a = sorted(xs, merge);` | A sorted copy, leaving `xs` as it was |
| `sortStable(xs, quick);`, `sortedStable(...)` | The stable version, or a compile error that says why |
| `sortBy(people, age);` | By a field |
| `sortBy(people, older_first);` | By a comparison function. `sortedBy` gives a copy |
| `sortDesc(xs);` | Descending |

`xs` is an array or a `list<T>`. The method is always an optional second argument, one of eight:

| Method | Sort | Keys |
|---|---|---|
| `bubble` | Bubble sort | Any order |
| `quick` | Quicksort | Any order |
| `merge` | Merge sort | Any order |
| `select` | Selection sort | Any order |
| `insert` | Insertion sort | Any order |
| `bucket` | Bucket sort | Numbers |
| `radix` | Radix sort | Integers |
| `count` | Counting sort | Integers in a bounded range, from a range type |

**Keys that do not fit the method are a compile error.** So `u8[]` and `i64 in 0..1000` with `count` are fine, plain `i64[]` with
`count` is an error, as its range is not bounded, and `f64[]` with `radix` is an error.

**All eight methods have a stable version** (decided 2026-12-13), so `sortStable` never refuses on account of the method. The stable version of
`quick` or `select` costs memory or time, and each method's page says what.

**It works under `ngc`,** with no hidden collected allocation.

**What was left** (decided 2026-12-02):

- **The method `sort(xs)` picks** is fixed by the type and the size, and written in its page.
- **Options in the call** combine what the short names do: `sort(xs, by: age, desc, stable);`.
- **Memory for `merge`, `radix`, `count` and a stable sort under `ngc`** comes from an arena the caller gives, or from `alloc`, which can fail, and the sort
  then gives an error.
- **That error is a throw of `Undefined`** (decided 2026-12-09): a sort that may run out of memory throws, and is caught as `catch (Undefined) { ... }`,
  or its function says `throws(Undefined)`. Where the compiler proves the memory is there, as for an array whose length it knows, whose room it keeps in
  the frame, the sort throws nothing.
- **A sorted copy has the length of what it copies,** and the compiler checks it.
- **A `list<T>` is sorted by relinking it,** so no value is moved.

### Threads and async

**Decided 2026-11-23.**

**Each thread gets its own machine,** a nanoFahr instance, with a proved interface around them. What both sides need, and need
fast, stays in the channel between them, and the channel's interface is where the safety of multithreaded code is built and proved.
This sits between [simd-and-threads.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/simd-and-threads.md#threads)'s level 1, messages, and level 3, handing blocks over.

```
chan<i64> jobs = channel(16);
chan<i64> done = channel(16);
thread<void> w = spawn worker(jobs, done);
jobs.send(42);
i64 r = done.recv();
join(w);
```

`recv` blocks. **`spawn` starts a named function** (decided 2026-12-02), so everything a thread gets is in the call.

**When every thread waits** (decided 2026-12-18), on a `recv`, a `send` or a `join`, none can go on, and the program ends with exit code 124,
with no message. Its own code keeps it apart from running out of nodes, 125, and from an `assertive` stop, 126.

**The thread theorem rules out the two most common problems, races and deadlocks.**

- **Races, by construction.** Nothing is shared except through the channel's interface, and the theorem says each region has one
  writer at a time.
- **Deadlocks, by channel protocols,** known as session types. Each channel declares who sends what, and in which order. The compiler
  checks that every thread follows it, and the theorem says a program that compiles cannot deadlock on its channels. Some correct
  programs will be refused, as with the rule that loops must end.

```
protocol Job { send i64; recv i64; repeat; }
chan<Job> c = channel(16);
thread<void> w = spawn worker(c.other());
c.send(42);
i64 r = c.recv();
```

**A channel states its capacity,** and its memory is reserved from the grant when it is made, so a channel can never exhaust memory.
A full channel makes `send` wait, and the protocol check covers that wait.

**`channel()` has capacity 0** (decided 2026-12-02): it holds nothing, and `send` waits until the other side receives. `fahr.config` can give it
another default:

```
default channel(1) all;         // for the whole project

default channel(1) file {       // for the files listed
    // files here
}
```

**A large block is handed over, or shared to read** (decided 2026-12-02). Nothing is copied either way, and each block has at most one writer:

- **Sending a block gives it away.** Using it after that is a compile error in the sender.
- **`share()` makes a block read-only for good,** after which it can be sent to several threads and all of them can read it.

```
frames.send(frame);     // given away
frame[0] = 1;           // compile error

shared u8[] t = table.share();   // nobody can write to it now, by either name
a.send(t);
b.send(t);                       // both can read it
t[0] = 1;                        // compile error
```

**How a hand-over is written** (decided 2026-12-12):

- **What moves and what is copied is decided by type,** never by size. A block from `alloc`, an array, and anything that holds a
  pointer move; numbers, `bool` and flat structs are copied.
- **A move has no mark at the call.** `c.send(frame)` is the whole of it: the compile error on a later use already shows where the
  block went.
- **A shared block's type says so.** `share()` gives a `shared` type, such as `shared u8[]`, and a channel that carries one says it,
  `chan<shared u8[]>`. A write through a `shared` type is a compile error, in every thread.
- **A block that crosses between `gc` and `ngc` arrives under the receiver's authority.** A block sent from a `gc` thread to an
  `ngc` one is freed by hand there, and the reverse is collected, as [crossing changes authority, not the address](#memory).

**`join` gives a result** (decided 2026-12-02, replacing a plain code). A thread's type says what its function returns, and `join` gives
`result<T, i64>`: the value in `ok`, or a code in `err`, where -1 is an undefined failure and 2 and up are documented failures.

```
thread<panic i64> w = spawn sum(data);
match (join(w)) {
    ok(v) => print(v),
    err(code) => print(code),
}
```

**Async, and threads, both.** `async` and `await` are for I/O inside a thread, and threads are for parallel work. An `async`
function gives a `future<T>`, and `await all(...)` is deterministic:

```
async str fetchBoth(read str a, read str b) {
    future<str> x = http.get(a);
    future<str> y = http.get(b);
    str[] r = await all(x, y);
    ret r[0] + r[1];
}
```

**An async function states whether its error goes before waiting,** and the compiler requires one of the two. Either way, a throw
comes out only at an `await`:

- **`wait async`** holds a throw until the caller awaits that future, where it comes out.
- **`err async`** brings a throw out at the caller's next `await` of anything.

```
wait async gc str load(read str p) { ... }
err  async gc str check(read str p) { ... }
future<str> a = load("big");
future<str> b = check("x");
await sleep(10);   // if check threw, it comes out here (err)
str s = await a;   // load's throw comes out only here (wait)
```

**Waiting on whichever finishes first is allowed, and marked.** `race`, `select` and anything else that depends on timing make a
function `nondet`. The mark spreads to its callers and shows in the trust report. Everything unmarked stays deterministic.
**`race` and `select` take host I/O futures only, never a channel's `recv`** (decided 2026-12-12). A receive only ever waits, so
channels stay deterministic by Kahn's rule, and the machine needs nothing new.

```
nondet async void serve(...) {
    match (await race(nextClient(), shutdown())) { ... }
}
```

**What was left** (decided 2026-12-03):

- **`spawn` takes a closure too,** if everything it keeps can be sent: `spawn () => { work(n); }`.
- **A block shared with `share()` is freed** when the last thread that has it ends or drops it, by a count.
- **`thread` and `chan` handles cross between `gc` and `ngc`** as small values. The thread itself does not move.
- **`join` never gives the code 1.**
- **Loops in an `async` function** follow the rule every loop does: `decreases` or `unbound`.
- **Each thread runs its own futures,** from a queue, whenever it awaits. There are no hidden threads.
- **A future that is never awaited is a compile error.**
- **`await all` where several throw** gives the first in the order written, so it is the same every time.

**What was left** (decided 2027-01-01):

- **`recv` gives a plain value,** never an `option`. A `recv` whose sender has ended waits, as any `recv` does, so if no thread
  can go on, the program ends with exit code 124.
- **A protocol is `send`, `recv` and `repeat`, and `end;`.** `end;` closes a finite conversation, such as a request and its reply.
  A protocol has no choice between branches.
- **`shared` comes first, before `strict secret` or `lazy secret`,** as `shared strict secret modulo u8[16]`, and the other order is a
  compile error. It is allowed only on a block type, an array or a block from `alloc`, and is a compile error on a number or a flat struct.
- **Only a function that does not throw can be spawned.** A thread that fails gives -1 from `join`, and a thread reports its own
  errors through its return type, as `thread<result<T, E>>`.
- **A `spawn` closure keeps what a channel can carry:** copied types, `shared T`, `chan` and `thread`. A type that moves is moved into
  the closure, and a later use is a compile error, as after `send`.

### Encrypted regions: `crypt` and `secret`

**Decided 2026-12-23 to 2026-12-25.** A `crypt` block names a region of code that runs on encrypted data, and `secret` marks a
type whose values are secret. It is the counterpart of nanoFahr's `reverse{}`: the code stays public, and the data is encrypted. The
design of the encryption itself is nanoFahr's
[homomorphic.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/homomorphic.md).

```
ngc modulo u64 mix(strict secret modulo u64 key, strict secret bool fast, modulo u64 x) {
    modulo u64 out = 0;
    crypt licence {
        strict secret modulo u64 a = key ^ x;
        strict secret modulo u64 b = key + x;
        reveal out = if (fast) a else b;
    }
    ret out;
}
```

- **Secret constants in public code first.** Numbers, tables and state are encrypted, and the instructions are not. A program
  that keeps its instructions secret as well is a later, more costly step.
- **`secret` is part of the type,** as `strict secret modulo u64`. It is written, never inferred.
- **A region has a name,** `crypt licence { ... }`, which its certificate and tools use.
- **No host call inside a region.** A host call would show the machine what the region is doing.
- **A secret value never becomes public by itself.** A secret value given to a public variable, a public parameter or a public
  return is a compile error.

**What is revealed is written** (decided 2026-12-25). `reveal x = e;` is the only way a secret value becomes public. It is allowed
only inside a `crypt` block. `x` is a public variable declared before the region, and `e` has `x`'s type with `strict secret` or `lazy secret`
taken off.

- **The value goes through one hardened decrypter,** the one `reverse{}` protects, and through no other path.
- **`x` is written when the region ends,** so inside the region it still has the value it had before.
- **Each `reveal` is listed** in the trust report, with the region's name, so every value that leaves encryption can be found in
  the source.

**Control flow on secret values** (decided 2026-12-25). The machine sees every branch, every address and every step, so code that
depends on a secret runs obliviously: every path is taken, and the result is chosen without a branch.

| Written as | Runs as |
|---|---|
| `if (s) a else b`, with `s` a secret `bool` | Both `a` and `b` are worked out, and an encrypted select keeps one |
| A loop whose condition is secret, with a public bound (`decreases`, or a C-style `for`) | The loop runs to its bound every time, and a secret "done" flag freezes its results once the condition fails |
| `a[s]`, a read with `s` a secret number of a range type | Every slot `s` can reach is read, and the value at `s` is kept. The cost is the length of the range |

- **A write at a secret index** is a compile error.
- **The cost is the sum of all paths,** never the one taken, so a branch costs both sides and a loop costs its bound.
- **Conditional values come first.** Loops and indexes need the certificate to cover comparisons between secret values (`<`,
  `==`), which it does not yet. Until it does, a loop or an index on a secret value is a compile error, and `if (s) a else b` is the
  whole of control flow on secrets.

**Overflow modes on secret values** (decided 2026-12-25). Secret arithmetic wraps: a secret type's mode is `modulo` or `wassertive`. An
unsigned secret type can also be `panic`, as its arithmetic is proved not to wrap, so nothing happens at run time that could
depend on the value.

- **Signed `panic` on a secret type is a compile error.** Overflow there gives `Undefined`, a value the program would test.

- **`assertive` on a secret type is a compile error.** Whether the program stops would depend on the value, and the exit code would
  show it.

**Strict and lazy secrets** (decided 2026-12-25). Every secret type says which of the two it is, with a word before
`secret`: `strict secret modulo u8[16]` or `lazy secret modulo u8[16]`. Neither is a default, so `secret` alone is a compile error, as a
type without an overflow mode is:

| | Strict | Lazy |
|---|---|---|
| **What is secret** | The whole value, its shape included: a length, which case of a sum type it holds, whether an `option` is `some` | The elements and the fields. The shape is public |
| **A number or `bool`** | The value, which has no shape, so the two are the same | The value |
| **A fixed array, `u8[16]`** | Every element. The length is in the type, so it is public either way | Every element |
| **A length that is not in the type** | Secret, under a public maximum written in the type, as `strict secret modulo u8[..64]`. The storage is padded to the maximum, and a loop over it runs to the maximum | Public. A loop over it costs its real length |
| **A sum type or an `option`** | Which case it holds is secret, so code that depends on it runs every case and keeps one | Which case it holds is public, and only what it carries is secret |

A range on a secret number is public in both, since the certificate and the cost of a secret index are worked out from it.

- **A strict pointer is a compile error,** since an address is always public. A lazy pointer hides what it points to, and its address is public.
- **A `shared` secret block is read-only,** and a strict one is read obliviously in every thread that has it.
- **A lazy value inside a strict one becomes strict,** as the outer value hides its shape.

**What was left** (decided 2027-01-01):

- **A secret value can be held and moved anywhere,** in variables, parameters, structs and channels. Arithmetic on it is allowed
  only inside a `crypt` block.
- **A secret constant is written two ways:** as a literal, encrypted when the program is built, for tests, or as a value from the
  build's inputs, for a release.
- **A region can call Fahr functions.** Each call is inlined into the region, so no new word is needed. A host call is still refused.
- **A region's name is unique in the program,** and a `crypt` block inside another is a compile error.

### Modules and host calls

**Decided 2026-11-23.**

**`import name;` imports a module by its name.** The compiler finds `name.ifahr` along the paths `fahr.config` lists, and folders
give dotted names. Source never names a file path.

**The folders are listed in order** (decided 2026-12-13), in `fahr.config`: `modules "./lib", "./vendor";`. They are searched in that order, and a
module found in two of them is a compile error, so the order never decides which one is used. With no `modules`, only the folder of
`fahr.config` is searched.

```
import geometry;
import net.http;
f64 a = geometry.area(s);
net.http.get(url);
```

**Names are qualified by default.** A list in braces brings chosen names in directly, and `as` renames a module. A clash between
names brought in is a compile error. There is no `import *`.

```
import geometry;                 // geometry.area(s)
import geometry { area, Shape }; // area(s), Shape
import net.http as http;         // http.get(url)
```

**The `.ifahr` decides what is public.** A name is public exactly when its `.ifahr` declares it. There is no `pub` in the `.fahr`.

```
// geometry.ifahr
enum Shape { circle(f64 r), rect(f64 w, f64 h), empty }
ngc f64 area(read Shape s);
// geometry.fahr: area is public, helper is not
```

**The `.ifahr` is written by hand,** and the compiler checks that the `.fahr` matches it. What it carries is set by what microFahr
gets from seeing the whole program: signatures with range types and contracts, struct layouts, `gc` or `ngc`, `throws`, whether a
function can free (for "nothing is freed while borrowed"), and its stack depth (for a stack that cannot run out). A function's proof
depends only on the signatures it calls, so an `.ifahr` is also the unit of proof and of hot reload. The first compiler still
compiles a whole program from source, as `mfc` does; separate compilation comes later.

**The same library cannot be imported twice,** under any name. That is a compile error.

**One `.ifahr` can cover several `.fahr` files,** and nothing is included as text. That avoids C++'s macros leaking between files
and its include-order problems. A label, `@NAME`, is local to its file unless the `.ifahr` declares it. It is then used qualified,
or brought in by name, like any other name, and the order of imports never matters:

```
// geometry.ifahr
@MAX_SIDES (64)
// main.fahr
import geometry;
i64 n = geometry.MAX_SIDES;
import geometry { @MAX_SIDES };
i64 m = MAX_SIDES;
```

**Host calls beyond the built-in ones.** nanoFahr already allows any function of the embedder behind a capability, with
`nf_set_host`. Isolation holds whatever that function is: a program reaches only what it was granted, and the host never sees its
memory. What is not proved is the function itself, as [TRUST.md](https://github.com/PUtils/nanoFahr/blob/main/TRUST.md) says. So a custom host call is safe in the same
sense as a built-in one, and Fahr allows two kinds:

| Kind | What | Proved |
|---|---|---|
| **Native** | C, or anything with a C ABI | No. Trusted, and listed as trusted in the trust report |
| **Sandboxed** | Written in Fahr and run as another sandboxed instance, on the [multi-instance layer](https://github.com/PUtils/nanoFahr/blob/main/docs/design/hol4-several-instances.md) | Inside the proofs |

- **Custom calls have dotted names, and built-in ones keep their small standard numbers:**

```
host void query(read u8[] sql, edit u8[] out) = "acme.db.query";
host void print(read u8[] text) = 1;
```

- **The built-in numbers so far:** 1 writes to stdout (`print`), 2 reads stdin, 6 fills an array with the host's entropy, 7 and 8 read the monotonic clock and the wall clock in nanoseconds (the wall clock since the Unix epoch), 9 hands back the program's command-line arguments, and 3 to 5 open and drive a window. The built-in hosts offer 1, 2 and 6 to 9 always, and 3 to 5 with a window. A clock is best declared `modulo i64`, as every value is defined. Capability 9 is what fills the entry's parameters and backs `args()`; a program that takes no arguments and never calls `args()` does not ask for it at all.

- **Host calls are declared in an `.ifahr`,** like any module, and `frc` generates the matching C header for the embedder. A
  program imports a host module like any other:

```
// acme/db.ifahr
host result<i64, str> query(read str sql) = "acme.db.query";
```

- **One output area per call** (decided 2026-12-27). A host call has one area to write into, so an answer larger than a word, which
  comes back there, leaves no room for an `edit` parameter as well, and frc refuses the two together. A host that gives back a word
  or nothing can still be lent something to edit.

- **Only copied values cross a host call:** numbers, `bool`, `str`, arrays, plain structs and enums, encoded and
  copied through the existing I/O buffer ([host-data.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/host-data.md)). Never a pointer. The machine's guarantee
  is unchanged.
- **Names are mapped to numbers in a separate list,** which the app resolves before loading, so the `.nfb` is unchanged.
- **A program and its sandboxed service instance: prove all that can be proved on Fahr's side.** A theorem that covers the two
  together is a goal. Native host code stays trusted.
- **Native host calls have limits,** of time and bytes, set by the embedder, not the program. The program learns at most that a
  call was refused or stopped.
- **A native package is a host capability,** and by default runs in its own OS process, under the OS's sandbox. A capability limits
  who can call the C code, not what that code does, so the OS's sandbox is what limits the code itself. Running it in the app's own
  process is an opt-in, for speed, and the trust report marks it as trusted.

**What was left** (decided 2026-12-03):

- **Modules that import each other** are a compile error, which names the circle.
- **A label from another module** is used without its `@`, as a label is everywhere.
- **Values cross to a custom host call as [MessagePack](https://msgpack.org).** The built-in calls, with their numbers, keep taking plain bytes and numbers, as microFahr's do.
- **Native code runs in its own process,** which is stopped when its time is over, so a call that never returns cannot hold the program.

### Packages

**Decided 2026-11-23.** A package manager in the spirit of Cargo, with what Fahr adds: `fahr.config` is the manifest, changes to an
`.ifahr` give version checks without asking anyone, capabilities show what each dependency can reach, build steps can run in the
sandbox, and proofs can be checked rather than claimed. The hard part is running a public registry, so that comes last.

**The order:**

1. Dependencies from a folder or git, with a lock file pinning exact commits. No registry.
2. Version checks from `.ifahr` changes, and a report of the capabilities of each dependency.
3. Build steps run in the sandbox.
4. A registry, once there are enough packages.

**Dependencies go in a `libs { }` block in `fahr.config`.** A library names a version, or `latest`, or `first`, the earliest
available, for compatibility. `latest` and `first` say when they are resolved: `lock` at `frc update`, then pinned in the lock
file, or `build` at every compile.

```
libs {
    geometry version "1.4.2";
    http latest lock;
    nightly latest build;
    oldcodec first lock;
}
```

**A public library can be fetched at compile time:** fetched, checked against the hash in the lock file, compiled, then deleted by
default. A statement in `fahr.config` can keep a cache instead, or vendor the source into the project.

**What was left** (decided 2026-12-03):

- **A version is exact, or a range with `^`.** The lock file always pins one.
- **A library comes from** a registry, from git, or from a folder:

```
libs {
    geometry version "1.4.2" git "https://example.com/geometry";
    http version "^1.2";
    mine folder "../mine";
}
```

- **Two libraries that need different versions of a third** get one version that fits both. Where there is none, it is a compile error that names them. `fahr.config` can
  turn the error off, and each library then has its own version:

```
compatible lib all;

compatible lib {            // for the libraries listed
    // libraries here
}
```

- **A library found again at every build,** as `latest build` is, gives a warning, and the trust report names it.
- **What happens to fetched libraries:** `fetch delete;`, the default, `fetch cache;`, or `fetch vendor "lib";`.
- **The lock file is `fahr.lock`,** in the config's own style.
- **The commands are part of `frc`:** `frc add http`, `frc remove http` and `frc update`.
- **A library is published with `frc pack`,** which takes its name and version from a [`package`](reference/package-config.md) block in `fahr.config`, bundles the files a [`publish`](reference/publish-config.md) statement names, stores the bundle in a registry by its sha256, adds it to the index, and signs the index with a key when given one. When the project is a git work tree, the version must match a tag on the current commit, keeping a release in step with its git tag. A version is immutable. The registry is a local folder (`$FRC_REGISTRY`) today; `pack` writes it and never pushes.

**The public registry is [PUtils/fahr-registry](https://github.com/PUtils/fahr-registry)** (decided 2027-01-01). A version is
published to it by a pull request.

### Files, networking and access

**Decided 2026-11-23.**

**Files have one-call helpers and a typed `file` handle.** Each gives a `result`, and each has an async version:

```
str text = readFile("notes.txt")?;
writeFile("out.txt", text)?;
file f = open("log.txt", append)?;
f.write("started\n")?;
str line = f.readLine()?;
str t = await readFileAsync("big.txt")?;
```

**`open` takes mode words or C's notation.** A careful programmer can write the words, and a quick one C's mode strings:

```
file a = open("log.txt", read)?;
file b = open("out.txt", write, create)?;
file c = open("log.txt", "a")?;
```

**A file or socket closes itself at the end of its scope,** unwinding included, and `close()` closes it earlier. A handle not closed
explicitly gets a warning, which may be ignored. Closing early matters because some systems, older ones especially, limit how many
sockets can be open.

**The standard library has TCP and UDP sockets, an HTTP client and an HTTP server,** all in the first version (decided 2026-12-19).
**HTTP is written in Fahr,** over the TCP socket, so its parser runs in the sandbox as any program does, and adds nothing the
sandbox has to trust. **TLS, and so `https`, come after the first version,** so no TLS code is trusted in it. TLS will come from the
host at first, and be trusted code until a proved one exists.

**The HTTP server is one handler,** as in Go's `net/http`:

```
http.serve(8080, handle)?;
gc response handle(read request r) {
    if (r.path == "/") { ret response.text("hi"); }
    ret response.status(404);
}
```

**Access, both ways.** By default the host decides which paths and addresses it grants, as now. A project can also state them in
`fahr.config`, and the host then grants those, or fewer:

```
fileerror obstruct;
access {
    files "./data"  read;
    files "./out"   write create;
    files "./cache" read write;
    net "api.example.com:443";
    net listen 8080;
    limit files 64;
    limit net 8;
}
```

**What was left** (decided 2026-12-03):

- **`open`'s words** are `read`, `write`, `append`, `create`, `truncate` and `new`. A mode in quotes is checked when compiling.
- **A folder in `access` covers everything in it.** There are no patterns.
- **A path or address outside `access`** gives an `err`, as a missing file does.
- **A `request`** has `method`, `path`, `query`, `headers` and `body`. A **`response`** has `status`, `headers` and `body`, and is made with `response.text()`, `response.json()` or
  `response.status()`.
- **Routes** are a package on top of the one handler.
- **TLS for the server** comes from the host, as it does for the client, after the first version.

#### Access: rights, limits and disclosure

**Decided 2026-12-20.** The `access` block is one block for both the filesystem and the network. A
`files` line names a path and the rights granted on it; a `net` line names an address or a port to
listen on. Everything is default-deny: what the block does not grant is not reachable.

**A `files` line grants a list of rights,** and each is separate. Nothing is implied by anything else:

| Right | What it allows |
|---|---|
| `read` | open for reading, read, `stat`, `listDir`, `exists` |
| `write` | open for writing, appending or truncating, and writing an existing path |
| `create` | bringing a new path into being: `open … create`/`new`, `writeFile`, `mkdir` |
| `remove` | `remove` (delete a file, remove an empty directory) |

So `write` does **not** imply `create`: a program that may change existing files but not make new
ones is granted `write` alone. A path reachable with more than one right lists them, `read write`.

**Grant paths in `access` are absolute or relative to the `fahr.config` directory,** not to where the
program is run — the same base as `modules` and the `libs` folders — so the files a program is
allowed do not change with where it is launched. A folder covers everything under it, and there are no
patterns. A relative path a *running* program opens is resolved against the **working directory**, as
for any command-line tool, so `open("notes.txt")` and a path from `args()` mean the file where the
program runs. Either way the host resolves the path to its real location and checks it against the
granted tree, refusing one that climbs out with `..` or through a symbolic link — so a
working-directory path still cannot reach anything ungranted, and a grant cannot be escaped.

**`limit` caps how many handles are open at once,** one line for files and one for connections. Each
is optional; without it the host's own ceiling stands. Past the limit a call gives `tooMany`.

```
limit files 64;
limit net 8;
```

**How much a refusal tells the program is a choice, and the safe one is the default.** A `fileerror`
statement in `fahr.config` picks it, for file access:

| Mode | A path that is absent | Outside `access`, or the right not granted | Granted, but the system refuses |
|---|---|---|---|
| `fileerror obstruct;` (default) | `notFound` | `notFound` | `notFound` |
| `fileerror reveal;` | `notFound` | `denied` | `denied` |
| `fileerror both;` | `notFound` | `denied` | `permission` |

Under `obstruct`, the default even when unstated, a program cannot tell a missing path from one it is
not allowed, so it cannot map what the `access` block holds. `reveal` tells it that a path is blocked,
but not whether the block is the project's or the system's. `both` tells it which. `exists` gives a
plain `bool` and follows `obstruct` whatever the mode is, so it is never a way around the setting.

#### Files

**Decided 2026-12-20.** A file is used as a socket is: a typed `file` handle, a `result` from every
call, closed at the end of its scope. There are whole-file helpers for the common case, and the
handle for the rest. Text is a `str`; bytes are a `u8[]`. The handle calls mirror the socket calls,
`read`/`readExact`/`write` beside `recv`/`recvExact`/`send`.

```
import file;

str  text = readFile("notes.txt")?;            // whole file, as text
u8[] raw  = readFileBytes("photo.jpg")?;        // whole file, as bytes
writeFile("out.txt", text)?;                    // create or truncate
appendFile("log.txt", "started\n")?;

file f = open("log.txt", append)?;              // words, or a mode string like "a"
f.write("one line\n")?;
str line = f.readLine()?;
f.seek(0, start)?;
u8[512] buf = 0;
u64 n = f.read(edit buf)?;                       // up to buf; 0 at end of file
ret ok;                                          // f closes here
```

| Call | Gives | What it does |
|---|---|---|
| `readFile(read str path)` | `result<str, FileError>` | The whole file as text |
| `readFileBytes(read str path)` | `result<u8[], FileError>` | The whole file as bytes |
| `writeFile(read str path, read str s)`, `(…, read u8[] b)` | `result<void, FileError>` | Creates or truncates, then writes all |
| `appendFile(read str path, read str s)`, `(…, read u8[] b)` | `result<void, FileError>` | Creates if absent, then appends |
| `open(read str path, mode…)` | `result<file, FileError>` | `read`, `write`, `append`, `create`, `truncate`, `new`, or a mode string |
| `f.read(edit u8[] buf)` | `result<u64, FileError>` | Reads up to `buf`, and gives how many. 0 is the end |
| `f.readExact(edit u8[] buf)` | `result<void, FileError>` | Fills all of `buf`, or gives `eof` |
| `f.readLine()` | `result<str, FileError>` | One line, without its newline; `eof` at the end |
| `f.write(read u8[] b)`, `f.write(read str s)` | `result<void, FileError>` | Writes every byte |
| `f.flush()` | `result<void, FileError>` | Sends buffered bytes on their way |
| `f.seek(i64 off, whence w)` | `result<void, FileError>` | Moves the position |
| `f.tell()` | `result<u64, FileError>` | The position now |
| `f.close()` | `void` | Closes it early. A second close does nothing |
| `stat(read str path)` | `result<fileInfo, FileError>` | Size, kind and time |
| `listDir(read str path)` | `result<list<str>, FileError>` | The names in a directory |
| `mkdir(read str path)` | `result<void, FileError>` | Makes one directory |
| `exists(read str path)` | `bool` | Whether it is there and visible. Never throws |
| `remove(read str path)` | `result<void, FileError>` | Deletes a file or an empty directory |

```
enum FileError { notFound, denied, permission, exists, isDir, notDir, closed, eof, tooMany, tooLarge, badText, other(i64 code) }
enum whence { start, cur, end }
struct fileInfo { u64 size; bool isDir; u64 mtime; }
```

- **`mtime`** is nanoseconds since the Unix epoch, as the wall clock gives.
- **A handle is a number the host keeps,** with a generation, so a closed one gives `closed` and
  never reaches another file. It stays in the thread that opened it.
- **`rename`, recursive directory removal, permissions and watching come after the first version.**
- **Under it is one capability, `fs`,** a `hostio` capability with the operation in its argument
  word, so the machine's proofs of `hostio` cover every file call as they are. Its number is the next
  free one when the runner gets it. The host does the system calls and checks each path against the
  grant; it parses nothing structured that it receives.

#### TCP and UDP

**Decided 2026-12-19.** A socket is used as a `file` is: a typed handle, a `result` from every call, closed at the end of its scope. Every
call blocks until it is done.

```
import net;

gc result<void, NetError> fetch() {
    tcp c = net.connect("api.example.com", 80)?;
    c.send("GET / HTTP/1.0\r\n\r\n")?;
    u8[4096] buf = 0;
    u64 n = c.recv(edit buf)?;          // 0 when the other end has closed
    print(buf[0..n]);
    ret ok;                             // c closes here
}
```

| Call | Gives | What it does |
|---|---|---|
| `net.connect(read str host, u16 port)` | `result<tcp, NetError>` | Connects. The host resolves the name |
| `c.send(read u8[] data)`, `c.send(read str s)` | `result<void, NetError>` | Writes every byte, never only some |
| `c.recv(edit u8[] buf)` | `result<u64, NetError>` | Waits for at least one byte and gives how many came. 0 means the other end closed |
| `c.recvExact(edit u8[] buf)` | `result<void, NetError>` | Fills all of `buf`, or gives `closed` |
| `c.shutdown()` | `result<void, NetError>` | Closes the sending half |
| `c.close()` | `void` | Closes it early. A second close does nothing |
| `c.timeout(u64 ms)` | `void` | A `send` or `recv` that waits longer gives `timedOut`. 0, the default, waits for ever |
| `c.peer()` | `str` | The other end, as `"host:port"` |
| `net.listen(u16 port)` | `result<listener, NetError>` | Listens on every address |
| `l.accept()` | `result<tcp, NetError>` | Waits for the next connection |
| `net.bind(u16 port)` | `result<udp, NetError>` | A UDP socket. Port 0 takes any |
| `u.sendTo(read str host, u16 port, read u8[] data)` | `result<void, NetError>` | Sends one datagram |
| `u.recvFrom(edit u8[] buf)` | `result<datagram, NetError>` | Waits for one datagram |

```
enum NetError { refused, unreachable, notFound, denied, closed, reset, timedOut, tooMany, other(i64 code) }
struct datagram { u64 len; str host; u16 port; }
```

- **A datagram longer than the buffer** is cut to fit, and `len` says how long it was.
- **`denied`** is what a host or port outside `access` gives. **`tooMany`** is past the host's limit of open connections.
- **A handle is a number the host keeps,** with a generation, so a closed one gives `closed` and never reaches another socket. A
  handle stays in the thread that opened it.
- **Under them are two capabilities,** one for TCP and one for UDP. Each is a `hostio` capability, with the operation in its argument
  word, so the machine's proofs of `hostio` cover them as they are. Their numbers are the next free ones when the runner gets them.
  The host does only the socket calls: it parses nothing it receives.

#### HTTP

**Decided 2026-12-19.** HTTP/1.1, in Fahr, over `tcp`. Every exchange closes its connection.

```
import http;

response r = http.get("http://api.example.com/items")?;
response p = http.post("http://api.example.com/items", "application/json", `{"name":"ada"}`)?;

request q = request.make(put, "http://api.example.com/items/7");
q.headers.set("authorization", "Bearer x");
response s = http.send(q, { timeout: 5000, redirects: 3 })?;
```

| Call | Gives |
|---|---|
| `http.get(read str url)` | `result<response, HttpError>` |
| `http.post(read str url, read str type, read str body)` | `result<response, HttpError>` |
| `http.send(read request q)`, `http.send(read request q, options o)` | `result<response, HttpError>` |
| `request.make(method m, read str url)` | `request` |
| `http.serve(u16 port, handle)`, `http.serve(u16 port, handle, limits l)` | `result<void, HttpError>`, an `err` only if it cannot listen |

```
enum method { get, head, post, put, patch, delete, options }
enum HttpError { net(NetError e), badUrl, badResponse, tooLarge, https, status(u16 code) }
```

- **A 404 is a `response`,** not an error. `status` is there for a program that wants to give one back as an `HttpError`.
- **`https://`** gives `err(HttpError.https)` in the first version. It never falls back to `http`.
- **Headers** are a `map<str, str>` with the names in lower case, as HTTP's names ignore case.
- **`options`** has `timeout`, in ms, 0 by default, which waits for ever; `redirects`, how many to follow, 0 by default, so a 3xx comes
  back as it is; and `maxBody`, 16 MiB by default.
- **The server takes one connection at a time** in the first version: it reads one request, calls the handler, writes the response, and
  closes. The handler is a plain function, and an `async` one is awaited at once.
- **`limits`** has `maxHeader`, 8 KiB by default, `maxBody`, 16 MiB, and `timeout`, 30 s for each request. A request past them gets
  413 or 408, and the handler is not called.
- **`response.bytes(read u8[] b, read str type)`** makes a response from bytes, and **`.header(name, value)`** gives a copy with a
  header added. `response.json()` takes a `str` the program has made.
- **Bodies** are read by `Content-Length` or `chunked`, and sent with `Content-Length`.
- **Not in the first version:** keep-alive, HTTP/2, compression, cookies kept between calls, multipart forms and proxies.

### Windows, drawing and sound

**Decided 2026-12-02.** Windows, drawing and sound are packages, added in [`libs { }`](#packages), and written in Fahr. The host does only what a
program in a sandbox cannot do: open a window, show a frame, give the next input event, and take a block of sound samples.

| Part | Where |
|---|---|
| Drawing | [fahrdraw](https://github.com/PUtils/fahrdraw) as a package: its encoder in Fahr, and its raster kernel, run through the `gpu` capability, or by FahrGPU's interpreter where there is no GPU |
| Mixing, effects and synthesis | A package, in Fahr |
| The window, its frames and its events | A package over the host's calls |

So a picture and a sound are worked out the same on every platform, and a new platform has a few calls to provide.

**What was left** (decided 2026-12-03):

- **The packages are `window`, `draw` and `sound`.**
- **A window** is opened, shown and asked for events. Several can be open at once:

```
Window w = window.open(320, 200, "Fire")?;
for (Event e in w.events()) { ... }
w.show(frame);
```

- **A resized window gives an event** with the new size, and the program decides what to draw.
- **Sound is blocks of `i16` samples,** two channels at 48000 a second. A call says how many are still waiting to be played.

**`draw`, `sound` and the events** (decided 2026-12-13). `draw` follows [fahrdraw](https://github.com/PUtils/fahrdraw)'s API, so what fahrdraw proves of a
frame holds for a Fahr program's.

**`draw`.** A frame is a list of commands. It is drawn when it is shown, by fahrdraw's kernel. Each call gives a `result`, with the
reason in a `DrawError`, and a refused call changes nothing.

| Call | What it draws |
|---|---|
| `Frame f = draw.frame(w, h)?` | A frame of `w` by `h` pixels, each at most 2048 |
| `f.clear(c)` | Every pixel, in the clip |
| `f.rect(x0, y0, x1, y1, c)` | Whole pixels `x0 <= x < x1`, `y0 <= y < y1` |
| `f.tri(a, b, c, colour)` | A triangle, its corners in 1/16 pixel, either winding, filling the pixels whose centres are inside |
| `f.cover(rule, a, b, c)`, `f.shape(colour)` | Smooth edges: triangles added to a shape, by `union` or `evenOdd`, then painted once, with 16 samples a pixel |
| `f.image(img, to, from, filter, opacity)` | Part of an `Image`, scaled into a rectangle, by `nearest` or `bilinear` |
| `f.text(font, s, x, y, c)` | A `str` from a `Font`, with kerning. A character the font lacks is U+FFFD, or `?` |
| `f.paint(p)` | What the following rectangles, triangles, shapes and text are filled with: `solid`, `linear`, `radial` or `conic`, with up to 256 stops |
| `f.clip(x0, y0, x1, y1)` | One rectangle that the following commands may change |
| `f.blend(mode)` | `over`, the default, or `replace` |

- **A colour is a `Color`:** sRGB bytes, premultiplied by alpha, mixed as they are stored. `rgba(r, g, b, a)` premultiplies.
- **A point is a `Point16`,** in 1/16 pixel, below 32768. `px(x, y)` makes one from whole pixels.
- **An `Image`** is made once from its pixels, `draw.image(w, h, read Color[] pixels)`, and kept with the window, not sent each frame.
- **A `Font`** is an atlas and its table, made by a tool from a font file. `draw` reads no font files.
- **The limits** are fahrdraw's: 2048 pixels a side, 256 stops, and a frame's commands within the size it was given.

**Events.** `w.events()` gives each waiting `Event`, and `w.wait()` waits for one:

```
enum Event {
    keyDown(Key key, Mods mods, bool again),     // again: held down and repeated
    keyUp(Key key, Mods mods),
    text(str s),                                 // what was typed, after the keyboard's layout
    mouseMove(panic i32 x, panic i32 y),
    buttonDown(Button b, panic i32 x, panic i32 y),
    buttonUp(Button b, panic i32 x, panic i32 y),
    wheel(panic i32 dx, panic i32 dy),
    resize(u32 in 1..65536 w, u32 in 1..65536 h),
    focus(bool on),
    close,
}
```

- **`Key`** names a key by where it is, as USB HID's usages do, so `Key.w` is the same key on every layout. Typed text comes in `text`.
- **`Mods`** has `shift`, `ctrl`, `alt` and `meta`, each a `bool`. **`Button`** is `left`, `right`, `middle`, `back` or `forward`.
- **Coordinates** are pixels of the window's frame, from its top left. They can be outside it while a button is held.
- **`close`** asks; the window stays open until the program calls `w.close()`.

**`sound`.** Sound out is blocks of `i16` samples, two channels at 48000 a second, left then right:

| Call | What it does |
|---|---|
| `Out o = sound.open()?` | Opens the output |
| `o.queue(read panic i16[] samples)?` | Adds samples, an even number, to be played after those waiting |
| `o.waiting()` | How many frames, a left and a right each, are still to be played |
| `o.pause()`, `o.resume()`, `o.close()` | As named |

**Mixing** is in `sound` too, in Fahr, and adds no host calls:

| Call | What it does |
|---|---|
| `Clip c = sound.clip(read panic i16[] samples)` | Samples kept to be played, two channels |
| `Mixer m = sound.mixer()` | Voices mixed into one block |
| `Voice v = m.play(c, volume, pan, loop)` | Starts a clip. Volume and pan are `clamp f64`, 0 to 1 and -1 to 1 |
| `v.stop()`, `v.set(volume, pan)` | As named |
| `m.render(edit panic i16[] out)` | Fills a block, which then goes to `o.queue` |

Mixing adds in 32 bits and clamps to `i16` once, so the same voices give the same samples on every platform.

### Changing a mode: `over`

**Decided 2026-11-25.** `over(name, mode);` changes the [overflow mode](#language) of a variable or a field, to `modulo`, `clamp`,
`panic`, `assertive` or `wassertive`. It is a statement with no value, and `over` is a keyword, so no function can be named `over`.

- **It lasts to the end of its scope,** from its line to the end of the block it is written in. After the block, the variable has
  its declared mode again. An `over` in an `if` branch or a match arm is allowed and ends with that branch, so the mode at every line
  is known at compile time, and paths never disagree after an `if`.
- **It takes any variable or field:** locals, globals, fields such as `over(p.x, modulo)`, and arrays, where `over(scores, clamp)`
  applies to every element.
- **Only the scope's own code changes.** The new mode applies to arithmetic written inside the scope. A function called from there
  uses the declared mode, as its author wrote it.

```
clamp i16 x = 0;
if (fast) {
    over(x, modulo);
    x = x + 1000;   // wraps
}
x = x + 1000;       // clamps: the declared mode

over(p.x, modulo);
p.x = p.x + 1000;   // wraps
bump(p);            // inside bump, p.x clamps as declared
```

- **A second `over` on the same name in the same scope** counts from its own line on (decided 2026-12-02).
- **`over` on a whole struct is a compile error,** and its fields are named one at a time, unless the struct is declared `lazy` (decided 2026-12-02).
  On a `lazy struct`, `over` changes all its integer fields. `lazy` means nothing else there:

```
lazy struct Node {
    modulo u8 a;
    panic i64 b;
}

over(node, clamp);          // node.a and node.b clamp until the scope ends
```

- **An `over` on an operand** matters only where there is no destination, since the [destination decides](#overflow-modes).
- **`over` comes after the declaration,** as any other use of a name.

An `over` on a global is nothing special with threads, since each thread is its own machine with its own globals.

### Overflow modes

**Decided 2026-12-02.** Every integer type has its overflow mode written: `modulo`, `clamp`, `panic`, `assertive` or `wassertive`.
There is no default, and a type without a mode is a compile error.

- **Everywhere:** variables, fields, parameters and return types, as the mode is part of the type.
- **The destination decides.** An expression follows the mode of where it is written, whatever its operands' modes are. With no
  destination, as in a comparison, the operands must share a mode, or it is a compile error.
- **`panic` on an unsigned type** means its arithmetic is proved not to wrap, or it is a compile error, as microFahr's plain unsigned
  types do now. On a signed type, overflow gives `Undefined`.
- **A range type's mode is optional.** Without one, every write is proved to be in range. With one, the mode handles a value outside
  the range, at the range's ends: `clamp` stops there, `modulo` wraps around the range, `assertive` stops the program, `wassertive` wraps,
  and `panic` is the same as no mode.
- **`assertive` and `wassertive` say nothing** (decided 2026-12-13). A `wassertive` value that does not fit wraps, as `modulo` does,
  with no message. An `assertive` one ends the program with exit code 126, with no message. No text goes anywhere, so neither needs a
  host call.
- **After each operation.** Each `+`, `-`, `*`, `/` and `%` fits its own result, so with `clamp i16`, `30000 + 30000 - 30000` is 2767.
  [`fahr.config`](#the-project-config) can apply the mode once instead, to the exact value of the whole expression, which makes it 30000:

```
express each;           // after each operation, the default
express end all;        // once at the end, for the whole project

express end file {      // once at the end, for the files listed
    // files here
}
```

  `modulo` gives the same either way for `+`, `-` and `*`.

```
clamp i16 add(clamp i16 a, modulo i16 b) {
    ret a + b;                  // clamps: the return type's mode
}

if (a + b > 0) { }              // compile error: clamp and modulo, with no destination

panic u8 sum = x + y;           // compile error unless proved to be at most 255

i64 in 0..100 n = 50;           // every write proved
clamp i64 in 0..100 hp = 50;
hp = hp + 80;                   // 99, the last value in the range
modulo i64 in 10..20 k = 19;
k = k + 1;                      // 10
```

**Steps inside an expression may go outside a plain range.** With no mode, or `panic`, only the write has to be in range, as in
microFahr; the steps have the type's own numbers. With another mode, each step is fitted to the range:

```
i64 in 0..100 n = 50;
n = n * 3 / 10;                 // 15: n * 3 is 150, and only 15 is written

clamp i64 in 0..100 m = 50;
m = m * 3 / 10;                 // 9: m * 3 clamps to 99
```

**A cast's mode is optional.** Without one, a value that does not fit follows the mode of where the result goes. With nowhere to take a mode from, as
in a comparison, it is written:

```
clamp u8 a = big as u8;             // 255: a clamps
clamp u8 b = big as modulo u8;      // wraps
if (big as clamp u8 > 9) { }        // without clamp, a compile error
```

`infi`, `inff`, floats and `bool` have no mode. Other examples on this page leave the mode out to stay short; in a program it is written.

**Where there is no declared destination,** as in an index, a shift's amount or a host call's argument, arithmetic uses the mode its operands share,
as in a comparison (decided 2026-12-02).

**A type argument's mode is written,** as anywhere else: `list<clamp i16>` (decided 2026-12-02).

### A lent global

**Decided 2026-12-02.** While a global is lent to a function, its own name is restricted, in that function and in everything it calls:

| Lent with | By its own name |
|---|---|
| `edit` | A compile error, to read or to write |
| `read` | It can be read. Writing it is a compile error |

```
global { ngc panic i64[4] g; }

ngc panic i64 f(edit panic i64[4] p) {
    g[0] = 1;           // compile error where f(g) is called: g is lent to f
    p[0] = 7;
    ret g[0];
}
```

microFahr accepts this, and both names then reach the same memory. Here nothing changes a parameter behind its function's back, so what is
proved about it stays true. The compiler sees every call, so the rule costs nothing while a program runs. Lending part of a global counts as
lending all of it. [The definition](../hol/fahrScript.sml) has it as `run_keeps_fixed` and `edited_is_gone`.

### The order things are worked out

**As in microFahr.** An expression is worked out from left to right, and in an assignment the place before the value: in `a[i] = f();` the index `i` is read before `f` runs. What was read
stays as it was, even if a later call changes the variable, so with `f` setting `g` to 3, `g + f()` uses the `g` from before. The second side of `and`, `or` and `?:` is worked out only
where it is needed.

### Loops and contracts

**Decided 2026-12-02.**

- **`unbound` is written in front of a loop,** as it is in front of `ret if`: `unbound while (running) { ... }`.
- **The compiler, then the prover, shows that a loop ends.** The compiler accepts the shapes it recognises, such as a counting `for`.
  Any other loop needs a `decreases`, which the prover checks, or `unbound`.
- **Contracts are part of the grammar:** `requires`, `ensures`, `invariant` and `decreases`. The compiler reads them and checks their
  types, as it does other code.

```
for (panic i64 i = 0; i < n; i = i + 1) { }     // the compiler sees that it ends

while (lo < hi)
    decreases hi - lo                           // the prover checks
{ ... }

unbound while (running) { frame(); }
```

**In `ensures`, `ret` is the function's result,** and so is `return`: `ensures ret * 2 <= n`.


**What a contract says** (decided 2026-12-02): any `bool` expression that changes nothing, and three more words:

| Written as | Means |
|---|---|
| `forall (i in 0..n) xs[i] >= 0` | It holds for every `i` in the range |
| `exists (i in 0..n) xs[i] == 0` | It holds for at least one |
| `old(x)` | `x`'s value when the function started, in `ensures` |

A contract can call any function that changes nothing and is proved to end.

**A contract or loop that cannot be shown to hold fails the build.** What was shown needs no check while the program runs, so the check is left
out, and the build lists what it left out and why. How proving fits into building is under [the compiler](#the-compiler-and-the-prover).

**So far,** what `frc` cannot show is a warning, and nothing relies on it. [`frc prove`](../frc/README.md#frc-prove) has HOL4 prove it, for functions on numbers and `bool`, and then `frc build` uses it.

### Recursion

**Decided 2026-12-02.** Recursion is off by default. A project enables it in [`fahr.config`](#the-project-config), for every function or only for
those marked `recursive`:

```
recursion enable all all;           // every function, without `recursive`
recursion enable all function;      // only functions marked `recursive`

recursion enable file all {         // as the first, for the files listed
    // files here
}

recursion enable file function {    // as the second, for the files listed
    // files here
}

recursion disable;                  // none at all, the default
```

**A recursive function is treated as a loop.** It is bounded, with a `decreases` that shows it ends, or marked `unbound`.

```
recursive ngc panic i64 fact(i64 in 0..21 n)
    decreases n
{
    ret if (n == 0) 1 else n * fact(n - 1);
}
```

- **The compiler turns recursion into a loop** where that does not change what the program does.
- **Bounded recursion that cannot become a loop needs a largest depth** that the compiler can work out, as a range type gives:
  `fact(i64 in 0..21 n)` is at most 21 levels. Without one it is a compile error, since the stack is sized when the program is built.
- **`unbound` recursion that cannot become a loop with fixed memory is a compile error,** as `ret 1 + walk(next);` is when it needs a
  growing stack. So the stack still cannot run out.

- **Functions that call each other** all follow the rule: each one in the circle is written `recursive`, with a `decreases` or `unbound`.
- **Both `file` forms can be in one config,** if no file is in both.

### The words in front of a function

**Decided 2026-12-02.** `recursive`, `unbound`, `gc` or `ngc`, and the others come in any order, before the return type. `fahr.config` can
restrict a project, or the files listed, to one order or a few.

In the statement, `gc` stands for `gc` or `ngc`:

```
order (recursive unbound gc) all;                           // one order, for the whole project
order (recursive unbound gc) (gc recursive unbound) all;    // either of two

order (gc recursive unbound) file {                         // for the files listed
    // files here
}
```

### Generics

**Decided 2026-12-02.**

- **Type parameters come after the name,** in a definition as in a use: `struct Pair<A, B>`, `T max<T>(T a, T b)`.
- **A call's types are worked out from its arguments,** or written: `max(a, b)` or `max<clamp i16>(a, b)`. They are written where the arguments do
  not settle them.
- **A bound is optional.** Without one, the body is checked for each type it is used with. With a trait as a bound, it is checked once, and a type that
  does not implement the trait is refused at the call.
- **Types only.** A generic takes no numbers, so an array's length comes from a label, or its memory from `alloc`.

```
struct Pair<A, B> {
    A first;
    B second;
}

ngc T max<T>(T a, T b) {                        // checked for each T used
    ret if (a > b) a else b;
}

ngc f64 total<T : Shape>(read T[] xs) { ... }   // T implements Shape

clamp i16 m = max(a, b);
```

- **One copy is compiled per type used,** so no pointer hides in a type the compiler cannot see, which pointer maps need.
- **Several bounds are joined with `+`:** `T : Shape + Named`.
- **A proof about a generic is done once** where a trait with contracts bounds it, and otherwise once per copy.

**Bounds that take types** (decided 2026-12-13). A trait can have type parameters, and a bound can name it with its types, as in `T : Into<str>`:

```
trait Into<U> {
    U into(read self);
}

impl Into<str> for Point {
    gc str into(read self) { ret `(${self.x}, ${self.y})`; }
}

gc void show<T : Into<str>>(read T x) {
    print(x.into());
}
```

- **A type can implement the same trait for several types,** as `Into<str>` and `Into<f64>`. A call that could mean either is a compile
  error until the types are written, as in `x.into<str>()`.
- **The bound's types can name the generic's own parameters,** as `T : Into<U>` in `U convert<T, U>(read T x)`.
- **Still one copy per type used,** so the compiler knows every type at every call, and pointer maps are unchanged.

### Names and returns

**Decided 2026-12-02.**

- **`ret` and `return` are the same keyword in two spellings,** and both are valid wherever either is, in `spec` functions and
  conditional returns too.
- **`!` binds tightly and the word `not` loosely:** `!a == b` is `(!a) == b`, and `not a == b` is `not (a == b)`. In microFahr both are loose.
- **`-` may continue a name,** as in microFahr: `my-value` is one name, and subtraction needs its spaces, `a - b`.
- **There is no `const`.** [Labels](https://github.com/PUtils/microFahr/blob/main/docs/reference/labels.md) name constants, and
  `const` is not reserved.

### The compiler and the prover

**Decided 2026-12-02.**

- **The compiler is called `frc`.**
- **The first one is written in microFahr,** and built with `mfc`. It is unproved, runs in nanoFahr's sandbox, and is tested against [the HOL4
  definition](../hol). Since Fahr extends microFahr, it can later be moved to Fahr with few changes.
- **Proving is a step of its own in `frc`,** and works closely with compiling: a build uses what was proved, and fails where the program depends on a
  proof that is missing or does not hold.

What this asks of microFahr, which has no recursion and whose host offers no files yet: the parser keeps its own stack, and the source comes in
and the program goes out through standard input and output until the host has files.

**Commands** (decided 2026-12-02):

| Command | What it does |
|---|---|
| `frc build` | Compiles |
| `frc prove` | Proves |
| `frc both` | Proves everything, then compiles |
| `frc fix` | Fixes the first error, where the fix is known |

`--pedantic` works with each, and makes warnings errors.

**An error or a warning** says where it is, with the line and carets under the code, the reason in that place, and what can be done: `frc fix` where it has
a fix, the option of `fahr.config` that changes it, and the pages of the documentation to read. A warning also says what to keep in mind if it is left. `--concise`,
or `report short;` in `fahr.config`, writes each on one line; `report long "logs" "frc.log";` also writes them to a log.

**When a proof is missing or out of date,** a build runs the proof step for it. `fahr.config` can turn that off:

```
proof auto;         // the default
proof manual;       // a build only checks what was proved, and fails where something is missing
```

### Web pages

**Decided 2026-12-06.** A program can be built as a web page: a page, and a `.wasm` file holding nanoFahr's runner and the
program's bytecode. How the page runs it is one option, the same for the whole project:

```
web worker;         // the default: nanoFahr's proved runner, in a web worker
web jspi;           // the proved runner on the page, through JavaScript Promise Integration
web c;              // nanoFahr's C VM, tested and not proved
```

The compiler's `--web` flag says the same for one build, and wins over `fahr.config`, as `--pedantic` does. The proved runner is
one call from start to end, so the page runs it where it can wait for the screen: in a worker, which needs the page to be
cross-origin isolated, or through JavaScript Promise Integration, which only some browsers have. **A proved page never falls back
to the C VM:** in a browser that cannot run it, it says so, so that a page is proved or not by how it was built, not by the
browser it is opened in. `mfc --target web --web` is the same in microFahr. frc has no web target yet; it reads the option and
keeps it for one.

### Language

| What | Decided | Where |
|---|---|---|
| **Overflow per variable** | Part of the type: `clamp i16 x` stays at its limit, `modulo i16 x` wraps, `panic i16 x` gives `Undefined`, `assertive i16 x` ends the program with code 126, `wassertive i16 x` wraps, both saying nothing. An expression follows the mode of where it is written, so `a + b` going into a `clamp` clamps. Only `panic` on a signed type reserves its lowest value and needs proof before use. In detail: [overflow modes](#overflow-modes) | [roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr) |
| **Loops must end** | A loop not proved to end is a compile error, unless marked `unbound`. A reachable `break` alone is not a reason; a counter moving towards a bound is. Some loops that end will be refused. In detail: [loops and contracts](#loops-and-contracts) | [roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr) |
| **`lang nano (read a, write b) { ... }`** | Inline nanoFahr, as C's `asm volatile`. No optimiser moves or removes it. The variables it reads and writes are named in front, and it declares its registers. What comes out counts as unproved. No C blocks | [roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr) |
| **`lang fahrgpu { kernel blur { ... } }`** | The second `lang`, for FahrGPU. The block has named kernels, which the program starts with `gpu.dispatch(blur, 64);` through the `gpu` capability. A kernel is the text of FahrGPU's own assembler at first, and in Fahr's syntax later. The channel's meaning is sequential, and what comes out is unproved unless Fahr proves the kernel race-free | [roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr), [graphics.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/graphics.md#writing-a-kernel) |
| **Hot reload per function** | `hot`, with the other words in front of a function, marks one that can be replaced while the program runs. It is off until `fahr.config` allows it, with `hot all;` or `hot file { }`. New code is checked, then runs as bytecode in the function's slot, in the sandbox. Before it is swapped in, it is proved against the function's `.ifahr` signature and contracts (decided 2026-12-13), and nothing else is proved again. Not a JIT | [roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr) |
| **File extensions** | `.fahr` for Fahr source, `.ifahr` for what a file imports, like a header. `.mfahr` is microFahr's, `.nfahr` nanoFahr's. microFahr does not use `.fahr` | [roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr) |
| **Integer widths** | Stated in the type, `i32`, `i64`. No `int` or `long`. The machine word is 64 bits on every target. The widths themselves are under [number widths](#number-widths) | [fahr-memory.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/fahr-memory.md#globals) |

### Memory

From [fahr-memory.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/fahr-memory.md). Its status is "proposed": these are
the decisions it records, to be tested against a prototype. Fahr's syntax for them follows the table.

| What | Recorded as decided |
|---|---|
| **`gc` or `ngc` on every function** | An unmarked function is a compile error |
| **Two separate questions** | Who frees (`gc` or `ngc`) and who times defragmentation (the programmer or the runtime). All four combinations allowed |
| **Config only restricts** | A file or project can be `ngc` only or `gc` only. It never changes what code means. The file is now [`fahr.config`](#the-project-config) |
| **Nodes** | Runtime, stack, `gc` and `ngc` share the memory the `.nfb` declares, fixed at load |
| **One `global { }` per project** | In any file, run first, top to bottom, each global stating where it lives |
| **Crossing changes authority, not the address** | A value passed between `gc` and `ngc` stays where it is |
| **Dead pointers give `Undefined`** | A generation in the allocation's header and in the pointer's top bits |
| **Pointer maps, not handles** | So casts between pointers and integers are forbidden, unions holding pointers too, and addresses are not visible |
| **`defrag()`** | The programmer's call, compaction per chunk. Or the runtime decides, from the fragmentation metric, never a clock |
| **Values by default** | A struct in a struct or an array sits inline |

**Decided 2026-12-02:**

- **Pointers have two spellings,** and both are valid everywhere: `T *` with `&p`, as in microFahr, where `ptr` and `adr` are words for `*` and `&`;
  and `ptr<T>` with `pointer_to(p)`.

```
Point * a = &origin;
ptr<Point> b = pointer_to(origin);      // the same type, and the same pointer
```

- **What crosses between `gc` and `ngc`:** flat values and whole arenas cross without a copy. Anything else that holds pointers is copied.
- **Other pointers to a value that was handed over** give `Undefined`. The compiler warns wherever it can see one being used.
- **A borrow never outlives its call.** It cannot be stored, returned or captured. A value to keep is a pointer.
- **A slot whose generation is full is retired,** so an old pointer can never look alive. This costs address space, not correctness.
- **A global's initial value is a constant.**
- **An arena is a name given to `alloc`,** and `reset` frees everything in it at once:

```
arena level;
Point[] * ps = alloc<Point>(100, level) else { ret 1; };
level.reset();                          // every pointer into level is now Undefined
```

- **`pin(p)` and `unpin(p)`** say that `defrag()` must not move an object, and that it may again.
- **The first compiler has both `gc` and `ngc`.**
- **`alloc` in a `gc` function gives collected memory,** and in an `ngc` function memory to free by hand.
- **`fahr.config` can restrict a project or a file to one of them.** `strict` covers the libraries used too, and `lazy` only the project's own code:

```
memory ngc strict all;          // no collector runs at all
memory ngc lazy all;            // the project's own code is ngc, and a library may collect

memory gc lazy file {           // for the files listed
    // files here
}
```

- **K&R parameters are allowed,** with the types after the parentheses:

```
ngc panic i64 add(a, b)
    panic i64 a;
    panic i64 b;
{
    ret a + b;
}
```

**What was left** (decided 2026-12-03):

- **`defrag();`** packs all memory, and **`defrag(level);`** one arena. Either is a compile error where something is lent.
- **`scatter()`** says how scattered the free memory is, from 0 to 1.
- **There is no `slreturn`.** The compiler places a returned value on the border between `gc` and `ngc` where that helps.
- **An index can know its array,** and then gives `Undefined` once its slot has been freed:

```
Node[1024] nodes;
index<nodes> left = nodes.add(n);
nodes[left]                     // Undefined if that slot was freed
```

- **An arena can be reset with something pinned in it.** `pin` only stops an object from being moved.
- **A lent value stays where it is.** Nothing is copied or moved.

**Open:** how often a pointer is proved live in a tight loop, which is to be measured: see fahr-memory.md's "What to measure first".

### From microFahr

Decided in [microFahr's design](https://github.com/PUtils/microFahr/blob/main/docs/design.md) and
[reference](https://github.com/PUtils/microFahr/blob/main/docs/reference/README.md), and carried into Fahr because Fahr extends it.
Where Fahr changes one of them, the section on it says so.

| What | In microFahr |
|---|---|
| **`Undefined`** | A reserved value, the lowest of each signed type. Signed arithmetic spreads it with `cadd`, `csub` and `cmul`. A value must be proved before a condition, an index, a divisor or a host call: `is Undefined`, `else`, or `skip` |
| **Range types** | `i64 in 0..100`: never `Undefined`, always in range. How a proof crosses a call or goes into memory. Every write is proved |
| **Proof by the compiler** | An index not proved in range, a divisor not proved non-zero, and unsigned arithmetic not proved not to wrap are compile errors. Ranges learnt from C-style `for` and from conditions |
| **`modulo`** | The first overflow mode, on unsigned types. Changed in Fahr: [overflow modes](#overflow-modes) |
| **Labels** | `@NAME (value)`, C's `#define` without its trap. No `const`, and none in [Fahr](#names-and-returns) |
| **Loop invariants** | `invariant` and `decreases` between a loop's condition and its body, checked by HOL4 through `mfc --proofs` |
| **Borrows** | `read` and `edit`, for the call only. Nothing is freed while borrowed. Fahr adds a rule for [a lent global](#a-lent-global) |
| **Manual allocation** | `alloc<T>(n)` gives `T[] *` or `Undefined`. A 15-bit generation; a block that reaches the top is retired, not wrapped |
| **No implicit conversions** | `as` is always written. `and`, `or`, `not`; conditions are `bool` |
| **Initial values** | Reading a variable with no value is a compile error |
| **A stack that cannot run out** | Sized from the whole program, as recursion is refused. In Fahr, see [recursion](#recursion) |
| **Hosts** | `host` declarations naming a capability. In Fahr they are declared in an `.ifahr`, and custom ones have dotted names: [host calls](#modules-and-host-calls) |

### Proofs in the program

**Decided 2026-12-03.** The words the prover already uses are kept. [`mfc --proofs`](https://github.com/PUtils/microFahr/blob/pr1nted/prover-in-mfc/docs/prover.md) has them, and
[prover.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/prover.md) describes them.

| Written as | Meaning |
|---|---|
| `spec T name(...) { ... }` | A definition: a pure, total function, which runs |
| `theorem name(params) requires ... ensures ... { ... }` | A claim: the signature is the statement, the body the proof |
| `requires`, `ensures` on a function | Its [contract](#loops-and-contracts) |
| `invariant`, `decreases` on a loop | What stays true, and what gets smaller |
| `have fact by reason;` | One proof step |
| `example { assert ...; }` | A checked example |

Braces, `;`, types before names, and no `end`, `qed` or `proof` keyword. HOL4's kernel checks every theorem.

- **A theorem's body is `have` steps and their reasons only.** Anything else HOL4 can do goes in a `.sml` file beside the program.
- **`assert` in ordinary code** is proved where the prover can, and checked while the program runs where it cannot. One that fails stops the program. The build lists which are
  checked.

```
ngc void pay(panic i64 amount) {
    assert amount > 0;
    ...
}
```

## What is still open

The language was decided from 2026-11-22 to 2026-12-13. These are left, and none holds up the first compiler.

| Question | Where |
|---|---|
| **Whether more breaks from microFahr are added** | [Fahr extends microFahr](#fahr-extends-microfahr) |
| **How often a pointer is proved live** in a tight loop: to be measured | [Memory](#memory) |

## Order

1. **Fahr extends microFahr.** Decided 2026-11-22.
2. **Design the language.** Decided by 2026-12-03, but for [what is still open](#what-is-still-open).
3. **Write down the grammar.** Done, for the whole language: [the grammar](grammar.md), checked against its examples and against Life, the fire,
   `sum_to` and `count_low` written in Fahr.
4. **Define that core in HOL4,** begun in [hol](../hol) with integers and their modes, expressions, statements, calls, structs, globals and host calls. It starts
   from `slice`, with an interpreter for tests, and the reference pages as statements about
   it. microFahr's proof plan step 3, for Fahr.
5. **Memory:** decided, see [memory](#memory). The measurements fahr-memory.md lists first are made, with `mfc`
   programs as the workload.
6. **The first compiler,** [`frc` in microFahr](#the-compiler-and-the-prover), is built on the core, and Life and the
   fire compile as Fahr. Done 2026-12-03.
