<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Fahr reference: the map</h1>

**Status: a map, 2026-12-03. The first pages are written and checked.** It lists the pages Fahr's reference will have, and where each stands. Fahr
[extends microFahr](../design.md#fahr-extends-microfahr), so most pages start as microFahr's. For what is decided and what is open,
see [the design](../design.md). How everything is written is in [the grammar](../grammar.md).

| Status | Meaning | Entries |
|---|---|---|
| **Written** | The page is here, and `tests/check_reference.py` checks its examples | 27 |
| **From microFahr** | Its meaning carries over, and the page is ported: written here with examples in Fahr's form, which the reference's checks compile | 40 |
| **Changed, decided** | A microFahr page that changes, by a decision already made | 23 |
| **New, decided** | Not in microFahr, and decided. Needs its page | 139 |
| | Total | 229, of which 86 are microFahr's pages |

**How the pages will be written.** One page per keyword, type, operator and host call, in the style of cppreference: a synopsis, a
description, an example and notes, as [microFahr's reference](https://github.com/PUtils/microFahr/blob/main/docs/reference/README.md)
is. Every example is checked by a test, as microFahr's `tests/check_reference.py` checks its own: an example compiles and does what
the page says, and an example marked as refused is refused. Each page states a fact about Fahr's definition in HOL4, by
[the rule](../design.md#the-rule). A page from microFahr is ported (decided 2026-12-18): its meaning is kept, and its examples are written again in Fahr's form, with `gc` or `ngc` on every function and an overflow mode on every integer type, since microFahr's do not compile as they are.
A new page is written once its feature is designed.

**The result of an example.** A runnable `fahr` example is also built to a program and run, and the page states what running it does. Right after the example, a `Result:` line is followed by a `text` block: its first line is `exit N`, the exit code the program gives, where the return type picks the code, so a `main` that `ret 0` gives `exit 0`. To also check what the program prints, a line `stdout:` follows, and every line after it is the output, verbatim. `tests/check_reference.py` builds and runs the example and checks the exit code, and the output where it is given. A `fahr-refused` example is refused by the compiler, so it is never run and has no `Result:` block.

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
| [`bool`](bool.md) | Written | Copied from microFahr, unchanged |
| [`void`](https://github.com/PUtils/microFahr/blob/main/docs/reference/void.md) | From microFahr |  |
| [Arrays](https://github.com/PUtils/microFahr/blob/main/docs/reference/arrays.md) | From microFahr |  |
| [`struct`](https://github.com/PUtils/microFahr/blob/main/docs/reference/struct.md) | From microFahr | `ordered` keeps its order, and `lazy` allows `over` on all of it: [sizes](../design.md#sizes-bit-casts-and-no-unions). A literal is [still open](../design.md#what-is-still-open) |
| Struct literals | New, decided | `Point { x: 1, y: 2 }`: every field named and given, in any order. Needs its page: [struct literals](../design.md#struct-literals) |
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
| `list<T>` | New, decided | A built-in linked list, which `sort` and loops take as they take arrays. Needs its page: [lists and maps](../design.md#lists-and-maps) |
| `map<K,V>` | New, decided | A built-in hash map, keyed SipHash-1-3, iterating in insertion order. Needs its page: [lists and maps](../design.md#lists-and-maps) |
| Function pointers and closures | New, decided | `panic i64 fn(panic i64) f = (panic i64 x) => x + n;`. A closure keeps a copy of what it uses. [Methods and traits](../design.md#methods-and-traits) |
| Generics | New, decided | `struct Pair<A, B>`, `T max<T>(T a, T b)`: types after the name, worked out at a call or written, with an optional trait as a bound. A bound can take types, as in `T : Into<str>`. No numbers. Needs its page: [generics](../design.md#generics) |
| Methods and traits | New, decided | Methods on structs, and traits a struct implements. Minimal and optional: no classes, no inheritance, and nothing requires them. Needs its page: [methods and traits](../design.md#methods-and-traits) |
| `impl`, `trait`, `self` | New, decided | The keywords of methods and traits. Needs its page: [methods and traits](../design.md#methods-and-traits) |

## Overflow modes

| Entry | Status | In Fahr |
|---|---|---|
| [`modulo`](modulo.md) | Written | One of five [overflow modes](../design.md#language), on any integer type. The destination's mode decides, and microFahr's rule that one `modulo` operand wraps is gone: [overflow modes](../design.md#overflow-modes) |
| [`clamp`](clamp.md) | Written | Stays at its limit. [Overflow modes](../design.md#overflow-modes) |
| [`panic`](panic.md) | Written | Gives `Undefined` on a signed type, and is proved not to wrap on an unsigned one. [Overflow modes](../design.md#overflow-modes) |
| [`assertive`](assertive.md) | Written | Ends the program with exit code 126, saying nothing. [Overflow modes](../design.md#overflow-modes) |
| [`wassertive`](wassertive.md) | Written | Wraps, saying nothing. [Overflow modes](../design.md#overflow-modes) |
| `over` | New, decided | A keyword: `over(x, modulo);` changes a variable's or field's mode to the end of its scope, for the code written there only. Needs its page: [over](../design.md#changing-a-mode-over) |

## Keywords and statements

| Entry | Status | In Fahr |
|---|---|---|
| [`host`](https://github.com/PUtils/microFahr/blob/main/docs/reference/host.md) | Changed, decided | Declared in an `.ifahr` and imported like any module. A custom call has a dotted name, `= "acme.db.query"`, native or sandboxed; built-in ones keep their numbers. Only copied values cross. Needs its page: [host calls](../design.md#modules-and-host-calls) |
| [`global`](https://github.com/PUtils/microFahr/blob/main/docs/reference/global.md) | Changed, decided | Each global states where it lives, `gc` or `ngc`, as decided in [Memory](../design.md#memory). An initial value is a constant, as in microFahr. Its own name is restricted while it is [lent](../design.md#a-lent-global) |
| [Labels, `@`](https://github.com/PUtils/microFahr/blob/main/docs/reference/labels.md) | Changed, decided | Local to its file unless its `.ifahr` declares it, then used qualified or brought in by name: [modules](../design.md#modules-and-host-calls) |
| [`if`, `else`](if.md) | Written | Copied from microFahr, unchanged |
| [`while`](while.md) | Written | A loop not proved to end is a compile error, unless marked `unbound`: [Language](../design.md#language) |
| [`for`](for.md) | Written | The same rule as `while`. A recognised C-style `for` is a reason the loop ends: [Language](../design.md#language) |
| [`ret`](ret.md) | Written | `return` is a second spelling, valid wherever `ret` is: [names and returns](../design.md#names-and-returns) |
| `ret if` | New, decided | `ret if (c) a else b;` returns one of two values; chains with `else if` are allowed with a warning; with `unbound`, the `else` may be left out and the function returns `Undefined`. Needs its page: [conditional returns](../design.md#conditional-values-and-returns) |
| A call's fallback | New, decided | `foo(){i64 -1}`: the value a call gives if the function returns `Undefined`, `err` or `none`. Needs its page: [conditional returns](../design.md#conditional-values-and-returns), [errors](../design.md#errors) |
| [`break`](break.md) | Written | Also `break outer;`, leaving a [named loop](../design.md#named-loops). A reachable `break` alone does not prove a loop ends |
| [`continue`](continue.md) | Written | Also `continue outer;`, going on with a [named loop](../design.md#named-loops) |
| `goto` | New, decided | `goto name;` to a label `name:`, forward or backward within one function. A backward `goto` is a loop and must end. Leaving a scope closes and frees as `break` does; jumping into a block is a compile error. Needs its page: [goto](../design.md#goto) |
| [`skip`](https://github.com/PUtils/microFahr/blob/main/docs/reference/skip.md) | From microFahr |  |
| [`read`](https://github.com/PUtils/microFahr/blob/main/docs/reference/read.md) | From microFahr | A borrow never outlives its call: [memory](../design.md#memory) |
| [`edit`](https://github.com/PUtils/microFahr/blob/main/docs/reference/edit.md) | From microFahr | As `read` |
| [`in`, `..`](https://github.com/PUtils/microFahr/blob/main/docs/reference/in.md) | From microFahr |  |
| [`is Undefined`](https://github.com/PUtils/microFahr/blob/main/docs/reference/is.md) | From microFahr |  |
| [`Undefined`](https://github.com/PUtils/microFahr/blob/main/docs/reference/undefined.md) | From microFahr |  |
| [`true`, `false`](true-false.md) | Written | Copied from microFahr, unchanged |
| [`gc`, `ngc`](https://github.com/PUtils/microFahr/blob/main/docs/reference/gc-ngc.md) | Changed, decided | Reserved in microFahr. Required on every function in Fahr, and an unmarked function is a compile error: [Memory](../design.md#memory) |
| [`const`](https://github.com/PUtils/microFahr/blob/main/docs/reference/const.md) | Changed, decided | Not in Fahr, and not reserved: [labels](../design.md#names-and-returns) name constants |
| `switch` | New, decided | Chooses by a value of any standard type that is not a structure, `str` and floats included, with NaN and `-0.0` as cases of their own. Cases as `case 0: { ... }` or `case 200 => ...`, a warning if mixed. A bare `break;` leaves the loop around it, `break switch;` only the switch. Also a value. Needs its page: [switch](../design.md#sum-types-match-and-switch) |
| `case` | New, decided | One or more values, `case 0, 2, 4:`, or a range, `case 10..19:`. Needs its page: [switch](../design.md#sum-types-match-and-switch) |
| `default`, `else` in a switch | New, decided | Optional, and either one: `else { ... }` stands for `default:`, and both in one switch is a compile error. Needs its page: [switch](../design.md#sum-types-match-and-switch) |
| `fallthrough` | New, decided | At the end of a case, runs on into the next case's body, as in Go. Not in a switch used as a value. Needs its page: [switch](../design.md#sum-types-match-and-switch) |
| `match` | New, decided | Takes an enum apart, `circle c => { ... }`, naming every case, with no catch-all and no fall-through. Gives a value, with no mixing of block and value arms; nested patterns, `some(circle c)`; guards, `circle c if (c.r > 10.0)`. Needs its page: [match](../design.md#sum-types-match-and-switch) |
| `?`, passing an error up | New, decided | Postfix: passes an `err` or a `none` up, or to the `catch` inside `try`. Only before `;`, `)`, `,`, `]` or `.`. Needs its page: [errors](../design.md#errors) |
| `try`, `catch` | New, decided | Inside `try`, a `?` goes to the matching `catch`, with the error as a typed value, as in Swift. Needs its page: [errors](../design.md#errors) |
| `throw` | New, decided | An error that unwinds through callers to the nearest `catch`. A throw nothing catches is a compile error; under `ngc`, what the left functions own is freed. Needs its page: [errors](../design.md#errors) |
| `throws` | New, decided | The descriptor beside `gc` or `ngc` on a function that throws, `ngc throws(str) i64 toInt(...)`. A call to one must be in `try` or in a function that `throws`. Needs its page: [errors](../design.md#errors) |
| `many` | New, decided | Before the last parameter's type, for any number of arguments: `i64 sum(many i64 xs)`, an array with its length. Needs its page: [any number of arguments](../design.md#any-number-of-arguments) |
| `for (T x in xs)` | New, decided | A loop over the elements of a list, an array or a map, or the code points of a `str`. [Lists and maps](../design.md#lists-and-maps) |
| `unbound` | New, decided | Written in front of a loop or a recursive function meant to run forever, and of a `ret if` that leaves out its `else`. Needs its page: [loops](../design.md#loops-and-contracts), [recursion](../design.md#recursion) |
| `recursive` | New, decided | Marks a function that may call itself, where `fahr.config` asks for the mark. Needs its page: [recursion](../design.md#recursion) |
| `lang nano` | New, decided | Inline nanoFahr, as C's `asm volatile`, with what it reads and writes named in front. [Language](../design.md#language) |
| `lang fahrgpu` | New, decided | Named kernels for FahrGPU, started by the program. [Language](../design.md#language) |
| `hot` | New, decided | Marks a function that can be replaced while the program runs. [Language](../design.md#language) |

## Operators

| Entry | Status | In Fahr |
|---|---|---|
| [`as`, and casts](as.md) | Written | A value that does not fit follows the mode written in the cast, or else the mode of where the result goes: [overflow modes](../design.md#overflow-modes) |
| [`+` addition](add.md) | Written | Follows the overflow mode of where it is written: [Language](../design.md#language) |
| [`-` subtraction](subtract.md) | Written | Follows the overflow mode of where it is written: [Language](../design.md#language) |
| [`*` multiplication](multiply.md) | Written | Follows the overflow mode of where it is written: [Language](../design.md#language) |
| [`/` division](divide.md) | Written | Follows the overflow mode of where it is written: [Language](../design.md#language) |
| [`%` remainder](remainder.md) | Written | Follows `/`, cutting towards zero, and the divisor is proved not to be zero |
| [`==` equal to](equal.md) | Written | Copied from microFahr, unchanged |
| [`!=` not equal to](not-equal.md) | Written | Copied from microFahr, unchanged |
| [`<` less than](less.md) | Written | Copied from microFahr, unchanged |
| [`<=` at most](https://github.com/PUtils/microFahr/blob/main/docs/reference/less-equal.md) | From microFahr |  |
| [`>` greater than](greater.md) | Written | Copied from microFahr, unchanged |
| [`>=` at least](https://github.com/PUtils/microFahr/blob/main/docs/reference/greater-equal.md) | From microFahr |  |
| [`=` assignment](https://github.com/PUtils/microFahr/blob/main/docs/reference/assign.md) | From microFahr |  |
| [`++`, `--`](https://github.com/PUtils/microFahr/blob/main/docs/reference/increment.md) | Changed, decided | As `+` and `-`: [Language](../design.md#language) |
| [`and`, `&`](and.md) | Written | `&` stays logical, and an option can swap it with `&&`: [bit operations](../design.md#bit-operations). `&` in front of a value still takes its address: [memory](../design.md#memory) |
| [`or`, `\|`](or.md) | Written | `\|` stays logical, and an option can swap it with `\|\|`: [bit operations](../design.md#bit-operations) |
| [`not`, `!`](not.md) | Written | `!` binds tightly and `not` loosely: [names and returns](../design.md#names-and-returns). Bitwise not is `~` |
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
| `implies`, `==>` | New, decided | Implication, two spellings of the same operator. Needs its page: [implication](../design.md#implication-and-equivalence) |
| `iff`, `<==>` | New, decided | Equivalence, two spellings of the same operator. Needs its page: [implication](../design.md#implication-and-equivalence) |

## Built in

| Entry | Status | In Fahr |
|---|---|---|
| `hash` | New, decided | Hashes any value, unkeyed, so its value can be stored. The method is always named: `hash("ada", xxh3)`, or `siphash`, `fnv1a`, `crc32`, `sha256`, `blake3`. [Lists and maps](../design.md#lists-and-maps) |
| `decode`, `encode` | New, decided | Bytes in another encoding to a `str`, with a call-site fallback for invalid bytes, and back. Needs its page: [strings](../design.md#strings) |
| Encodings | New, decided | Every encoding in the WHATWG Encoding Standard, named as identifiers: `utf8`, `utf16le`, `windows1252`, `shiftJis` and the rest. Needs its page: [strings](../design.md#strings) |
| `file` | New, decided | A typed file handle, from `open(path, read)` or `open(path, "a")`, mode words or C's mode strings, with `write`, `readLine` and `close`. It closes itself at the end of its scope. Needs its page: [files](../design.md#files-networking-and-access) |
| `readFile`, `writeFile` | New, decided | One-call helpers, giving a `result`, each with an async version such as `readFileAsync`. Needs its page: [files](../design.md#files-networking-and-access) |
| `tcp`, `listener` | New, decided | `net.connect`, `send`, `recv`, `recvExact`, `shutdown`, `close`, `timeout`, `peer`; `net.listen` and `accept`. Blocking, closed at the end of its scope. Needs its page: [TCP and UDP](../design.md#tcp-and-udp) |
| `udp`, `datagram` | New, decided | `net.bind`, `sendTo` and `recvFrom`, giving `len`, `host` and `port`; a datagram too long is cut to fit. Needs its page: [TCP and UDP](../design.md#tcp-and-udp) |
| `NetError` | New, decided | `refused`, `unreachable`, `notFound`, `denied`, `closed`, `reset`, `timedOut`, `tooMany`, `other`. Needs its page: [TCP and UDP](../design.md#tcp-and-udp) |
| `http` | New, decided | A plain HTTP/1.1 client, `get`, `post` and `send`, and a server, `http.serve(8080, handle)`, written in Fahr over `tcp`. TLS and `https` come after the first version. Needs its page: [HTTP](../design.md#http) |
| `request`, `response`, `method`, `HttpError` | New, decided | What the client sends and the server is given, and what both get back. Needs its page: [HTTP](../design.md#http) |
| `pattern` | New, decided | A readable pattern instead of a regex, built from named pieces and `+`, checked at compile time, linear time: `pattern ip = num + "." + num ...`. Needs its page: [strings](../design.md#strings) |
| `matches`, `findAll` | New, decided | Testing and finding a pattern in a `str`. Needs its page: [strings](../design.md#strings) |
| `parse` | New, decided | A keyword: `lazy parse(s) { template }` reads text by a template that looks like it, with captures `${i64 age}`. JSON and XML templates match by structure. Needs its page: [parse blocks](../design.md#parse-blocks) |
| `strict`, `lazy` | New, decided | One of them, required in front of `parse`: whether whitespace counts. Needs its page: [parse blocks](../design.md#parse-blocks) |
| `repeat` in a parse block | New, decided | `repeat(n, sep) { ... }`, `-1` for no limit; captures inside become lists. Needs its page: [parse blocks](../design.md#parse-blocks) |
| `upper`, `lower`, `trim`, `padStart` | New, decided | Confirmed string methods, from JavaScript. Positions count code points. Needs its page: [strings](../design.md#strings) |
| `replace`, `replaceFirst`, `replaceLast` | New, decided | Every match, the first, the last. Needs its page: [strings](../design.md#strings) |
| `replaceIndex[n]` | New, decided | The `n`th match, written with brackets; `n` is positive only. Needs its page: [strings](../design.md#strings) |
| `keep` | New, decided | Copies a string out of its scope's arena under `ngc`, so it outlives the block. Needs its page: [strings](../design.md#strings) |
| More string methods | New, decided | `trimStart`, `trimEnd`, `padEnd`, `repeat`, `slice`, `at`, `split`, `join`, `indexOf`, `lastIndexOf`, `includes`, `startsWith`, `endsWith`, `toStr`. [Strings](../design.md#strings) |
| `count()` on a `str` | New, decided | Its length in code points, beside `s.len` in bytes. Needs its page: [strings](../design.md#strings) |
| `sort` | New, decided | `sort(xs)` sorts an array or a `list<T>` in place, by a method the compiler picks or the one named. Needs its page: [sort](../design.md#sort) |
| `sorted` | New, decided | A sorted copy, leaving the input as it was. Needs its page: [sort](../design.md#sort) |
| `sortStable`, `sortedStable` | New, decided | The stable version, or a compile error that says why. Needs its page: [sort](../design.md#sort) |
| `sortBy`, `sortedBy` | New, decided | By a field or a comparison function. Needs its page: [sort](../design.md#sort) |
| `sortDesc` | New, decided | Descending. Needs its page: [sort](../design.md#sort) |
| Sort methods | New, decided | `bubble`, `quick`, `merge`, `select`, `insert`, `bucket`, `radix`, `count`, with the keys each takes. Needs its page: [sort](../design.md#sort) |
| [`alloc`](https://github.com/PUtils/microFahr/blob/main/docs/reference/alloc.md) | Changed, decided | In a `gc` function it gives collected memory. It can take an arena: [memory](../design.md#memory) |
| [`free`](https://github.com/PUtils/microFahr/blob/main/docs/reference/free.md) | Changed, decided | Only in `ngc` code. [Memory](../design.md#memory) |
| [`main`](https://github.com/PUtils/microFahr/blob/main/docs/reference/main.md) | Changed, decided | Like every function, it needs `gc` or `ngc`: [Memory](../design.md#memory) |

## Memory

| Entry | Status | In Fahr |
|---|---|---|
| `defrag()` | New, decided | Packs all memory, or one arena. [Memory](../design.md#memory) |
| `scatter()` | New, decided | How scattered the free memory is, from 0 to 1. [Memory](../design.md#memory) |
| Arenas | New, decided | `arena level;`, `alloc<T>(n, level)` and `level.reset()`. [Memory](../design.md#memory) |
| `index<xs>` | New, decided | An index that knows its array, and gives `Undefined` once its slot is freed. [Memory](../design.md#memory) |
| Pinning | New, decided | `pin(p)` and `unpin(p)`. [Memory](../design.md#memory) |

## Proofs

| Entry | Status | In Fahr |
|---|---|---|
| `requires`, `ensures` | New, decided | A function's contract, part of the grammar. Needs its page: [loops and contracts](../design.md#loops-and-contracts) |
| `invariant`, `decreases` | New, decided | What a loop keeps, and what makes a loop or a recursive function end. Part of the grammar. Needs its page: [loops and contracts](../design.md#loops-and-contracts) |
| `spec` | New, decided | A definition, a pure function that runs. [Proofs](../design.md#proofs-in-the-program) |
| `theorem` | New, decided | A claim and its proof. [Proofs](../design.md#proofs-in-the-program) |
| `example`, `assert` | New, decided | A checked example, and a claim in ordinary code. [Proofs](../design.md#proofs-in-the-program) |
| `have`, `by` | New, decided | One proof step and what it uses. [Proofs](../design.md#proofs-in-the-program) |

## Project config

| Entry | Status | In Fahr |
|---|---|---|
| `fahr.config` | New, decided | Optional instructions for the compiler, at the project's root, listing only what differs from [the defaults](../default.md). Needs its page: [the project config](../design.md#the-project-config) |
| `recursion` | New, decided | The statement in `fahr.config` that enables recursion, for every function or those marked `recursive`, in the project or the files listed. Off by default. Needs its page: [recursion](../design.md#recursion) |
| `default` in `fahr.config` | New, decided | `default channel(1) all;` sets the capacity of `channel()`. Needs its page: [threads](../design.md#threads-and-async) |
| `express` | New, decided | The statement in `fahr.config` that says whether an overflow mode applies after each operation, the default, or once at the end. Needs its page: [overflow modes](../design.md#overflow-modes) |
| The order of a function's words | New, decided | `order (recursive unbound gc) all;`. [The words in front of a function](../design.md#the-words-in-front-of-a-function) |
| `access` | New, decided | The block in `fahr.config` stating the paths and addresses a project needs; the host then grants those or fewer. Needs its page: [access](../design.md#files-networking-and-access) |
| `cbit` | New, decided | Swaps `&&`, `\|\|` with `&`, `\|`: `cbit all;`, `cbit file { ... }`, `cbit exclude file { ... }`. Needs its page: [the project config](../design.md#the-project-config) |
| Memory and library options | New, decided | `memory ngc strict all;` and [`libs { }`](../design.md#packages). [Memory](../design.md#memory) |
| `libs` | New, decided | The block in `fahr.config` that lists dependencies, from a folder or git first, with a lock file. Needs its page: [packages](../design.md#packages) |
| `modules` | New, decided | `modules "./lib", "./vendor";` in `fahr.config`: the folders where modules are looked for, in order. A module in two is a compile error. Needs its page: [modules](../design.md#modules-and-host-calls) |
| `version` | New, decided | `geometry version "1.4.2";`, an exact version. Needs its page: [packages](../design.md#packages) |
| `latest` | New, decided | The newest version, resolved at `lock` or `build`. Needs its page: [packages](../design.md#packages) |
| `first` | New, decided | The earliest available version, for compatibility, resolved at `lock` or `build`. Needs its page: [packages](../design.md#packages) |
| `lock` | New, decided | Resolve `latest` or `first` at `frc update`, and pin it in the lock file. Needs its page: [packages](../design.md#packages) |
| `build` in `libs` | New, decided | Resolve `latest` or `first` at every compile, which is not reproducible. Needs its page: [packages](../design.md#packages) |
| `window`, `draw`, `sound` | New, decided | The packages for windows and their events, fahrdraw's drawing, and sound out with mixing. Needs their pages: [windows, drawing and sound](../design.md#windows-drawing-and-sound) |
| `report` | New, decided | `report long;`, the default, or `report short;`: how frc writes errors and warnings. `report short "logs" "frc.log";` also writes them to a log. `--concise` is `report short` for one run. Needs its page: [the compiler and the prover](../design.md#the-compiler-and-the-prover) |
| Hot reload option | New, decided | `hot all;` or `hot file { }`. [Language](../design.md#language) |

## Modules

| Entry | Status | In Fahr |
|---|---|---|
| `.ifahr` files | New, decided | The interface of a module, written by hand and checked against its `.fahr`. A name is public exactly when its `.ifahr` declares it. Needs its page: [modules](../design.md#modules-and-host-calls) |
| `import` | New, decided | `import geometry;`, found along the paths in `fahr.config`, with dotted names for folders. Names stay qualified, or a list in braces brings some in; no `import *`. Needs its page: [modules](../design.md#modules-and-host-calls) |
| `as` in an import | New, decided | `import net.http as http;` renames a module. Needs its page: [modules](../design.md#modules-and-host-calls) |
| Host call names | New, decided | Custom host calls are named with dots, `"acme.db.query"`, and built-in ones keep their small numbers. Needs its page: [host calls](../design.md#modules-and-host-calls) |

## Threads

| Entry | Status | In Fahr |
|---|---|---|
| `spawn` | New, decided | Starts a thread, its own nanoFahr instance: `thread<void> w = spawn worker(jobs, done);`. It takes a named function. Needs its page: [threads](../design.md#threads-and-async) |
| `thread` | New, decided | `thread<T>`, the handle of a running thread whose function returns `T`. Needs its page: [threads](../design.md#threads-and-async) |
| `chan` | New, decided | `chan<T>` or `chan<Protocol>`, a channel between threads, made by `channel(16)` with its capacity reserved from the grant, or `channel()`, which holds nothing. `send` waits when it is full; `recv` blocks. A large block is handed over, or shared to read with `share()`. Needs its page: [threads](../design.md#threads-and-async) |
| `shared` | New, decided | The type of a block made read-only for good by `share()`, such as `shared u8[]`, and of a channel that carries one, `chan<shared u8[]>`. A write through it is a compile error. Needs its page: [threads](../design.md#threads-and-async) |
| `protocol` | New, decided | A channel's protocol, `protocol Job { send i64; recv i64; repeat; }`: who sends what, in which order. The compiler checks every thread follows it, so a program that compiles cannot deadlock on its channels. Needs its page: [threads](../design.md#threads-and-async) |
| `join` | New, decided | Waits for a thread to end, and gives `result<T, i64>`: what its function returned, or a code, -1 for an undefined failure and 2 and up for documented ones. Needs its page: [threads](../design.md#threads-and-async) |
| `async` | New, decided | A function that gives a `future<T>`, for I/O inside a thread. It must say `wait` or `err`. Needs its page: [async](../design.md#threads-and-async) |
| `wait`, `err` on `async` | New, decided | `wait async` holds a throw until that future is awaited; `err async` brings it out at the next `await` of anything. A throw comes out only at an `await`. Needs its page: [async](../design.md#threads-and-async) |
| `await` | New, decided | Waits for a future; `await all(...)` is deterministic. Needs its page: [async](../design.md#threads-and-async) |
| `future` | New, decided | `future<T>`, what an `async` call gives. Needs its page: [async](../design.md#threads-and-async) |
| `race`, `select` | New, decided | Waiting on whichever of several host I/O futures finishes first, never on a channel's `recv`. A function using one is `nondet`. Needs its page: [async](../design.md#threads-and-async) |
| `nondet` | New, decided | Marks a function whose result can depend on timing. It spreads to callers and shows in the trust report. Needs its page: [async](../design.md#threads-and-async) |
| Handing a block over | New, decided | Sending a block gives it away, with no copy. [Threads](../design.md#threads-and-async) |

## FahrGPU

| Entry | Status | In Fahr |
|---|---|---|
| `gpu` | New, decided | Creating buffers, starting kernels and getting results back. [Language](../design.md#language) |
| `kernel` | New, decided | A kernel inside a `lang fahrgpu` block. [Language](../design.md#language) |

## Concepts

| Entry | Status | In Fahr |
|---|---|---|
| [Operator precedence](https://github.com/PUtils/microFahr/blob/main/docs/reference/operators.md) | Changed, decided | Rust-like, so bit operations bind tighter than comparisons: [bit operations](../design.md#bit-operations) |
| [Proof](https://github.com/PUtils/microFahr/blob/main/docs/reference/proof.md) | From microFahr | What the compiler proves by itself. Contracts are under [Proofs](#proofs) |
| [Initial values](https://github.com/PUtils/microFahr/blob/main/docs/reference/initial-values.md) | From microFahr |  |
| [Names](https://github.com/PUtils/microFahr/blob/main/docs/reference/names.md) | From microFahr | `-` may continue a name, as there: [names and returns](../design.md#names-and-returns) |
| [Literals](https://github.com/PUtils/microFahr/blob/main/docs/reference/literals.md) | Changed, decided | Character literals, `c"..."` and escapes: [strings](../design.md#strings). Numbers: [number widths](../design.md#number-widths) |
| [Comments](comments.md) | Written | Copied from microFahr, unchanged |
| Character literals | New, decided | `'a'` is an ASCII character as a `u8`; a code point is written `u32 e = 'é';`. Needs its page: [strings](../design.md#strings) |
| Templates | New, decided | Backticks, with values put in by `${}`: `` `${name} is ${age}` ``. Needs its page: [strings](../design.md#strings) |
| `+` on `str` | New, decided | Joins two `str`, and only two `str`: `"a" + 1` is a compile error. Needs its page: [strings](../design.md#strings) |
| Escapes | New, decided | `\n`, `\t`, `\"`, `\\`, `\u{1F600}`. Needs its page: [strings](../design.md#strings) |
| Overflow modes | New, decided | How a mode is chosen and how an expression follows it. [Overflow modes](../design.md#overflow-modes) |
| Hot reload | New, decided | Replacing functions while a program runs. [Language](../design.md#language) |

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
