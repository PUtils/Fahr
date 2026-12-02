<h1><img src="logo/fahr-mark.svg" alt="" height="32"> Fahr</h1>

**Status: design, 2026-12-02. Nothing here is built.** This page gathers what is already decided about Fahr, which so far is spread
over nanoFahr's and microFahr's pages, and lists what is still open, in the order it needs deciding. The shape of a program in the core
is in [the grammar](grammar.md). Nothing technical blocks
starting. What is missing is a specification, and the decisions below.

Links to nanoFahr go to its `main` branch. Links to microFahr's proof work go to its `pr1nted/prover-in-mfc` branch, where it is.

## How decisions are made

**Fahr's syntax and semantics are designed, not derived.** This page lays out options, their costs and a recommendation, and a
recommendation is input to a decision, not the decision. An item is under [Decided](#decided) only if it has been decided, here or
on a page that records decisions. Every other syntax or semantics item is open.

## What Fahr is

The language above [nanoFahr](https://github.com/PUtils/nanoFahr). It compiles to nanoFahr bytecode, and runs inside its sandbox.
[microFahr](https://github.com/PUtils/microFahr) is its first thin slice, built to find out what real code needs, and Fahr extends it.

**microFahr is minimal on purpose.** That is why it has no `switch` or `case`, no bitwise operators, no `const` and no generics. Fahr
adds most such things on top, along with what microFahr left for Fahr: `gc` and `ngc`, overflow modes, loops that must end, inline `lang`
blocks, hot reload, modules and, later, threads. How each addition looks and what it means is open. ENOUGH!, the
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

Each row links to where it was decided. "Decided, not designed" means the rule is fixed and its details are not; the details are
open.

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
| `mfc`, C built with CompCert | A base for Fahr's first compiler, or a second implementation to compare against, as [6](#6-the-compiler) decides |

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

Open: whether these breaks are the only ones allowed, and whether a tool applies them, such as one adding `ngc` to each
function, `panic` to each integer type without a mode, and a `decreases` or `unbound` to each loop the compiler cannot see ends.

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

What follows from this and is still open is under [What Fahr adds](#1-what-fahr-adds-to-microfahr).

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
  a `u64` of 10^18 or more. An `Undefined` `inff` keeps two reserved digits, one for the dot; what the first carries is
  left open. It spreads through arithmetic as on the other signed types.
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

**Open:**

| Question | Recommendation |
|---|---|
| **What the first reserved digit of an `Undefined` `inff` carries** | |
| **How `inffN` rounds** | To nearest, ties to even, as IEEE 754 |
| **How a result that never ends is found,** for plain `inff` | Division: the divisor, reduced, has a prime factor other than 2 and 5. Roots: the value is not a perfect power. Other functions, such as `exp`, are not defined on plain `inff` |
| **Assignment and passing:** copy the digits, or move them | Copy on `=`, borrow with `read` and `edit`, so a value freed at the end of its scope has one owner |
| **`inff` with different precisions,** as in `inff20 + inff100` | `as` is written, as for any two types |
| **`inff` `as` a float** | Rounds to nearest; past the float's range, infinity, or the target's mode where it has one |
| **Literals** for `infi`, `inff`, `i4` and `u4` | |
| **A limit on growth,** so one value cannot take all memory | |
| **How a reader sees the cost:** the compiler warns on `infi` and `inff` in a loop, or nothing | |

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

- **`bitSize(x)`** is the number of bits a value takes in memory, padding and an `enum`'s tag included. It takes a type or a
  value: `bitSize(i64)` is 64, `bitSize(i4)` is 4, and `bitSize(i4[10])` is 40, as arrays pack them.
- **`byteSize(x)`** is `bitSize(x)` divided by `byteBits()`, rounded up, so `byteSize(i4)` is 1.
- **`byteBits()`** is 8, the bits in a byte. It never changes, and the compiler folds it to a constant; it is there so code says
  why it divides.
- **On `infi` and `inff`** the size counts the handle and the digits allocated now, so it is known only at runtime and changes as
  the value grows.

```
i64 bytes = (bitSize(header) + byteBits() - 1) / byteBits();
infi big = choose(1000, 500);
i64 used = byteSize(big);       // the handle and its digits, now
```

**Open:**

| Question | Recommendation |
|---|---|
| **The layout rules,** since sizes make padding and field order visible to programs | Fields in the order written, each aligned to its own size, as C does, so a struct matches C's |
| **`bitSize(infi)` on the type,** with no value | The handle alone, the space it takes in an array or struct |
| **An array or struct holding `infi`:** its handles alone, or all their digits too | All their digits too, as on a single value |
| **A bit cast's syntax,** `as bits` | |
| **Bit casts and `Undefined`:** a cast into a `panic` type can make its reserved value | Allowed, so the result needs proof before use, as any `panic` value |
| **The byte order** a bit cast between an array and a wider integer sees | Little-endian, fixed on every target, as the word size is |

### Bit operations

**Decided 2026-11-22.** C-like, with changes.

| Written as | Meaning |
|---|---|
| `&`, `\|` | Logical and and or, as in microFahr. Not bitwise |
| `&&`, `\|\|` | Bitwise and and or: the reverse of C |
| `<<`, `>>` | Shifts, as in C |
| `<<\|`, `\|>>` | Rotate left and right: bits that leave one end come back at the other |
| `^` | Bitwise xor, as in C. Follows from "C-like"; still to confirm |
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
u8 y = x with #3 = 1;    // a copy of x with bit 3 set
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

So `x && 1 == 0` is `(x && 1) == 0`, where C reads it as `x && (1 == 0)`.

**A known trap.** `&&` and `||` mean bitwise here and logical in C, so a C programmer's `a && b` means something else in Fahr.
This is noted, not a reason to change it, and the swap option is the answer for those who want C's meanings.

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

There is no count form, such as `break 2;`.

### `goto`

**Decided 2026-11-23.**

- **Reach: forward and backward, within one function.** A backward `goto` counts as a loop, so the rule that loops must end applies
  to it: it needs a `decreases` the prover checks, or `unbound`, or it is refused.
- **Syntax:** a label is written `name:`, as a loop's name is, and `goto name;` jumps to it. A label cannot share its name with a
  loop or a variable.
- **Scopes: as `break`.** Jumping out of a scope closes the files and frees the arenas that scope holds. Jumping into a block, or
  past a variable's declaration to code that uses it, is a compile error.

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

It is the pass-up only when followed by `;`, `)`, `,`, `]` or `.`. Anything else is `?:`, so `(toInt(t)?) + 1` needs its
parentheses.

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

- **A function that throws says so,** with a descriptor beside `gc` or `ngc`:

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

**Open:**

| Question | Recommendation |
|---|---|
| **Named and positional in one call,** as in `prog a.txt --count 3` | Allowed, positional first, as most tools do |
| **Parameter types with no text form,** such as pointers, `enum`s with payloads, or structs | A compile error at the entry, naming the parameter |
| **Arrays and lists,** such as `str[] files` | The flag repeated, `--files a --files b`, or the positional arguments left over |
| **The exit code** when arguments are wrong | 2, as Unix tools use for a usage error |
| **How a name with `-` is written,** since `my-value` is one name in microFahr | `--my-value`, as written |
| **Reading the arguments elsewhere,** outside the entry | A host call giving them as text, for a library that needs them |
| **How `Undefined` in a returned `i64` exits** | |
| **The statement's form** among [the config's other statements](#1-what-fahr-adds-to-microfahr), whose syntax is open | |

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

**Methods, from JavaScript, in camelCase,** borrowed for their ease of use. Confirmed: `upper()`, `lower()`, `trim()`,
`padStart(n, s)` and the replace family. Proposed, with the final list open: `trimStart()`, `trimEnd()`, `padEnd(n, s)`,
`repeat(n)`, `slice(a, b)`, `at(i)`, where a negative `i` counts from the end, `split(sep)`, `join(sep)` on arrays, `indexOf`,
`lastIndexOf`, `includes`, `startsWith`, `endsWith`, and `toStr()` on values. JavaScript's duplicates, `substr`, `substring` and
`charAt`, are left out.

**The replace family.** `replace` changes every match, `replaceFirst` the first, `replaceLast` the last, and `replaceIndex[n]` the
`n`th. `replaceIndex` is written with brackets, and `n` is positive only: a negative `n` is refused.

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

**camelCase for the whole standard library,** so the sort functions are `sortBy`, `sortStable`, `sortedStable`, `sortedBy` and
`sortDesc`, and the encodings `shiftJis` and `eucKr`. This covers the library only.

### Parse blocks

**Decided 2026-11-25.** A parse block reads JSON, XML, CSV and similar text with no regular expression and no library call. Its
template looks like the text itself, with the wanted parts marked.

- **`lazy parse(s) { template }` or `strict parse(s) { template }`.** Exactly one of `strict` or `lazy` is required, written in
  front as `gc` and `ngc` are. `strict` cares about whitespace, and `lazy` does not.
- **`parse` is a keyword,** so no function can be named `parse`.
- **A capture is written `${i64 age}`,** a type and a name as in a declaration, with the marks of a string template. Each capture is
  a new variable after the block.
- **A template shaped like JSON or XML is matched by structure.** Keys can come in any order, and extra keys are skipped. Any other
  template is plain text, matched in order.
- **`repeat(n, sep) { ... }` repeats a part.** `n` is the number of times, and an empty `n` or `-1` means no limit. `sep` is
  optional, matched between items and never after the last; CSV rows use `"\n"`. Each capture inside a `repeat` becomes a
  `list<T>` of its values, in order, and a `repeat` inside a `repeat` gives a list of lists.

```
lazy parse(body) {
    { "name": ${str name}, "age": ${i64 age} }
}?;

lazy parse(body) {
    [ repeat(-1, ",") { { "id": ${i64 id} } } ]
}?;

strict parse(text) {
    name,age
    repeat(-1, "\n") { ${str name},${i64 age} }
}?;
// gives list<str> name and list<i64> age
```

**Open:**

| Question | Notes | Recommendation |
|---|---|---|
| **What a mismatch gives** | The examples use `?`. The call's fallback hardly fits, since the braces are the template | A `result`, whose error says where the match failed |
| **Recognising JSON and XML** | How the compiler tells a template's shape. Whether CSV is a recognised format too, for its quoting | |
| **`strict` in a recognised format** | What whitespace means when keys are matched by structure | |
| **`repeat`'s counts** | Whether a `repeat` with no limit may match zero times; what an exact `n` does when the input has more items | |
| **Capture types** | Which types a capture may have: numbers, `str`, `bool`; whether a [`pattern`](#strings) can be used inside a template | |
| **`repeat`, three times** | `repeat` also names a string method, `s.repeat(n)`, and the last step of a [protocol](#threads-and-async), `repeat;` | |
| **Its meaning in HOL** | How it is defined under [the rule](#the-rule) | Linear time, as a `pattern` is |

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

### Lists and maps

**Decided 2026-11-22 and 2026-11-23.**

- **`list<T>`** is a built-in linked list. The compiler knows it, so `sort` and loops work on it as on arrays.
- **`map<K,V>`** is a built-in hash map.
- **`hash(x)`** hashes any value.

The shape of a list, with its names still to confirm:

```
list<i64> xs = [3, 1, 2];
xs.push(4);
for (i64 x in xs) { ... }
```

**Maps iterate in insertion order,** so what a program outputs never depends on the seed.

**Maps use keyed SipHash-1-3.** By default the seed comes from the `entropy` host call at start, so a build is bit for bit
reproducible and the seed still differs from run to run. `fahr.config` can state one instead. The default is in
[default.md](default.md). This replaces an earlier default of a seed made up per build, which made two builds of the same source
differ.

**`hash(x)` is unkeyed and fixed for good,** so its value can be stored. An algorithm can be named, as a sort method is:
`hash("ada", xxh3)`.

### Sort

**Decided 2026-11-22, and redesigned 2026-11-23** as several functions, so that none takes many parameters:

| Written as | What it does |
|---|---|
| `sort(xs);` | Sorts `xs` in place, by a method the compiler picks |
| `sort(xs, quick);` | Sorts `xs` in place, by the method named |
| `i64 a[n] = sorted(xs, merge);` | A sorted copy, leaving `xs` as it was |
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

**A stable version** of `quick` or `select` costs memory or time, and each method's page says what.

**It works under `ngc`,** with no hidden collected allocation.

### Threads and async

**Decided 2026-11-23.**

**Each thread gets its own machine,** a nanoFahr instance, with a proved interface around them. What both sides need, and need
fast, stays in the channel between them, and the channel's interface is where the safety of multithreaded code is built and proved.
This sits between [3](#3-threads)'s level 1, messages, and level 3, handing blocks over.

```
chan<i64> jobs = channel(16);
chan<i64> done = channel(16);
thread<void> w = spawn worker(jobs, done);
jobs.send(42);
i64 r = done.recv();
join(w);
```

`recv` blocks. **`spawn` starts a named function** (decided 2026-12-02), so everything a thread gets is in the call.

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

table.share();          // nobody can write to it now
a.send(table);
b.send(table);          // both can read it
```

Small values are copied.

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

```
nondet async void serve(...) {
    match (await race(nextClient(), shutdown())) { ... }
}
```

### Modules and host calls

**Decided 2026-11-23.**

**`import name;` imports a module by its name.** The compiler finds `name.ifahr` along the paths `fahr.config` lists, and folders
give dotted names. Source never names a file path.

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
i64 n = geometry.@MAX_SIDES;
import geometry { @MAX_SIDES };
i64 m = @MAX_SIDES;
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

- **Host calls are declared in an `.ifahr`,** like any module, and `frc` generates the matching C header for the embedder. A
  program imports a host module like any other:

```
// acme/db.ifahr
host result<i64, str> query(read str sql, edit u8[] out) = "acme.db.query";
```

- **Only copied values cross a host call:** numbers, `bool`, `str`, arrays, plain structs and enums, encoded in a fixed format and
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

**The standard library has TCP and UDP sockets, an HTTP client with TLS, and an HTTP server,** from the start. TLS comes from the
host at first, so it is trusted code until a proved one exists.

**The HTTP server is one handler,** as in Go's `net/http`:

```
http.serve(8080, handle)?;
async response handle(read request r) {
    if (r.path == "/") { ret response.text("hi"); }
    ret response.status(404);
}
```

**Access, both ways.** By default the host decides which paths and addresses it grants, as now. A project can also state them in
`fahr.config`, and the host then grants those, or fewer:

```
access {
    files "./data" read;
    files "./out" write;
    net "api.example.com:443";
    net listen 8080;
}
```

### Windows, drawing and sound

**Decided 2026-12-02.** Windows, drawing and sound are packages, added in [`libs { }`](#packages), and written in Fahr. The host does only what a
program in a sandbox cannot do: open a window, show a frame, give the next input event, and take a block of sound samples.

| Part | Where |
|---|---|
| Drawing | [fahrdraw](https://github.com/PUtils/fahrdraw) as a package: its encoder in Fahr, and its raster kernel, run through the `gpu` capability, or by FahrGPU's interpreter where there is no GPU |
| Mixing, effects and synthesis | A package, in Fahr |
| The window, its frames and its events | A package over the host's calls |

So a picture and a sound are worked out the same on every platform, and a new platform has a few calls to provide.

**Open:**

| Question | Recommendation |
|---|---|
| **The packages' names and functions** | |
| **The sound format** the host takes, and how a program keeps ahead of it | Blocks of `i16` samples, two channels at 48000 a second, with a call that says how many are still waiting |
| **More than one window,** and resizing | One to start with, as microFahr's host has |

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

**Open:**

| Question | Recommendation |
|---|---|
| **`over` and the destination's mode:** the [destination decides](#overflow-modes), so an `over` on an operand matters only where there is no destination | As that rule says |
| **A whole struct,** or only its integer fields | Only its integer fields, as a mode means nothing on the others |
| **A second `over` on the same name in the same scope** | |
| **`over` on a global, with threads** | |
| **`over` before a declaration** | Only after, as any other use of a name |

### Overflow modes

**Decided 2026-12-02.** Every integer type has its overflow mode written: `modulo`, `clamp`, `panic`, `assertive` or `wassertive`.
There is no default, and a type without a mode is a compile error.

- **Everywhere:** variables, fields, parameters and return types, as the mode is part of the type.
- **The destination decides.** An expression follows the mode of where it is written, whatever its operands' modes are. With no
  destination, as in a comparison, the operands must share a mode, or it is a compile error.
- **`panic` on an unsigned type** means its arithmetic is proved not to wrap, or it is a compile error, as microFahr's plain unsigned
  types do now. On a signed type, overflow gives `Undefined`.
- **A range type's mode is optional.** Without one, every write is proved to be in range. With one, the mode handles a value outside
  the range, at the range's ends: `clamp` stops there, `modulo` wraps around the range, `assertive` stops the program, `wassertive` warns and wraps,
  and `panic` is the same as no mode.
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

**Open:**

| Question | Recommendation |
|---|---|
| **A type argument's mode,** as in `list<i64>` | Written, as anywhere else: `list<clamp i16>` |
| **The mode of an index, a shift's amount and a host call's argument,** which have no declared variable as destination | |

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

What else may be written inside a contract, such as `forall` and `exists`, is open.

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

**Open:**

| Question | Recommendation |
|---|---|
| **Functions that call each other** | Every function in the cycle follows the same rules |
| **Several `recursion` statements in one config,** such as both `file` forms, since each option is stated once | Both `file` forms allowed together, with no file in both |

### The words in front of a function

**Decided 2026-12-02.** `recursive`, `unbound`, `gc` or `ngc`, and the others come in any order, before the return type. `fahr.config` can
restrict a project, or the files listed, to one order or a few.

The statement's form is open. This one follows `cbit`, `recursion` and `default`, with `gc` standing for `gc` or `ngc`:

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

**Open:**

| Question | Recommendation |
|---|---|
| **How a generic is compiled** | One copy per type, so no pointer hides in a type the compiler cannot see, which pointer maps need |
| **Several bounds** on one type, and bounds that take types | `T : Shape + Named` |
| **Proofs about a generic:** once for every type, or once per copy | Once where a trait bounds it and the trait has contracts, else once per copy |

### Names and returns

**Decided 2026-12-02.**

- **`ret` and `return` are the same keyword in two spellings,** and both are valid wherever either is, in `spec` functions and
  conditional returns too.
- **`!` binds tightly and the word `not` loosely:** `!a == b` is `(!a) == b`, and `not a == b` is `not (a == b)`. In microFahr both are loose.
- **`-` may continue a name,** as in microFahr: `my-value` is one name, and subtraction needs its spaces, `a - b`.
- **There is no `const`.** [Labels](https://github.com/PUtils/microFahr/blob/main/docs/reference/labels.md) name constants, and
  `const` is not reserved.

### Language

| What | Decided | Where |
|---|---|---|
| **Overflow per variable** | Part of the type: `clamp i16 x` stays at its limit, `modulo i16 x` wraps, `panic i16 x` gives `Undefined`, `assertive i16 x` stops with an error, `wassertive i16 x` warns and wraps. An expression follows the mode of where it is written, so `a + b` going into a `clamp` clamps. Only `panic` on a signed type reserves its lowest value and needs proof before use. In detail: [overflow modes](#overflow-modes) | [roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr) |
| **Loops must end** | A loop not proved to end is a compile error, unless marked `unbound`. A reachable `break` alone is not a reason; a counter moving towards a bound is. Some loops that end will be refused. In detail: [loops and contracts](#loops-and-contracts) | [roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr) |
| **`lang nano { ... }`** | Inline nanoFahr, as C's `asm volatile`. No optimiser moves or removes it. It declares its registers and the variables it reads and writes. What comes out counts as unproved. No C blocks | [roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr) |
| **`lang fahrgpu { ... }`** | The second `lang`, for FahrGPU. Proposed, not decided: the block declares named kernels that the program loads and dispatches through the `gpu` capability, the channel's meaning is sequential, and what comes out is unproved unless Fahr proves the kernel race-free. The kernel text and channel calls are sketched in graphics.md | [roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr), [graphics.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/graphics.md#writing-a-kernel) |
| **Hot reload per function** | A function descriptor marks a function that can be replaced while the program runs. A config file, now [`fahr.config`](#the-project-config), can enable it for whole files, or forbid it. New code is checked, then runs as bytecode in the function's slot, in the sandbox. Proving it is required, later. Not a JIT. The descriptor's name is open | [roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr) |
| **File extensions** | `.fahr` for Fahr source, `.ifahr` for what a file imports, like a header. `.mfahr` is microFahr's, `.nfahr` nanoFahr's. microFahr does not use `.fahr` | [roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr) |
| **Integer widths** | Stated in the type, `i32`, `i64`. No `int` or `long`. The machine word is 64 bits on every target. The widths themselves are under [number widths](#number-widths) | [fahr-memory.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/fahr-memory.md#globals) |

### Memory

From [fahr-memory.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/fahr-memory.md). Its status is "proposed": these are
the decisions it records, to be tested against a prototype. Its syntax is illustrative, and open.

| What | Recorded as decided |
|---|---|
| **`gc` or `ngc` on every function** | An unmarked function is a compile error |
| **Two separate questions** | Who frees (`gc` or `ngc`) and who times defragmentation (the programmer or the runtime). All four combinations allowed |
| **Config only restricts** | A file or project can be `ngc` only or `gc` only. It never changes what code means. The file is now [`fahr.config`](#the-project-config) |
| **Nodes** | Runtime, stack, `gc` and `ngc` share the memory the `.nfb` declares, fixed at load |
| **One `global { }` per project** | In any file, run first, top to bottom, each global stating where it lives |
| **Crossing changes authority, not the address** | A value passed between `gc` and `ngc` stays where it is. `slreturn` places a value on the border |
| **Dead pointers give `Undefined`** | A generation in the allocation's header and in the pointer's top bits |
| **Pointer maps, not handles** | So casts between pointers and integers are forbidden, unions holding pointers too, and addresses are not visible |
| **`defrag()`** | The programmer's call, compaction per chunk. Or the runtime decides, from the fragmentation metric, never a clock |
| **Values by default** | A struct in a struct or an array sits inline |

### From microFahr

Decided in [microFahr's design](https://github.com/PUtils/microFahr/blob/main/docs/design.md) and
[reference](https://github.com/PUtils/microFahr/blob/main/docs/reference/README.md), and carried into Fahr because Fahr extends it.
Where Fahr changes one of them is open.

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

### Proofs in the program: in use, not decided

The prover's syntax is built in nanoFahr's prover and used by
[`mfc --proofs`](https://github.com/PUtils/microFahr/blob/pr1nted/prover-in-mfc/docs/prover.md), but
[prover.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/prover.md) says nothing in it is decided, and its surface syntax
waits on Fahr's. `requires`, `ensures`, `invariant` and `decreases` are now [part of Fahr's grammar](#loops-and-contracts). The
rest is what exists, to be kept or changed when Fahr's syntax is designed:

| Written as | Meaning |
|---|---|
| `spec T name(...) { ... }` | A definition: a pure, total function, which runs |
| `theorem name(params) requires ... ensures ... { ... }` | A claim: the signature is the statement, the body the proof |
| `requires`, `ensures` on a function | Its contract |
| `invariant`, `decreases` on a loop | What stays true, and what gets smaller |
| `have fact by reason;` | One proof step |
| `example { assert ...; }` | A checked example |

Braces, `;`, types before names, and no `end`, `qed` or `proof` keyword. HOL4's kernel checks every theorem.

## Open decisions, in order

**None of these is decided.** Each says what it blocks, the options, and a recommendation where there is a clear one. The
order is the order they block each other.

### 1. What Fahr adds to microFahr

**Blocks:** the grammar, and the HOL definition past the slice. These are the things microFahr left out because it is minimal.
Each needs a design: its syntax and its meaning.

| Addition | What is known | Open |
|---|---|---|
| **`switch`** | Decided: [switch](#sum-types-match-and-switch), with `case` in two forms, commas, ranges, `fallthrough;`, `default:` or `else`, `break switch;`, NaN and `-0.0` as cases, `str`, and as a value | Whether `fallthrough` is allowed in the last case, and whether it works in the `=>` form |
| **`match`** | Decided: [match](#sum-types-match-and-switch), every case named, no fall-through, a value, nested patterns and guards, and no mixing of block and value arms | |
| **`enum`** | Decided: [enum](#sum-types-match-and-switch), with payloads, or plain; `.value`; the tag; numbers given back by `as`, or `Undefined`; names short where the type is known | Which places have no expected type, and so need the full name, `Shape.circle`; whether a case with no number under `as` should be a compile error instead, since an unsigned type has no `Undefined` and the compiler knows the case; how pointer maps read the tag; the layout of `option<T *>`, and whether a pointer's `none` can use a spare value so it stays one word |
| **`result` and `option`** | Decided: [results](#sum-types-match-and-switch), and [errors](#errors): `?`, the call's fallback, and `?` on an `option` in a `result` function | |
| **`try`, `catch` and `throw`** | Decided: [errors](#errors), with `throws(...)` in the signature, no uncaught throws, both outcomes in proofs, and `ngc` freeing what it owns on the way out | What `throw` can throw; the `throws(...)` form for several types; how `catch` picks between several error types, and whether there can be several `catch` blocks; what "owned" means precisely under `ngc` while unwinding |
| **`many`** | Decided: [any number of arguments](#any-number-of-arguments), an array with its length, of one type or of any | How a `many` of any types is written, such as `many any xs`, and how the function matches each argument's type, perhaps a match on the type, which needs its own syntax; what the run-time type tag is, and how pointer maps see it; how a `many` parameter sits with `read` and `edit`, and whether an existing array can be passed into it |
| **Bit operations** | Decided: [bit operations](#bit-operations) | How they meet the overflow modes and `Undefined` on signed types; shifts and rotates by the width or more; `^` to confirm |
| **Reading a file under `cbit`** | Decided: `cbit` in [the project config](#the-project-config) | How a reader of a file knows which meanings are in force, since the file does not say. fahr-memory.md's rule that a config never changes what code means was about memory, and `cbit` does change it |
| **Precedence, what is left** | Decided: [precedence](#bit-operations), and [`!` and `not`](#names-and-returns). The rest of the core's is in [the grammar](grammar.md#settled-by-writing-this-down) | Where `with` and the postfix `?` sit |
| **`with` and the bit index** | Decided for `x#n` and `x##n`: [the bit index](#bit-operations) | Whether `x with ##n = v` exists, and whether `with` takes a `bool`, a bit as `0` or `1`, or both, as the examples use `x#3 = true` and `x with #3 = 1` |
| **The call's fallback** | Decided: `foo(){i64 -1}`, on `Undefined`, `err` and `none` | How it is written with arguments, as in `foo(a, b){i64 -1}`; whether the type is needed; whether `is Undefined`, `else` and `skip` also count as handling it; whether the warning can be an error |
| **The config's other statements** | Decided: `fahr.config` says which of `gc` and `ngc` are allowed, and which libraries, in [`libs { }`](#packages) | Their statement syntax. How hot reload, which [the roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr) says a config file can enable per file or forbid, is written there. Whether fahr-memory.md's per-file restriction to `ngc` or `gc` only is in `fahr.config` too |
| **The overflow modes, what is left** | Decided: [overflow modes](#overflow-modes), always written, and the destination decides; a mode can be changed for a scope with [`over`](#changing-a-mode-over) | On range types, type arguments, and places with no declared destination |
| **Recursion, what is left** | Decided: [recursion](#recursion), off by default, enabled in `fahr.config`, bounded or `unbound`, with a known largest depth | Functions that call each other; several statements in one config |
| **Overflow modes on wide integers** | [Number widths](#number-widths) and the five modes are decided | What each mode means for `i128`, `i256`, `u128` and `u256`, which are several words: where `panic`'s `Undefined` lives, and what `clamp` and `assertive` cost |
| **Conversions between widths** | No implicit conversions, from microFahr; `as` is written | Decided: [a cast's mode](#overflow-modes) is optional. What `as` does between every pair of the new widths, integer and float |
| **Literals for the new types** | microFahr's [literals](https://github.com/PUtils/microFahr/blob/main/docs/reference/literals.md) cover its own types | How a 256-bit integer, an `f16` or an `f8p` constant is written, and what a literal that does not fit does |
| **`f8p` overflow** | `f8p` has no infinity | What a result past ±448 gives, saturate, NaN or something else, and how that meets the overflow modes, which so far are integer modes |
| **Methods and traits: use as a type** | Decided: [methods and traits](#methods-and-traits), with `impl`, `trait` and `self` | How a trait is used as a type or a bound, if at all |
| **`list<T>`: its names** | Decided: a built-in linked list | Its literal, as in `[3, 1, 2]`; its method names, such as `push`; and how it is allocated under `gc` and `ngc` |
| **`for (T x in xs)`** | Decided for a `str`'s code points; the shape shown for a list | Its form for lists, arrays and maps, how it reads beside microFahr's `in`, which tests a range, as in `if (i in 0..W)`, and how it meets the rule that loops must end |
| **Named loops** | Decided: [named loops](#named-loops), `outer: for (...)` with `break outer;` and `continue outer;` | Whether `break` can carry a value out of a loop; whether a loop's name may be the same as a variable's or an enclosing loop's; whether `while` and `for (x in xs)` loops take names the same way; how `name:` reads beside microFahr's `@NAME` labels and `?:`; how a named `break` meets the rule that loops must end |
| **`goto`** | Decided: [`goto`](#goto), forward and backward in one function, `name:` and `goto name;`, leaving scopes as `break` does | Where `decreases` or `unbound` is written on a backward `goto`, on the `goto` or on the label; whether `goto` can enter or leave a switch case or a match arm; whether a label may be a loop's name, so that `goto outer;` reaches the loop's head, which the rule against sharing a loop's name would forbid; how it meets `try`, `catch` and `throws`; how it meets the theorem about threads and channels |
| **`map<K,V>`** | Decided: built in, insertion order, keyed SipHash-1-3 | Its methods |
| **The map seed** | Decided: from `entropy` at start by default, or stated in `fahr.config` | The statement for a stated seed. The fuel a run uses can differ between runs, since collisions differ: whether that matters for the sandbox's determinism, and whether there should be a fixed-seed mode for tests |
| **`hash` algorithms** | Decided: `hash(x)` is unkeyed and fixed for good, and an algorithm can be named, as in `hash("ada", xxh3)` | Which algorithm `hash(x)` uses when none is named, which it must keep for good; and which others are offered |
| **`'a'` and C strings** | Decided: `'a'` is a `u8`, and a C string is an array of `i8` | Whether `'a'` stored in a C string needs `as`, since the two types differ |
| **`decode` and `encode`** | Decided: [strings](#strings) | Whether the fallback is required on `decode`, and what `encode` does with a character the encoding cannot hold |
| **String methods** | Decided: [strings](#strings), JavaScript's methods in camelCase, `+` for two `str`, templates, positions in code points, and an arena per scope under `ngc` | The final list of methods, apart from the confirmed ones |
| **Strings' arenas under `ngc`** | Decided: [strings](#strings), freed at the block's end, with `keep()` to copy out | Whether returning a string from an `ngc` function is an implicit `keep`, or must be written; which arena `keep` copies into; how an arena meets unwinding, and loops, where a long loop would grow one arena |
| **`replaceIndex[n]`** | Decided: the `n`th match, written with brackets, `n` positive only | Whether `n` counts from 0 or 1, since it is positive only; what an `n` past the last match does |
| **Patterns** | Decided: [patterns](#strings), built from named pieces and `+`, checked at compile time, linear time | The full set of pieces, such as `digits`, `letter`, `some` and `spaces`, and how a pattern captures parts |
| **camelCase beyond the library** | Decided for the standard library | Whether language keywords and user code follow it too. microFahr's host calls `window_open`, `poll_event` and `audio_play` are written with underscores |
| **Files** | Decided: [files](#files-networking-and-access), helpers, a `file` handle, and `open` with mode words or C's mode strings | Whether a mode string is checked at compile time; the full set of mode words |
| **The HTTP server** | Decided: [one handler](#files-networking-and-access), as in Go's `net/http` | The `request` and `response` types in full; routing, as a library on top; TLS for the server |
| **`access { }`** | Decided: [access](#files-networking-and-access), stated in `fahr.config` or left to the host | Its full syntax |
| **Sort's default method** | Decided: `sort(xs)` lets the compiler pick | Which method it picks, and whether that is fixed or depends on the type and size |
| **Sort's functions combined** | Decided: `sort`, `sorted`, `sortStable`, `sortBy`, `sortDesc` | How they combine, such as stable with by, or desc with by: more names, such as `sortedStableBy`, or another way |
| **Sort's stable versions** | Decided: the stable version, or an error where none exists | Which methods, if any, have none. `bubble`, `insert`, `merge`, `count` and `radix` are stable as usually written, `bucket` is when its buckets are, and `quick` and `select` have stable versions that cost more |
| **Sort under `ngc`** | Decided: no hidden collected allocation | Where `merge`'s, `radix`'s, `count`'s and a stable sort's scratch memory comes from; what size the copy `a` must be in `i64 a[n] = sorted(...)`; and how a `list<T>` sorts in place |

### 2. Memory

**Blocks:** the HOL definition of values and pointers, the runtime, and threads. From
[fahr-memory.md's open questions](https://github.com/PUtils/nanoFahr/blob/main/docs/design/fahr-memory.md#open-questions).

**2a. A handed-over value that points to other values.** When `gc` hands a tree to `ngc`, do its children go too? The biggest open
question.

| Option | Cost |
|---|---|
| Transfer the whole graph, walking it | Time grows with the graph. Every pointer in it moves authority |
| Only flat values cross without a copy; others are copied | Simple. A large tree costs a copy |
| A graph crosses as its arena: hand over the block that holds it | One authority change. Needs arenas, and a rule that pointers inside stay inside |

**Recommendation:** flat values and arenas cross without a copy, everything else is copied. Handing over an arena is
the same mechanism as handing a block between instances in
[threads level 3](https://github.com/PUtils/nanoFahr/blob/main/docs/design/simd-and-threads.md#levels-2-and-3), so one design serves
both.

**2b. Other references to a claimed value** give `Undefined`, maybe far from the transfer. How much the compiler warns. The compiler
already tracks what it proves, so it can at least warn where a claim ends a proof.

**2c. A borrow that outlives its call.** **Recommendation:** none can. Borrows stay second-class, as in microFahr: they
cannot be stored, returned or captured. A value to keep is a pointer.

**2d. Generation wrap.** **Recommendation:** microFahr's answer, retire a slot whose generation reaches the top. It
wastes address space, not correctness.

**2e. Does "`ngc` only" cover libraries?** fahr-memory.md recommends yes, and so does this page.

**2f. Tight loops.** How often a pointer is proved live. Measured, not decided: see fahr-memory.md's "What to measure first".

**2g. Threads.** See 3.

**2h. Pointer syntax.** Open. The options so far: microFahr's `T *` and `&`, with `ptr` and `adr` as words for them;
fahr-memory.md's illustrative `ptr<Point> q = pointer_to(p)`, so that nobody writes a pointer by accident; or something else.

**Also open, smaller:** where arenas and borrows live among the nodes; arena syntax; whether a global's initial value may call a
function (microFahr allows constants only, which is the simple start); pinning; K&R parameters.

### 3. Threads

**Blocks:** whether memory has to be designed for them now. The proposal is
[simd-and-threads.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/simd-and-threads.md#threads).

**Decided:** [threads and async](#threads-and-async). Each thread is its own nanoFahr instance, with a proved interface around
them, and what both sides need fast stays in the channel between them. The theorem rules out races, with one writer at a time, and
deadlocks, with channel protocols; channels state their capacity. That model sits between two of the levels the proposal
lays out:

| Level | What | Where Fahr stands |
|---|---|---|
| 1 | Each thread an instance, with messages; `recv` blocks | Kept: `spawn`, `chan`, a blocking `recv`. Deterministic by Kahn's rule, and a collection stops only one instance |
| 3 | Hand blocks between instances | The channel's shared region is a step towards it |
| 4 | Shared memory, with fork and join and locks ordered by fuel | Not chosen: a new semantics, and atomics outside CompCert's |

**Open:**

| Question | Notes |
|---|---|
| **Shared blocks, what is left** | Decided: [handed over, or read-only](#threads-and-async). When a shared block is freed, under `ngc` and between threads |
| **Handles across `gc` and `ngc`** | How a `thread` handle and a `chan` cross between the two |
| **`join`'s code** | Decided: [a `result`](#threads-and-async). What the code 1 means, if anything |
| **`spawn` with a block** | Not now, as [closures](#4-types-beyond-microfahr) are not designed |
| **Async descriptors** | Decided: [any order](#the-words-in-front-of-a-function). Whether `throws(...)` is one of those words or comes after the parameters; how `async` meets the rule that loops must end |
| **Futures** | What runs them inside a thread; what happens to a future that is never awaited; with `await all`, which throw wins |

### 4. Types beyond microFahr

**Blocks:** the HOL definition past the slice, the standard library, and ENOUGH!. **Apart from number types, generics, methods, strings, lists, maps and error handling, none of these is decided.** The options are
what has come up so far; others may be chosen.

| Feature | Options | Recommendation |
|---|---|---|
| **Structs** | microFahr's, inline, as values; with struct literals; with more | Keep microFahr's, which Fahr extends anyway |
| **Methods** | Decided: [methods and traits](#methods-and-traits), minimal and optional | |
| **Generics** | Decided: [generics](#generics), after the name, worked out or written, with optional bounds, and types only | |
| **Error handling** | Decided: [errors](#errors), `result<T, E>` and `option<T>` with `match`, `?` and the call's fallback, and exceptions too, with `try`, `catch` and `throw`. `Undefined` stays for arithmetic | |
| **Strings** | Decided: [strings](#strings), `str` in UTF-8, other encodings at the edges, and C strings as arrays of `i8` | |
| **Lists and maps** | Decided: [lists and maps](#lists-and-maps), built in | |
| **Number types** | Decided: [number widths](#number-widths), `i8` to `i256`, `u8` to `u256`, `f8p`, `f8r` and `f16` to `f256`; and [infinite numbers](#infinite-numbers-infi-and-inff), `infi`, `inff`, `i4` and `u4` | |
| **Unions** | Decided: [none](#sizes-bit-casts-and-no-unions); `enum` for variants and `as bits` for raw bits | |
| **Function values** | None; function pointers; closures | Function pointers first. Closures wait on memory, since they capture |

### 5. Modules and `.ifahr`

**Blocks:** libraries, separate compilation, and hot reload's "re-check only what changed".

Decided: [modules and host calls](#modules-and-host-calls), with `import`, qualified names, a hand-written `.ifahr` that decides
what is public and may cover several files, and custom host calls, native or sandboxed; and [packages](#packages), with
`libs { }` in `fahr.config` and a lock file. What is left:

| Question | Notes |
|---|---|
| **A time limit on native code** | How it is enforced on native code that does not return |
| **The fixed encoding of copied values** | Its format, and how it meets `io_cap` |
| **`throws` on a host call** | Whether it is allowed |
| **Import cycles** | How they are handled |
| **A label from another module** | microFahr writes a label as `@NAME` where it is defined and uses it as bare `NAME`, while the example writes `geometry.@MAX_SIDES` and `@MAX_SIDES` where it is used |
| **Version strings** | Exact only, or ranges, such as `^1.2` |
| **Two versions of a shared library** | What happens when two libraries need different versions of one they share, given that a library cannot be imported twice |
| **`build` libraries** | One is not reproducible: whether the lock file or the trust report notes it |
| **Cache and vendoring** | Their statements |
| **The lock file** | Its name and format |
| **Package commands** | Part of `frc`, or a tool of their own |
| **Package names and sources** | How a package is named, and how folder and git sources are written in `libs { }` |

### 6. The compiler

**Blocks:** when programs run, and what can be claimed about them.

| Option | For | Against |
|---|---|---|
| Unproved C first, built with CompCert, grown from `mfc` or new | Fast to start. microFahr shows it works, and is safe, since a bug cannot escape | Two implementations of the meaning until the proof |
| In HOL4 and built with CakeML from the start | One implementation, and "equivalent to" from day one | Slow. Every language change redoes proofs, while the language is still moving |

Either way the meaning is in HOL from the start, by [the rule](#the-rule). **Recommendation:** unproved C first, grown
from `mfc` since Fahr extends microFahr, and tested against an interpreter derived from the HOL definition, as `interp` in
`sliceRules` and nanoFahr's `hol/ref` oracle are. Then microFahr's proof plan, steps 4 to 7, for Fahr.

### 7. The prover's place in the language

**Blocks:** the loop rule, since a loop's reason to end is a proof, and the grammar.

| Question | Options | Recommendation |
|---|---|---|
| What a contract can say | Decided: contracts are [part of the grammar](#loops-and-contracts). The expressions allowed in one, and the name of a function's result | |
| Does building need HOL4? | Always; only when a proof changed, with a stored certificate; never, proofs as a separate step | Only when a proof changed. Otherwise a programmer without HOL4 cannot build a program whose loops need the prover |
| Do proved facts drop checks? | No; yes, as prover.md's `count` drops its `Undefined` check | Yes, and the build says which checks were dropped on what |

## Small syntax questions

All are open, and must be answered before the grammar is written down. None blocks the others.

| Question | Why it comes up |
|---|---|
| `&` taking an address | `&` is logical and, as decided under [bit operations](#bit-operations), and microFahr also uses it to take a global's address. Whether both stay depends on pointer syntax, [2h](#2-memory) |
| Hot reload's descriptor | Its name is not chosen |
| The compiler's name | Not chosen |

## Order

1. **Fahr extends microFahr.** Decided 2026-11-22.
2. **Design the core.** Decided 2026-12-02: [overflow modes](#overflow-modes), [loops and contracts](#loops-and-contracts),
   [recursion](#recursion), and [names and returns](#names-and-returns). What those sections leave open, and what follows from
   the number widths, bit operations and sum types, is settled as the grammar is written.
3. **Write down the grammar of the core.** Done, first version: [the grammar](grammar.md), checked against its examples and against Life, the fire,
   `sum_to` and `count_low` written in Fahr.
4. **Define that core in HOL4,** begun in [hol](../hol) with integers and their modes, expressions, statements, calls, structs, globals and host calls. It starts
   from `slice`, with an interpreter for tests, and the reference pages as statements about
   it. microFahr's proof plan step 3, for Fahr.
5. **Memory:** decide 2a and pointer syntax, then the measurements fahr-memory.md lists first are made, with `mfc`
   programs as the workload.
6. **Decide the compiler (6) and the prover's place (7),** then the first compiler is built on the core, and Life and the
   fire compile as Fahr.
