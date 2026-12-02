<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Fahr reference: the map</h1>

**Status: a map, 2026-11-22. No page is written yet.** It lists the pages Fahr's reference will have, and where each stands. Fahr
[extends microFahr](../design.md#fahr-extends-microfahr), so most pages start as microFahr's. For what is decided and what is open,
see [the design](../design.md). The core's rules are in [the grammar](../grammar.md).

| Status | Meaning | Entries |
|---|---|---|
| **From microFahr** | The page carries over unchanged, and links to microFahr's | 49 |
| **Changed, decided** | A microFahr page that changes, by a decision already made | 34 |
| **Changed, open** | A microFahr page that may change, by a decision still open | 3 |
| **New, decided** | Not in microFahr, and decided. Needs its page | 110 |
| **New, open** | Not in microFahr. Its syntax and meaning are open, and its page waits for them | 26 |
| | Total | 222, of which 86 are microFahr's pages |

**How the pages will be written.** One page per keyword, type, operator and host call, in the style of cppreference: a synopsis, a
description, an example and notes, as [microFahr's reference](https://github.com/PUtils/microFahr/blob/main/docs/reference/README.md)
is. Every example is checked by a test, as microFahr's `tests/check_reference.py` checks its own: an example compiles and does what
the page says, and an example marked as refused is refused. Each page states a fact about Fahr's definition in HOL4, by
[the rule](../design.md#the-rule). A page from microFahr is linked until Fahr has a compiler to check it against, then copied here.
A new page is written once its feature is designed.

## Types

| Entry | Status | In Fahr |
|---|---|---|
| [`i8`](https://github.com/PUtils/microFahr/blob/main/docs/reference/i8.md) | Changed, decided | Its [overflow mode](../design.md#overflow-modes) is always written. microFahr's plain type is `panic` |
| [`i16`](https://github.com/PUtils/microFahr/blob/main/docs/reference/i16.md) | Changed, decided | Its [overflow mode](../design.md#overflow-modes) is always written. microFahr's plain type is `panic` |
| [`i32`](https://github.com/PUtils/microFahr/blob/main/docs/reference/i32.md) | Changed, decided | Its [overflow mode](../design.md#overflow-modes) is always written. microFahr's plain type is `panic` |
| [`i64`](https://github.com/PUtils/microFahr/blob/main/docs/reference/i64.md) | Changed, decided | Its [overflow mode](../design.md#overflow-modes) is always written. microFahr's plain type is `panic` |
| [`u8`](https://github.com/PUtils/microFahr/blob/main/docs/reference/u8.md) | Changed, decided | Its [overflow mode](../design.md#overflow-modes) is always written. microFahr's plain type is `panic` |
| [`u16`](https://github.com/PUtils/microFahr/blob/main/docs/reference/u16.md) | Changed, decided | Its [overflow mode](../design.md#overflow-modes) is always written. microFahr's plain type is `panic` |
| [`u32`](https://github.com/PUtils/microFahr/blob/main/docs/reference/u32.md) | Changed, decided | Its [overflow mode](../design.md#overflow-modes) is always written. microFahr's plain type is `panic` |
| [`u64`](https://github.com/PUtils/microFahr/blob/main/docs/reference/u64.md) | Changed, decided | Its [overflow mode](../design.md#overflow-modes) is always written. microFahr's plain type is `panic` |
| [`f64`](https://github.com/PUtils/microFahr/blob/main/docs/reference/f64.md) | From microFahr |  |
| [`bool`](https://github.com/PUtils/microFahr/blob/main/docs/reference/bool.md) | From microFahr |  |
| [`void`](https://github.com/PUtils/microFahr/blob/main/docs/reference/void.md) | From microFahr |  |
| [Arrays](https://github.com/PUtils/microFahr/blob/main/docs/reference/arrays.md) | From microFahr |  |
| [`struct`](https://github.com/PUtils/microFahr/blob/main/docs/reference/struct.md) | From microFahr | Struct literals and methods are [open](../design.md#4-types-beyond-microfahr) |
| [Pointers: `*`, `&`, `ptr`, `adr`](https://github.com/PUtils/microFahr/blob/main/docs/reference/ptr.md) | Changed, decided | Both `T *` with `&` and `ptr<T>` with `pointer_to`: [memory](../design.md#memory) |
| [Range types, `T in from..to`](https://github.com/PUtils/microFahr/blob/main/docs/reference/range.md) | Changed, decided | An [overflow mode](../design.md#overflow-modes) is optional: without one every write is proved in range, with one it handles a value outside, at the range's ends |
| `i128` | New, decided | Signed 128-bit integer, several words. Needs its page: [number widths](../design.md#number-widths) |
| `i256` | New, decided | Signed 256-bit integer, several words. Needs its page: [number widths](../design.md#number-widths) |
| `u128` | New, decided | Unsigned 128-bit integer, several words. Needs its page: [number widths](../design.md#number-widths) |
| `u256` | New, decided | Unsigned 256-bit integer, several words. Needs its page: [number widths](../design.md#number-widths) |
| `f8p` | New, decided | 8-bit float, OCP E4M3: range ±448, no infinity, NaN only. Needs its page: [number widths](../design.md#number-widths) |
| `f8r` | New, decided | 8-bit float, OCP E5M2: range ±57344, ±infinity and NaN. Needs its page: [number widths](../design.md#number-widths) |
| `f16` | New, decided | IEEE 754 binary16, computed in `f64` and rounded once. Needs its page: [number widths](../design.md#number-widths) |
| `f32` | New, decided | IEEE 754 binary32, computed in `f64` and rounded once, as nanoFahr does. Needs its page: [number widths](../design.md#number-widths) |
| `f128` | New, decided | IEEE 754 binary128, several words. Needs its page: [number widths](../design.md#number-widths) |
| `f256` | New, decided | IEEE 754 binary256, several words. Needs its page: [number widths](../design.md#number-widths) |
| `infi` | New, decided | An integer that grows as needed, in base 10^18 digits, freed at the end of its scope; no overflow modes. Needs its page: [infinite numbers](../design.md#infinite-numbers-infi-and-inff) |
| `inff`, `inffN` | New, decided | A decimal number that grows as needed; `inff100` keeps 100 digits after the dot, plain `inff` is unlimited and a result that never ends is `Undefined`. Needs its page: [infinite numbers](../design.md#infinite-numbers-infi-and-inff) |
| `i4`, `u4` | New, decided | 4-bit integers with the overflow modes, packed two to a byte in arrays. Needs its page: [infinite numbers](../design.md#infinite-numbers-infi-and-inff) |
| `bitSize`, `byteSize`, `byteBits` | New, decided | The bits and bytes a type or value takes in memory, padding included, and the bits in a byte, 8 everywhere. On `infi` and `inff`, the handle and the digits allocated now. Needs its page: [sizes](../design.md#sizes-bit-casts-and-no-unions) |
| `as bits` | New, decided | A bit cast between plain-bits types of the same `bitSize`. Needs its page: [sizes](../design.md#sizes-bit-casts-and-no-unions) |
| `union` | Not in Fahr, decided | `enum` with payloads instead. [Sizes and no unions](../design.md#sizes-bit-casts-and-no-unions) |
| `main` and `entry` | New, decided | The program starts at `main` in `main.fahr`, or where `entry("file", name);` in `fahr.config` says. Any signature: the parameters are the arguments, by name or position; the return type picks the exit code. Needs its page: [the entry point](../design.md#the-entry-point) |
| `enum` | New, decided | A sum type: cases with payloads, `circle(f64 r)`, or plain, `enum Color { red, green, blue }`. The smallest tag that fits, or one stated, `enum Http : u16`; a plain case can have a number, given back by `as`, and one without gives `Undefined`. Case names are `Shape.circle`, short where the type is known. Needs its page: [sum types](../design.md#sum-types-match-and-switch) |
| `result` | New, decided | `result<T, E>`, a standard enum with cases `ok` and `err`, each with `.value`. Needs its page: [sum types](../design.md#sum-types-match-and-switch) |
| `option` | New, decided | `option<T>`, a standard enum with cases `some` and `none`, also for a pointer that may be absent. Needs its page: [sum types](../design.md#sum-types-match-and-switch) |
| `str` | New, decided | A built-in string type, always UTF-8 inside. `s.len` is its length in bytes. Needs its page: [strings](../design.md#strings) |
| C strings | New, decided | An array of `i8` ending in 0, written `c"hello"`. Needs its page: [strings](../design.md#strings) |
| `list<T>` | New, decided | A built-in linked list, which `sort` and loops take as they take arrays. Its literal and method names are open. Needs its page: [lists and maps](../design.md#lists-and-maps) |
| `map<K,V>` | New, decided | A built-in hash map, keyed SipHash-1-3, iterating in insertion order. Its methods are open. Needs its page: [lists and maps](../design.md#lists-and-maps) |
| Function pointers | New, open | Calling a function chosen at runtime. [Types](../design.md#4-types-beyond-microfahr) |
| Generics | New, decided | `struct Pair<A, B>`, `T max<T>(T a, T b)`: types after the name, worked out at a call or written, with an optional trait as a bound. No numbers. Needs its page: [generics](../design.md#generics) |
| Methods and traits | New, decided | Methods on structs, and traits a struct implements. Minimal and optional: no classes, no inheritance, and nothing requires them. Needs its page: [methods and traits](../design.md#methods-and-traits) |
| `impl`, `trait`, `self` | New, decided | The keywords of methods and traits. Needs its page: [methods and traits](../design.md#methods-and-traits) |

## Overflow modes

| Entry | Status | In Fahr |
|---|---|---|
| [`modulo`](https://github.com/PUtils/microFahr/blob/main/docs/reference/modulo.md) | Changed, decided | One of five [overflow modes](../design.md#language), on any integer type. The destination's mode decides, and microFahr's rule that one `modulo` operand wraps is gone: [overflow modes](../design.md#overflow-modes) |
| `clamp` | New, open | Stays at its limit. Decided as a mode, not designed: [Language](../design.md#language) |
| `panic` | New, open | Gives `Undefined`, which needs proof before use. Decided as a mode, not designed: [Language](../design.md#language) |
| `assertive` | New, open | Stops with an error. Decided as a mode, not designed: [Language](../design.md#language) |
| `wassertive` | New, open | Warns and wraps. Decided as a mode, not designed: [Language](../design.md#language) |
| `over` | New, decided | A keyword: `over(x, modulo);` changes a variable's or field's mode to the end of its scope, for the code written there only. How it meets mixed modes is open. Needs its page: [over](../design.md#changing-a-mode-over) |

## Keywords and statements

| Entry | Status | In Fahr |
|---|---|---|
| [`host`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host.md) | Changed, decided | Declared in an `.ifahr` and imported like any module. A custom call has a dotted name, `= "acme.db.query"`, native or sandboxed; built-in ones keep their numbers. Only copied values cross. Needs its page: [host calls](../design.md#modules-and-host-calls) |
| [`global`](https://github.com/PUtils/microFahr/blob/main/docs/reference/global.md) | Changed, decided | Each global states where it lives, `gc` or `ngc`, as decided in [Memory](../design.md#memory). An initial value is a constant, as in microFahr. Its own name is restricted while it is [lent](../design.md#a-lent-global) |
| [Labels, `@`](https://github.com/PUtils/microFahr/blob/main/docs/reference/labels.md) | Changed, decided | Local to its file unless its `.ifahr` declares it, then used qualified or brought in by name: [modules](../design.md#modules-and-host-calls). How it is written where used is open |
| [`if`, `else`](https://github.com/PUtils/microFahr/blob/main/docs/reference/if.md) | From microFahr |  |
| [`while`](https://github.com/PUtils/microFahr/blob/main/docs/reference/while.md) | Changed, decided | A loop not proved to end is a compile error, unless marked `unbound`: [Language](../design.md#language) |
| [`for`](https://github.com/PUtils/microFahr/blob/main/docs/reference/for.md) | Changed, decided | The same rule as `while`. A recognised C-style `for` is a reason the loop ends: [Language](../design.md#language) |
| [`ret`](https://github.com/PUtils/microFahr/blob/main/docs/reference/ret.md) | Changed, decided | `return` is a second spelling, valid wherever `ret` is: [names and returns](../design.md#names-and-returns) |
| `ret if` | New, decided | `ret if (c) a else b;` returns one of two values; chains with `else if` are allowed with a warning; with `unbound`, the `else` may be left out and the function returns `Undefined`. Needs its page: [conditional returns](../design.md#conditional-values-and-returns) |
| A call's fallback | New, decided | `foo(){i64 -1}`: the value a call gives if the function returns `Undefined`, `err` or `none`. With arguments, and whether the type is needed, are open. Needs its page: [conditional returns](../design.md#conditional-values-and-returns), [errors](../design.md#errors) |
| [`break`](https://github.com/PUtils/microFahr/blob/main/docs/reference/break.md) | Changed, decided | Also `break outer;`, leaving a [named loop](../design.md#named-loops). A reachable `break` alone does not prove a loop ends |
| [`continue`](https://github.com/PUtils/microFahr/blob/main/docs/reference/continue.md) | Changed, decided | Also `continue outer;`, going on with a [named loop](../design.md#named-loops) |
| `goto` | New, decided | `goto name;` to a label `name:`, forward or backward within one function. A backward `goto` is a loop and must end. Leaving a scope closes and frees as `break` does; jumping into a block is a compile error. Needs its page: [goto](../design.md#goto) |
| [`skip`](https://github.com/PUtils/microFahr/blob/main/docs/reference/skip.md) | From microFahr |  |
| [`read`](https://github.com/PUtils/microFahr/blob/main/docs/reference/read.md) | From microFahr | A borrow never outlives its call: [memory](../design.md#memory) |
| [`edit`](https://github.com/PUtils/microFahr/blob/main/docs/reference/edit.md) | From microFahr | As `read` |
| [`in`, `..`](https://github.com/PUtils/microFahr/blob/main/docs/reference/in.md) | From microFahr |  |
| [`is Undefined`](https://github.com/PUtils/microFahr/blob/main/docs/reference/is.md) | From microFahr |  |
| [`Undefined`](https://github.com/PUtils/microFahr/blob/main/docs/reference/undefined.md) | From microFahr |  |
| [`true`, `false`](https://github.com/PUtils/microFahr/blob/main/docs/reference/true-false.md) | From microFahr |  |
| [`gc`, `ngc`](https://github.com/PUtils/microFahr/blob/main/docs/reference/gc-ngc.md) | Changed, decided | Reserved in microFahr. Required on every function in Fahr, and an unmarked function is a compile error: [Memory](../design.md#memory) |
| [`const`](https://github.com/PUtils/microFahr/blob/main/docs/reference/const.md) | Changed, decided | Not in Fahr, and not reserved: [labels](../design.md#names-and-returns) name constants |
| `switch` | New, decided | Chooses by a value of any standard type that is not a structure, `str` and floats included, with NaN and `-0.0` as cases of their own. Cases as `case 0: { ... }` or `case 200 => ...`, a warning if mixed. A bare `break;` leaves the loop around it, `break switch;` only the switch. Also a value. Needs its page: [switch](../design.md#sum-types-match-and-switch) |
| `case` | New, decided | One or more values, `case 0, 2, 4:`, or a range, `case 10..19:`. Needs its page: [switch](../design.md#sum-types-match-and-switch) |
| `default`, `else` in a switch | New, decided | Optional, and either one: `else { ... }` stands for `default:`, and both in one switch is a compile error. Needs its page: [switch](../design.md#sum-types-match-and-switch) |
| `fallthrough` | New, decided | At the end of a case, runs on into the next case's body, as in Go. Not in a switch used as a value. Needs its page: [switch](../design.md#sum-types-match-and-switch) |
| `match` | New, decided | Takes an enum apart, `circle c => { ... }`, naming every case, with no catch-all and no fall-through. Gives a value, with no mixing of block and value arms; nested patterns, `some(circle c)`; guards, `circle c if (c.r > 10.0)`. Needs its page: [match](../design.md#sum-types-match-and-switch) |
| `?`, passing an error up | New, decided | Postfix: passes an `err` or a `none` up, or to the `catch` inside `try`. Only before `;`, `)`, `,`, `]` or `.`. Needs its page: [errors](../design.md#errors) |
| `try`, `catch` | New, decided | Inside `try`, a `?` goes to the matching `catch`, with the error as a typed value, as in Swift. Several `catch` blocks are open. Needs its page: [errors](../design.md#errors) |
| `throw` | New, decided | An error that unwinds through callers to the nearest `catch`. A throw nothing catches is a compile error; under `ngc`, what the left functions own is freed. What it can throw is open. Needs its page: [errors](../design.md#errors) |
| `throws` | New, decided | The descriptor beside `gc` or `ngc` on a function that throws, `ngc throws(str) i64 toInt(...)`. A call to one must be in `try` or in a function that `throws`. Its form for several types is open. Needs its page: [errors](../design.md#errors) |
| `many` | New, decided | Before the last parameter's type, for any number of arguments: `i64 sum(many i64 xs)`, an array with its length. Arguments of any types carry their type at run time; how that is written is open. Needs its page: [any number of arguments](../design.md#any-number-of-arguments) |
| `for (T x in xs)` | New, open | A loop over elements. Decided for a `str`'s code points, `for (u32 c in s)`; its form for lists, arrays and maps, and how it reads beside `in` as a range test, are [open](../design.md#1-what-fahr-adds-to-microfahr) |
| `unbound` | New, decided | Written in front of a loop or a recursive function meant to run forever, and of a `ret if` that leaves out its `else`. Needs its page: [loops](../design.md#loops-and-contracts), [recursion](../design.md#recursion) |
| `recursive` | New, decided | Marks a function that may call itself, where `fahr.config` asks for the mark. Needs its page: [recursion](../design.md#recursion) |
| `lang nano` | New, open | Inline nanoFahr, as C's `asm volatile`. Decided in outline: [Language](../design.md#language) |
| `lang fahrgpu` | New, open | Kernels for FahrGPU, loaded and dispatched by the program. Proposed: [Language](../design.md#language) |
| The hot-reload descriptor | New, open | Marks a function that can be replaced while the program runs. Decided in outline, name open: [Language](../design.md#language) |

## Operators

| Entry | Status | In Fahr |
|---|---|---|
| [`as`, and casts](https://github.com/PUtils/microFahr/blob/main/docs/reference/as.md) | Changed, decided | A value that does not fit follows the mode written in the cast, or else the mode of where the result goes: [overflow modes](../design.md#overflow-modes) |
| [`+` addition](https://github.com/PUtils/microFahr/blob/main/docs/reference/add.md) | Changed, decided | Follows the overflow mode of where it is written: [Language](../design.md#language) |
| [`-` subtraction](https://github.com/PUtils/microFahr/blob/main/docs/reference/subtract.md) | Changed, decided | Follows the overflow mode of where it is written: [Language](../design.md#language) |
| [`*` multiplication](https://github.com/PUtils/microFahr/blob/main/docs/reference/multiply.md) | Changed, decided | Follows the overflow mode of where it is written: [Language](../design.md#language) |
| [`/` division](https://github.com/PUtils/microFahr/blob/main/docs/reference/divide.md) | Changed, decided | Follows the overflow mode of where it is written: [Language](../design.md#language) |
| [`%` remainder](https://github.com/PUtils/microFahr/blob/main/docs/reference/remainder.md) | From microFahr |  |
| [`==` equal to](https://github.com/PUtils/microFahr/blob/main/docs/reference/equal.md) | From microFahr |  |
| [`!=` not equal to](https://github.com/PUtils/microFahr/blob/main/docs/reference/not-equal.md) | From microFahr |  |
| [`<` less than](https://github.com/PUtils/microFahr/blob/main/docs/reference/less.md) | From microFahr |  |
| [`<=` at most](https://github.com/PUtils/microFahr/blob/main/docs/reference/less-equal.md) | From microFahr |  |
| [`>` greater than](https://github.com/PUtils/microFahr/blob/main/docs/reference/greater.md) | From microFahr |  |
| [`>=` at least](https://github.com/PUtils/microFahr/blob/main/docs/reference/greater-equal.md) | From microFahr |  |
| [`=` assignment](https://github.com/PUtils/microFahr/blob/main/docs/reference/assign.md) | From microFahr |  |
| [`++`, `--`](https://github.com/PUtils/microFahr/blob/main/docs/reference/increment.md) | Changed, decided | As `+` and `-`: [Language](../design.md#language) |
| [`and`, `&`](https://github.com/PUtils/microFahr/blob/main/docs/reference/and.md) | Changed, decided | `&` stays logical, and an option can swap it with `&&`: [bit operations](../design.md#bit-operations). `&` in front of a value still takes its address: [memory](../design.md#memory) |
| [`or`, `\|`](https://github.com/PUtils/microFahr/blob/main/docs/reference/or.md) | Changed, decided | `\|` stays logical, and an option can swap it with `\|\|`: [bit operations](../design.md#bit-operations). How the option is given is open |
| [`not`, `!`](https://github.com/PUtils/microFahr/blob/main/docs/reference/not.md) | Changed, decided | `!` binds tightly and `not` loosely: [names and returns](../design.md#names-and-returns). Bitwise not is `~` |
| [`.` field and `.len`](https://github.com/PUtils/microFahr/blob/main/docs/reference/member.md) | From microFahr |  |
| [`[]` index](https://github.com/PUtils/microFahr/blob/main/docs/reference/index-operator.md) | From microFahr |  |
| [`()` call and grouping](https://github.com/PUtils/microFahr/blob/main/docs/reference/call.md) | Changed, decided | Recursion is refused unless `fahr.config` enables it, and is then bounded or `unbound`: [recursion](../design.md#recursion) |
| [`^`, `<<`, `>>`](https://github.com/PUtils/microFahr/blob/main/docs/reference/bitwise.md) | Changed, decided | Not in microFahr, which is minimal on purpose. In Fahr, `<<` and `>>` shift as in C, and `^` is xor as in C, to confirm: [bit operations](../design.md#bit-operations) |
| `&&`, `\|\|` | New, decided | Bitwise and and or, the reverse of C. Needs its page: [bit operations](../design.md#bit-operations) |
| `<<\|`, `\|>>` | New, decided | Rotate left and right. Needs its page: [bit operations](../design.md#bit-operations) |
| `~` | New, decided | Bitwise not, as in C, separate from `!`. Needs its page: [bit operations](../design.md#bit-operations) |
| `x#n` | New, decided | Bit `n` of `x`, as a `bool`, read and assigned. `n` past the width is a compile error, and a variable `n` must be proved in range. Needs its page: [bit operations](../design.md#bit-operations) |
| `x##n` | New, decided | Bit `n` of `x`, with `n` wrapped round the width, so it always compiles. Needs its page: [bit operations](../design.md#bit-operations) |
| `with` | New, decided | `x with #n = v`, a copy of `x` with one bit set. Needs its page: [bit operations](../design.md#bit-operations) |
| `?:` | New, decided | `c ? a : b`, as in C. Needs its page: [conditional values](../design.md#conditional-values-and-returns) |
| `=>` | New, decided | Only in `match` and `switch` arms. Not implication, as `=>` sits too close to `>=`. Needs its page: [match](../design.md#sum-types-match-and-switch) |
| `<=>` | New, decided | Not used. Equivalence is `iff` or `<==>`, as `<=>` sits too close to `<=`: [implication](../design.md#implication-and-equivalence) |
| `implies`, `==>` | New, decided | Implication, two spellings of the same operator. Where it sits in precedence is [open](../design.md#1-what-fahr-adds-to-microfahr). Needs its page: [implication](../design.md#implication-and-equivalence) |
| `iff`, `<==>` | New, decided | Equivalence, two spellings of the same operator. Needs its page: [implication](../design.md#implication-and-equivalence) |

## Built in

| Entry | Status | In Fahr |
|---|---|---|
| `hash` | New, decided | Hashes any value, unkeyed and fixed for good, so its value can be stored. An algorithm can be named, as in `hash("ada", xxh3)`. Which are offered is open. Needs its page: [lists and maps](../design.md#lists-and-maps) |
| `decode`, `encode` | New, decided | Bytes in another encoding to a `str`, with a call-site fallback for invalid bytes, and back. Needs its page: [strings](../design.md#strings) |
| Encodings | New, decided | Every encoding in the WHATWG Encoding Standard, named as identifiers: `utf8`, `utf16le`, `windows1252`, `shiftJis` and the rest. Needs its page: [strings](../design.md#strings) |
| `file` | New, decided | A typed file handle, from `open(path, read)` or `open(path, "a")`, mode words or C's mode strings, with `write`, `readLine` and `close`. It closes itself at the end of its scope. The full set of words is open. Needs its page: [files](../design.md#files-networking-and-access) |
| `readFile`, `writeFile` | New, decided | One-call helpers, giving a `result`, each with an async version such as `readFileAsync`. Needs its page: [files](../design.md#files-networking-and-access) |
| Sockets and HTTP | New, decided | TCP and UDP sockets, an HTTP client with TLS from the host at first, and an HTTP server with one handler, `http.serve(8080, handle)`, as in Go. Needs its page: [networking](../design.md#files-networking-and-access) |
| `pattern` | New, decided | A readable pattern instead of a regex, built from named pieces and `+`, checked at compile time, linear time: `pattern ip = num + "." + num ...`. Its pieces and captures are open. Needs its page: [strings](../design.md#strings) |
| `matches`, `findAll` | New, decided | Testing and finding a pattern in a `str`. Needs its page: [strings](../design.md#strings) |
| `parse` | New, decided | A keyword: `lazy parse(s) { template }` reads text by a template that looks like it, with captures `${i64 age}`. JSON and XML templates match by structure. What a mismatch gives is open. Needs its page: [parse blocks](../design.md#parse-blocks) |
| `strict`, `lazy` | New, decided | One of them, required in front of `parse`: whether whitespace counts. Needs its page: [parse blocks](../design.md#parse-blocks) |
| `repeat` in a parse block | New, decided | `repeat(n, sep) { ... }`, `-1` for no limit; captures inside become lists. Needs its page: [parse blocks](../design.md#parse-blocks) |
| `upper`, `lower`, `trim`, `padStart` | New, decided | Confirmed string methods, from JavaScript. Positions count code points. Needs its page: [strings](../design.md#strings) |
| `replace`, `replaceFirst`, `replaceLast` | New, decided | Every match, the first, the last. Needs its page: [strings](../design.md#strings) |
| `replaceIndex[n]` | New, decided | The `n`th match, written with brackets; `n` is positive only. Whether it counts from 0 or 1 is [open](../design.md#1-what-fahr-adds-to-microfahr). Needs its page: [strings](../design.md#strings) |
| `keep` | New, decided | Copies a string out of its scope's arena under `ngc`, so it outlives the block. Which arena it copies into is open. Needs its page: [strings](../design.md#strings) |
| Proposed string methods | New, open | `trimStart`, `trimEnd`, `padEnd`, `repeat`, `slice`, `at`, `split`, `join`, `indexOf`, `lastIndexOf`, `includes`, `startsWith`, `endsWith`, `toStr`. The final list is [open](../design.md#1-what-fahr-adds-to-microfahr) |
| `count()` on a `str` | New, decided | Its length in code points, beside `s.len` in bytes. Needs its page: [strings](../design.md#strings) |
| `sort` | New, decided | `sort(xs)` sorts an array or a `list<T>` in place, by a method the compiler picks or the one named. Needs its page: [sort](../design.md#sort) |
| `sorted` | New, decided | A sorted copy, leaving the input as it was. Needs its page: [sort](../design.md#sort) |
| `sortStable`, `sortedStable` | New, decided | The stable version, or a compile error that says why. Needs its page: [sort](../design.md#sort) |
| `sortBy`, `sortedBy` | New, decided | By a field or a comparison function. Needs its page: [sort](../design.md#sort) |
| `sortDesc` | New, decided | Descending. Needs its page: [sort](../design.md#sort) |
| Sort methods | New, decided | `bubble`, `quick`, `merge`, `select`, `insert`, `bucket`, `radix`, `count`, with the keys each takes. Needs its page: [sort](../design.md#sort) |
| [`alloc`](https://github.com/PUtils/microFahr/blob/main/docs/reference/alloc.md) | Changed, open | Which node an allocation goes in, `gc` or `ngc`, and how it is written, are [open](../design.md#2-memory) |
| [`free`](https://github.com/PUtils/microFahr/blob/main/docs/reference/free.md) | Changed, open | Only in `ngc` code. [Memory](../design.md#2-memory) |
| [`main`](https://github.com/PUtils/microFahr/blob/main/docs/reference/main.md) | Changed, decided | Like every function, it needs `gc` or `ngc`: [Memory](../design.md#memory) |

## Memory

| Entry | Status | In Fahr |
|---|---|---|
| `defrag()` | New, open | The programmer's call to compact memory, updating pointers. Recorded in [Memory](../design.md#memory); its form is open |
| The fragmentation metric | New, open | How scattered free memory is, per node, for a program to read. Recorded in fahr-memory.md; its form is open |
| `slreturn` | New, open | A return that places a value on the border between nodes. Recorded in [Memory](../design.md#memory); its form is open |
| Arenas | New, decided | `arena level;`, `alloc<T>(n, level)` and `level.reset()`. [Memory](../design.md#memory) |
| Index types | New, open | An index per array that carries a generation. [Memory](../design.md#2-memory) |
| Pinning | New, decided | `pin(p)` and `unpin(p)`. [Memory](../design.md#memory) |

## Proofs

| Entry | Status | In Fahr |
|---|---|---|
| `requires`, `ensures` | New, decided | A function's contract, part of the grammar. Needs its page: [loops and contracts](../design.md#loops-and-contracts) |
| `invariant`, `decreases` | New, decided | What a loop keeps, and what makes a loop or a recursive function end. Part of the grammar. Needs its page: [loops and contracts](../design.md#loops-and-contracts) |
| `spec` | New, open | A definition, a pure function that runs. [Proofs](../design.md#proofs-in-the-program-in-use-not-decided) |
| `theorem` | New, open | A claim and its proof. [Proofs](../design.md#proofs-in-the-program-in-use-not-decided) |
| `example` | New, open | A checked example. [Proofs](../design.md#proofs-in-the-program-in-use-not-decided) |
| `have`, `by` | New, open | One proof step and what it uses. [Proofs](../design.md#proofs-in-the-program-in-use-not-decided) |

## Project config

| Entry | Status | In Fahr |
|---|---|---|
| `fahr.config` | New, decided | Optional instructions for the compiler, at the project's root, listing only what differs from [the defaults](../default.md). Needs its page: [the project config](../design.md#the-project-config) |
| `recursion` | New, decided | The statement in `fahr.config` that enables recursion, for every function or those marked `recursive`, in the project or the files listed. Off by default. Needs its page: [recursion](../design.md#recursion) |
| `default` in `fahr.config` | New, decided | `default channel(1) all;` sets the capacity of `channel()`. Needs its page: [threads](../design.md#threads-and-async) |
| `express` | New, decided | The statement in `fahr.config` that says whether an overflow mode applies after each operation, the default, or once at the end. Needs its page: [overflow modes](../design.md#overflow-modes) |
| The order of a function's words | New, open | Any order, unless `fahr.config` restricts it, which is decided. The statement's form is [open](../design.md#the-words-in-front-of-a-function) |
| `access` | New, decided | The block in `fahr.config` stating the paths and addresses a project needs; the host then grants those or fewer. Its full syntax is open. Needs its page: [access](../design.md#files-networking-and-access) |
| `cbit` | New, decided | Swaps `&&`, `\|\|` with `&`, `\|`: `cbit all;`, `cbit file { ... }`, `cbit exclude file { ... }`. Needs its page: [the project config](../design.md#the-project-config) |
| Memory and library options | New, open | Whether the project allows `gc`, `ngc` or both, and which libraries. Libraries go in [`libs { }`](../design.md#packages); the memory statements are [open](../design.md#1-what-fahr-adds-to-microfahr) |
| `libs` | New, decided | The block in `fahr.config` that lists dependencies, from a folder or git first, with a lock file. Needs its page: [packages](../design.md#packages) |
| `version` | New, decided | `geometry version "1.4.2";`, an exact version. Whether ranges such as `^1.2` are allowed is open. Needs its page: [packages](../design.md#packages) |
| `latest` | New, decided | The newest version, resolved at `lock` or `build`. Needs its page: [packages](../design.md#packages) |
| `first` | New, decided | The earliest available version, for compatibility, resolved at `lock` or `build`. Needs its page: [packages](../design.md#packages) |
| `lock` | New, decided | Resolve `latest` or `first` at `frc update`, and pin it in the lock file. Needs its page: [packages](../design.md#packages) |
| `build` in `libs` | New, decided | Resolve `latest` or `first` at every compile, which is not reproducible. Needs its page: [packages](../design.md#packages) |
| Hot reload option | New, open | Enabling hot reload for files, or forbidding it. Its statement is [open](../design.md#1-what-fahr-adds-to-microfahr) |

## Modules

| Entry | Status | In Fahr |
|---|---|---|
| `.ifahr` files | New, decided | The interface of a module, written by hand and checked against its `.fahr`. A name is public exactly when its `.ifahr` declares it. Whether one can cover several files is [open](../design.md#5-modules-and-ifahr). Needs its page: [modules](../design.md#modules-and-host-calls) |
| `import` | New, decided | `import geometry;`, found along the paths in `fahr.config`, with dotted names for folders. Names stay qualified, or a list in braces brings some in; no `import *`. Cycles are [open](../design.md#5-modules-and-ifahr). Needs its page: [modules](../design.md#modules-and-host-calls) |
| `as` in an import | New, decided | `import net.http as http;` renames a module. Needs its page: [modules](../design.md#modules-and-host-calls) |
| Host call names | New, decided | Custom host calls are named with dots, `"acme.db.query"`, and built-in ones keep their small numbers. Where a name is mapped to its number is [open](../design.md#5-modules-and-ifahr). Needs its page: [host calls](../design.md#modules-and-host-calls) |

## Threads

| Entry | Status | In Fahr |
|---|---|---|
| `spawn` | New, decided | Starts a thread, its own nanoFahr instance: `thread<void> w = spawn worker(jobs, done);`. It takes a named function. Needs its page: [threads](../design.md#threads-and-async) |
| `thread` | New, decided | `thread<T>`, the handle of a running thread whose function returns `T`. How it crosses `gc` and `ngc` is open. Needs its page: [threads](../design.md#threads-and-async) |
| `chan` | New, decided | `chan<T>` or `chan<Protocol>`, a channel between threads, made by `channel(16)` with its capacity reserved from the grant, or `channel()`, which holds nothing. `send` waits when it is full; `recv` blocks. A large block is handed over, or shared to read with `share()`. Needs its page: [threads](../design.md#threads-and-async) |
| `protocol` | New, decided | A channel's session type, `protocol Job { send i64; recv i64; repeat; }`: who sends what, in which order. The compiler checks every thread follows it, so a program that compiles cannot deadlock on its channels. Needs its page: [threads](../design.md#threads-and-async) |
| `join` | New, decided | Waits for a thread to end, and gives `result<T, i64>`: what its function returned, or a code, -1 for an undefined failure and 2 and up for documented ones. Needs its page: [threads](../design.md#threads-and-async) |
| `async` | New, decided | A function that gives a `future<T>`, for I/O inside a thread. It must say `wait` or `err`. How it meets loops that must end is open. Needs its page: [async](../design.md#threads-and-async) |
| `wait`, `err` on `async` | New, decided | `wait async` holds a throw until that future is awaited; `err async` brings it out at the next `await` of anything. A throw comes out only at an `await`. Needs its page: [async](../design.md#threads-and-async) |
| `await` | New, decided | Waits for a future; `await all(...)` is deterministic. Needs its page: [async](../design.md#threads-and-async) |
| `future` | New, decided | `future<T>`, what an `async` call gives. What runs futures in a thread is open. Needs its page: [async](../design.md#threads-and-async) |
| `race`, `select` | New, decided | Waiting on whichever finishes first. A function using one is `nondet`. Needs its page: [async](../design.md#threads-and-async) |
| `nondet` | New, decided | Marks a function whose result can depend on timing. It spreads to callers and shows in the trust report. Needs its page: [async](../design.md#threads-and-async) |
| Handing a block over | New, open | Moving memory between instances without a copy, level 3, which the channel's shared region steps towards. [Threads](../design.md#3-threads) |

## FahrGPU

| Entry | Status | In Fahr |
|---|---|---|
| The `gpu` capability | New, open | Creating buffers, uploading, loading and dispatching kernels, downloading and presenting. Sketched in graphics.md, not decided: [Language](../design.md#language) |
| `kernel` | New, open | A kernel inside a `lang fahrgpu` block. Sketched in graphics.md, not decided |

## Concepts

| Entry | Status | In Fahr |
|---|---|---|
| [Operator precedence](https://github.com/PUtils/microFahr/blob/main/docs/reference/operators.md) | Changed, decided | Rust-like, so bit operations bind tighter than comparisons: [bit operations](../design.md#bit-operations). Where `with`, `implies`, `iff` and the postfix `?` sit is [open](../design.md#1-what-fahr-adds-to-microfahr) |
| [Proof](https://github.com/PUtils/microFahr/blob/main/docs/reference/proof.md) | From microFahr | What the compiler proves by itself. Contracts are under [Proofs](#proofs) |
| [Initial values](https://github.com/PUtils/microFahr/blob/main/docs/reference/initial-values.md) | From microFahr |  |
| [Names](https://github.com/PUtils/microFahr/blob/main/docs/reference/names.md) | From microFahr | `-` may continue a name, as there: [names and returns](../design.md#names-and-returns) |
| [Literals](https://github.com/PUtils/microFahr/blob/main/docs/reference/literals.md) | Changed, open | Character literals, `c"..."` and escapes are [decided](../design.md#strings); literals for the new number types are [open](../design.md#1-what-fahr-adds-to-microfahr) |
| [Comments](https://github.com/PUtils/microFahr/blob/main/docs/reference/comments.md) | From microFahr |  |
| Character literals | New, decided | `'a'` is an ASCII character as a `u8`; a code point is written `u32 e = 'é';`. Needs its page: [strings](../design.md#strings) |
| Templates | New, decided | Backticks, with values put in by `${}`: `` `${name} is ${age}` ``. Needs its page: [strings](../design.md#strings) |
| `+` on `str` | New, decided | Joins two `str`, and only two `str`: `"a" + 1` is a compile error. Needs its page: [strings](../design.md#strings) |
| Escapes | New, decided | `\n`, `\t`, `\"`, `\\`, `\u{1F600}`. Needs its page: [strings](../design.md#strings) |
| Overflow modes | New, open | How a mode is chosen and how an expression follows it. [Language](../design.md#language) |
| Hot reload | New, open | Replacing functions while a program runs. [Language](../design.md#language) |

## Host calls

| Entry | Status | In Fahr |
|---|---|---|
| [`print`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-print.md) | From microFahr |  |
| [`scan`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-scan.md) | From microFahr |  |
| [`open`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-open.md) | From microFahr |  |
| [`read`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-read.md) | From microFahr |  |
| [`write`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-write.md) | From microFahr |  |
| [`close`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-close.md) | From microFahr |  |
| [`remove`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-remove.md) | From microFahr |  |
| [`nopen`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-nopen.md) | From microFahr |  |
| [`nread`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-nread.md) | From microFahr |  |
| [`nwrite`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-nwrite.md) | From microFahr |  |
| [`nclose`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-nclose.md) | From microFahr |  |
| [`os`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-os.md) | From microFahr |  |
| [`command`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-command.md) | From microFahr |  |
| [`arg`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-arg.md) | From microFahr |  |
| [`env`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-env.md) | From microFahr |  |
| [`time`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-time.md) | From microFahr |  |
| [`sleep`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-sleep.md) | From microFahr |  |
| [`entropy`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-entropy.md) | From microFahr |  |
| [`window_open`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-window_open.md) | From microFahr |  |
| [`window_show`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-window_show.md) | From microFahr |  |
| [`poll_event`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-poll_event.md) | From microFahr |  |
| [`audio_play`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host-audio_play.md) | From microFahr |  |
