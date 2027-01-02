<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Fahr reference: the map</h1>

**Status: a map. The first pages are written and checked.** It lists the pages Fahr's reference will have, and where each stands. For what is decided and what is open,
see [the design](../design.md). How everything is written is in [the grammar](../grammar.md).

| Status | Meaning | Entries |
|---|---|---|
| **Written** | The page is here, and `tests/check_reference.py` checks its examples | 179 |
| **Pending** | Decided; its page is not yet written | 69 |
| | Total | 248 |

**How the pages will be written.** One page per keyword, type, operator and host call, in the style of cppreference: a synopsis, a
description, an example and notes. Every example is checked by a test: an example compiles and does what
the page says, and an example marked as refused is refused. Each page states a fact about Fahr's definition in HOL4, by
[the rule](../design.md#the-rule).
A new page is written once its feature is designed.

**The result of an example.** A runnable `fahr` example is also built to a program and run, and the page states what running it does. Right after the example, a `Result:` line is followed by a `text` block: its first line is `exit N`, the exit code the program gives, where the return type picks the code, so a `main` that `ret 0` gives `exit 0`. To also check what the program prints, a line `stdout:` follows, and every line after it is the output, verbatim. `tests/check_reference.py` builds and runs the example and checks the exit code, and the output where it is given. A `fahr-refused` example is refused by the compiler, so it is never run and has no `Result:` block.

## Types

| Entry | Status | In Fahr |
|---|---|---|
| [`i8`](i8.md) | Written | Its [overflow mode](../design.md#overflow-modes) is always written |
| [`i16`](i16.md) | Written | Its [overflow mode](../design.md#overflow-modes) is always written |
| [`i32`](i32.md) | Written | Its [overflow mode](../design.md#overflow-modes) is always written |
| [`i64`](i64.md) | Written | Its [overflow mode](../design.md#overflow-modes) is always written |
| [`u8`](u8.md) | Written | Its [overflow mode](../design.md#overflow-modes) is always written |
| [`u16`](u16.md) | Written | Its [overflow mode](../design.md#overflow-modes) is always written |
| [`u32`](u32.md) | Written | Its [overflow mode](../design.md#overflow-modes) is always written |
| [`u64`](u64.md) | Written | Its [overflow mode](../design.md#overflow-modes) is always written |
| [`f64`](f64.md) | Written | IEEE 754 binary64, no overflow mode: a result past its range is an infinity. A literal is read exactly. [Number widths](../design.md#number-widths) |
| [`bool`](bool.md) | Written |  |
| [`tbool`](tbool.md) | Written | A three-valued bit, known 0, known 1 or unknown, and `tbool[N]`, written `0t10-01`: [three-valued bits](../design.md#three-valued-bits-tbool) |
| [`void`](void.md) | Written |  |
| [Arrays](array.md) | Written |  |
| [`struct`](struct.md) | Written | `ordered` keeps its order, and `lazy` allows `over` on all of it: [sizes](../design.md#sizes-bit-casts-and-no-unions) |
| [Struct literals](struct-literal.md) | Written | `Point { x: 1, y: 2 }`: every field named and given, in any order: [struct literals](../design.md#struct-literals) |
| Pointers: `*`, `&`, `ptr`, `adr` | Pending | Both `T *` with `&` and `ptr<T>` with `pointer_to`: [memory](../design.md#memory) |
| [Range types, `T in from..to`](range-type.md) | Written | An [overflow mode](../design.md#overflow-modes) is optional: without one every write is proved in range, with one it handles a value outside, at the range's ends |
| [`i128`](i128.md) | Written | Signed 128-bit integer, several words: [number widths](../design.md#number-widths) |
| [`i256`](i256.md) | Written | Signed 256-bit integer, several words: [number widths](../design.md#number-widths) |
| [`u128`](u128.md) | Written | Unsigned 128-bit integer, several words: [number widths](../design.md#number-widths) |
| [`u256`](u256.md) | Written | Unsigned 256-bit integer, several words: [number widths](../design.md#number-widths) |
| `f8p` | Pending | 8-bit float, OCP E4M3: range ±448, no infinity, NaN only. Needs its page: [number widths](../design.md#number-widths) |
| `f8r` | Pending | 8-bit float, OCP E5M2: range ±57344, ±infinity and NaN. Needs its page: [number widths](../design.md#number-widths) |
| `f16` | Pending | IEEE 754 binary16, computed in `f64` and rounded once. Needs its page: [number widths](../design.md#number-widths) |
| [`f32`](f32.md) | Written | IEEE 754 binary32, computed in `f64` and rounded once, as nanoFahr does. [Number widths](../design.md#number-widths) |
| `f128` | Pending | IEEE 754 binary128, several words. Needs its page: [number widths](../design.md#number-widths) |
| `f256` | Pending | IEEE 754 binary256, several words. Needs its page: [number widths](../design.md#number-widths) |
| `infi` | Pending | An integer that grows as needed, in base 10^18 digits, freed at the end of its scope; no overflow modes. Needs its page: [infinite numbers](../design.md#infinite-numbers-infi-and-inff) |
| `inff`, `inffN` | Pending | A decimal number that grows as needed; `inff100` keeps 100 digits after the dot, plain `inff` is unlimited and a result that never ends is `Undefined`. Needs its page: [infinite numbers](../design.md#infinite-numbers-infi-and-inff) |
| [`i4`](i4.md) | Written | Signed 4-bit integer with the overflow modes, packed two to a byte in arrays: [number widths](../design.md#number-widths) |
| [`u4`](u4.md) | Written | Unsigned 4-bit integer with the overflow modes, packed two to a byte in arrays: [number widths](../design.md#number-widths) |
| [`bitSize`, `byteSize`, `byteBits`](sizes.md) | Written | The bits and bytes a type or value takes in memory, padding included, and the bits in a byte, 8 everywhere. On `infi` and `inff`, the handle and the digits allocated now: [sizes](../design.md#sizes-bit-casts-and-no-unions) |
| [`as bits`](as-bits.md) | Written | A bit cast between plain-bits types of the same `bitSize`, floats included: a float's IEEE bits as the same-size integer. [Sizes](../design.md#sizes-bit-casts-and-no-unions) |
| [`round`](round.md) | Written | Makes a float whole: `round(x, way)`, with six ways, giving an integer or a float. The way is always named. [Number widths](../design.md#number-widths) |
| [`union`](union.md) | Written | `enum` with payloads instead. [Sizes and no unions](../design.md#sizes-bit-casts-and-no-unions) |
| [`enum`](enum.md) | Written | A sum type: cases with payloads, `circle(modulo i64 r)`, or plain, `enum Color { red, green, blue }`. The smallest tag that fits, or one stated, `enum Http : u16`. Case names are `Shape.circle`, short where the type is known: [sum types](../design.md#sum-types-match-and-switch) |
| [`result`](result.md) | Written | `result<T, E>`, a standard enum with cases `ok` and `err`, each with `.value`: [sum types](../design.md#sum-types-match-and-switch) |
| [`option`](option.md) | Written | `option<T>`, a standard enum with cases `some` and `none`, also for a pointer that may be absent: [sum types](../design.md#sum-types-match-and-switch) |
| [`str`](str.md) | Written | A built-in string type, always UTF-8 inside. `s.len` is its length in bytes, [`count()`](count.md) its length in code points |
| [`most`](most.md) | Written | `str out = "" most 4096;` gives a local `str` its own bound in bytes; a value that could be longer needs an `else`, run when it does not fit: [strings](../design.md#strings) |
| [C strings](c-string.md) | Written | An array of `i8` ending in 0, written `c"hello"`, as `panic i8[6] c = c"hello";`: [strings](../design.md#strings) |
| [A string as bytes](string-bytes.md) | Written | A string literal in an array's place fills it with the string's UTF-8 bytes, `panic u8[5] b = "hello";`. Not a C string. [Strings](../design.md#strings) |
| [`list<T>`](list.md) | Written | A built-in linked list, which `sort` and loops take as they take arrays. [lists and maps](../design.md#lists-and-maps) |
| [`map<K,V>`](map.md) | Written | A built-in hash map, keyed SipHash-1-3, iterating in insertion order. [lists and maps](../design.md#lists-and-maps) |
| [Function values](function-values.md) | Written | A named function as a value: the type `panic i64 fn(panic i64)`, bound, passed, returned and called. [Methods and traits](../design.md#methods-and-traits) |
| Closures and lambdas | Pending | `panic i64 fn(panic i64) f = (panic i64 x) => x + n;`. A closure keeps a copy of what it uses. [Methods and traits](../design.md#methods-and-traits) |
| [Generics](generics.md) | Written | Type parameters after the name, on a `struct Pair<A, B>` or a function `T pick<T>(...)`, settled at a call or written there, with an optional [trait](../design.md#methods-and-traits) as a bound. Types only, no numbers; one copy is compiled per type used. [Generics](../design.md#generics) |
| [Methods and traits](methods-and-traits.md) | Written | Methods on structs, and traits a struct implements. Minimal and optional: no classes, no inheritance, and nothing requires them. [methods and traits](../design.md#methods-and-traits) |
| [`impl`, `trait`, `self`](methods-and-traits.md) | Written | The keywords of methods and traits; documented with [Methods and traits](methods-and-traits.md). [methods and traits](../design.md#methods-and-traits) |

## Overflow modes

| Entry | Status | In Fahr |
|---|---|---|
| [`modulo`](modulo.md) | Written | One of five [overflow modes](../design.md#language), on any integer type. The destination's mode decides: [overflow modes](../design.md#overflow-modes) |
| [`clamp`](clamp.md) | Written | Stays at its limit. [Overflow modes](../design.md#overflow-modes) |
| [`panic`](panic.md) | Written | Gives `Undefined` on a signed type, and is proved not to wrap on an unsigned one. [Overflow modes](../design.md#overflow-modes) |
| [`assertive`](assertive.md) | Written | Ends the program with exit code 126, saying nothing. [Overflow modes](../design.md#overflow-modes) |
| [`wassertive`](wassertive.md) | Written | Wraps, saying nothing. [Overflow modes](../design.md#overflow-modes) |
| [`over`](over.md) | Written | A keyword: `over(x, modulo);` changes a variable's or field's mode to the end of its scope, for the code written there only: [over](../design.md#changing-a-mode-over) |

## Keywords and statements

| Entry | Status | In Fahr |
|---|---|---|
| [`host`](host.md) | Written | Declared in an `.ifahr` and imported like any module. A custom call has a dotted name, `= "acme.db.query"`, native or sandboxed; built-in ones keep their numbers. Only copied values cross: [host calls](../design.md#modules-and-host-calls) |
| [`global`](global.md) | Written | Each global states where it lives, `gc` or `ngc`, as decided in [Memory](../design.md#memory). An initial value is a constant. Its own name is restricted while it is [lent](../design.md#a-lent-global) |
| [Labels, `@`](label.md) | Written | Local to its file unless its `.ifahr` declares it, then used qualified or brought in by name: [modules](../design.md#modules-and-host-calls) |
| [`if`, `else`](if.md) | Written |  |
| [`while`](while.md) | Written | A loop not proved to end is a compile error, unless marked `unbound`: [Language](../design.md#language) |
| [`for`](for.md) | Written | The same rule as `while`. A recognised C-style `for` is a reason the loop ends: [Language](../design.md#language) |
| [`ret`](ret.md) | Written | `return` is a second spelling, valid wherever `ret` is: [names and returns](../design.md#names-and-returns) |
| [`ret if`](ret-if.md) | Written | `ret if (c) a else b;` returns one of two values; chains with `else if` are allowed with a warning; the `else` is required, and leaving it out, even with `unbound`, is refused: [conditional returns](../design.md#conditional-values-and-returns) |
| [A call's fallback](fallback.md) | Written | `foo(){i64 -1}`: the value a call gives if the function returns `Undefined`, `err` or `none`: [conditional returns](../design.md#conditional-values-and-returns), [errors](../design.md#errors) |
| [`break`](break.md) | Written | Also `break outer;`, leaving a [named loop](../design.md#named-loops). A reachable `break` alone does not prove a loop ends |
| [`continue`](continue.md) | Written | Also `continue outer;`, going on with a [named loop](../design.md#named-loops) |
| [`goto`](goto.md) | Written | `goto name;` to a label `name:`, forward or backward within one function. A backward `goto` is a loop and must end. Leaving a scope closes and frees as `break` does; jumping into a block is a compile error: [goto](../design.md#goto) |
| [`skip`](skip.md) | Written | After a declaration or assignment, returns `Undefined` from the function if the value is, else goes on: [memory](../design.md#memory) |
| [`read`](read.md) | Written | A borrow never outlives its call: [memory](../design.md#memory) |
| [`edit`](edit.md) | Written | A writable borrow, otherwise as `read`: [memory](../design.md#memory) |
| [`in`, `..`](in.md) | Written | `low..high` is a range; `value in low..high` is a `bool` that learns the range: [number widths](../design.md#number-widths) |
| [`is Undefined`](is-undefined.md) | Written | The test that proves a value is not `Undefined`: [memory](../design.md#memory) |
| [`Undefined`](undefined.md) | Written | The reserved value of a signed type or pointer, the value of what has no answer: [memory](../design.md#memory) |
| [`true`, `false`](true-false.md) | Written |  |
| [`gc`, `ngc`](gc-ngc.md) | Written | Required on every function in Fahr, and an unmarked function is a compile error: [Memory](../design.md#memory) |
| [`const`](const.md) | Written | Not in Fahr, and not reserved: [labels](../design.md#names-and-returns) name constants |
| [`switch`](switch.md) | Written | Chooses by a value that is an integer, a `bool` or a `str`. Cases as `case 0: { ... }` or `case 200 => ...`, a warning if mixed. A bare `break;` leaves the loop around it, `break switch;` only the switch. Also a value: [switch](../design.md#sum-types-match-and-switch) |
| [`case`](case.md) | Written | One or more values, `case 0, 2, 4:`, or a range, `case 10..19:`: [switch](../design.md#sum-types-match-and-switch) |
| [`default`, `else` in a switch](default.md) | Written | Optional, and either one: `else { ... }` stands for `default:`, and both in one switch is a compile error: [switch](../design.md#sum-types-match-and-switch) |
| [`fallthrough`](fallthrough.md) | Written | At the end of a case, runs on into the next case's body, as in Go. Not in a switch used as a value: [switch](../design.md#sum-types-match-and-switch) |
| [`match`](match.md) | Written | Takes an enum apart, `circle c => { ... }`, naming every case, with no catch-all and no fall-through. Gives a value, with no mixing of block and value arms; nested patterns, `wrap(num x)`; guards, `circle c if (c.r > 10)`: [match](../design.md#sum-types-match-and-switch) |
| [`?`, passing an error up](question.md) | Written | Postfix: passes an `err` or a `none` up, or to the `catch` inside `try`. Before `;`, `)`, `,`, `]`, or an operator that cannot start a value: [errors](../design.md#errors) |
| [`try`, `catch`](try-catch.md) | Written | Inside `try`, a `?` goes to the matching `catch`, with the error as a typed value, as in Swift: [errors](../design.md#errors) |
| [`throw`](throw.md) | Written | An error that unwinds through callers to the nearest `catch`. A throw nothing catches is a compile error; under `ngc`, what the left functions own is freed: [errors](../design.md#errors) |
| [`throws`](throws.md) | Written | The descriptor beside `gc` or `ngc` on a function that throws, `ngc throws(str) i64 toInt(...)`. A call to one must be in `try` or in a function that `throws`: [errors](../design.md#errors) |
| `many` | Pending | Before the last parameter's type, for any number of arguments: `i64 sum(many i64 xs)`, an array with its length. Needs its page: [any number of arguments](../design.md#any-number-of-arguments) |
| [`for (T x in xs)`](for-each.md) | Written | A loop over the elements of an array or list, a map's pairs, or the code points of a `str`; `edit` writes elements in place. [lists and maps](../design.md#lists-and-maps) |
| [`unbound`](unbound.md) | Written | Written in front of a loop or a recursive function meant to run forever, and of a `ret if` that leaves out its `else`: [loops](../design.md#loops-and-contracts), [recursion](../design.md#recursion) |
| [`recursive`](recursive.md) | Written | Marks a function that may call itself, where `fahr.config` asks for the mark: [recursion](../design.md#recursion) |
| `lang nano` | Pending | Inline nanoFahr, as C's `asm volatile`, with what it reads and writes named in front. [Language](../design.md#language) |
| `lang fahrgpu` | Pending | Named kernels for FahrGPU, started by the program. [Language](../design.md#language) |
| `hot` | Pending | Marks a function that can be replaced while the program runs. [Language](../design.md#language) |

## Operators

| Entry | Status | In Fahr |
|---|---|---|
| [`as`, and casts](as.md) | Written | A value that does not fit follows the mode written in the cast, or else the mode of where the result goes: [overflow modes](../design.md#overflow-modes) |
| [`+` addition](add.md) | Written | Follows the overflow mode of where it is written: [Language](../design.md#language) |
| [`-` subtraction](subtract.md) | Written | Follows the overflow mode of where it is written: [Language](../design.md#language) |
| [`*` multiplication](multiply.md) | Written | Follows the overflow mode of where it is written: [Language](../design.md#language) |
| [`/` division](divide.md) | Written | Follows the overflow mode of where it is written: [Language](../design.md#language) |
| [`%` remainder](remainder.md) | Written | Follows `/`, cutting towards zero, and the divisor is proved not to be zero |
| [`==` equal to](equal.md) | Written |  |
| [`!=` not equal to](not-equal.md) | Written |  |
| [`<` less than](less.md) | Written |  |
| [`<=` at most](at-most.md) | Written |  |
| [`>` greater than](greater.md) | Written |  |
| [`>=` at least](at-least.md) | Written |  |
| [`=` assignment](assign.md) | Written |  |
| [`++`, `--`](increment.md) | Written | As `+` and `-`: [Language](../design.md#language) |
| [`and`, `&`](and.md) | Written | `&` stays logical, and an option can swap it with `&&`: [bit operations](../design.md#bit-operations). `&` in front of a value still takes its address: [memory](../design.md#memory) |
| [`or`, `\|`](or.md) | Written | `\|` stays logical, and an option can swap it with `\|\|`: [bit operations](../design.md#bit-operations) |
| [`not`, `!`](not.md) | Written | `!` binds tightly and `not` loosely: [names and returns](../design.md#names-and-returns). Bitwise not is `~` |
| [`.` field and `.len`](field.md) | Written |  |
| [`[]` index](index.md) | Written |  |
| [`()` call and grouping](call.md) | Written | Recursion is refused unless `fahr.config` enables it, and is then bounded or `unbound`: [recursion](../design.md#recursion) |
| [`^`](xor.md) | Written | `^` is xor as in C: [bit operations](../design.md#bit-operations) |
| [`<<`](shift-left.md) | Written | Shifts left as in C; bits fall off the top whatever the mode: [bit operations](../design.md#bit-operations) |
| [`>>`](shift-right.md) | Written | Shifts right as in C; keeps the sign on a signed type: [bit operations](../design.md#bit-operations) |
| [`&&`, `\|\|`](bitwise-and-or.md) | Written | Bitwise and and or, the reverse of C: [bit operations](../design.md#bit-operations) |
| [`<<\|`](rotate-left.md) | Written | Rotate left: bits that leave one end come back at the other: [bit operations](../design.md#bit-operations) |
| [`\|>>`](rotate-right.md) | Written | Rotate right: bits that leave one end come back at the other: [bit operations](../design.md#bit-operations) |
| [`~`](bitwise-not.md) | Written | Bitwise not, as in C, separate from `!`: [bit operations](../design.md#bit-operations) |
| [`x#n`](bit.md) | Written | Bit `n` of `x`, as a `bool`, read and assigned. `n` past the width is a compile error, and a variable `n` must be proved in range: [bit operations](../design.md#bit-operations) |
| [`x##n`](wrapping-bit.md) | Written | Bit `n` of `x`, with `n` wrapped round the width, so it always compiles: [bit operations](../design.md#bit-operations) |
| [`with`](with.md) | Written | `x with #n = v`, a copy of `x` with one bit set: [bit operations](../design.md#bit-operations) |
| [`?:`](conditional.md) | Written | `c ? a : b`, as in C: [conditional values](../design.md#conditional-values-and-returns) |
| [`=>`](arrow.md) | Written | Only in `match` and `switch` arms. Not implication, as `=>` sits too close to `>=`: [match](../design.md#sum-types-match-and-switch) |
| [`<=>`](equivalence-arrow.md) | Written | Not used. Equivalence is `iff` or `<==>`, as `<=>` sits too close to `<=`: [implication](../design.md#implication-and-equivalence) |
| [`implies`, `==>`](implies.md) | Written | Implication, two spellings of the same operator. [implication](../design.md#implication-and-equivalence) |
| [`iff`, `<==>`](iff.md) | Written | Equivalence, two spellings of the same operator. [implication](../design.md#implication-and-equivalence) |

## Built in

| Entry | Status | In Fahr |
|---|---|---|
| `hash` | Pending | Hashes any value, unkeyed, so its value can be stored. The method is always named: `hash("ada", xxh3)`, or `siphash`, `fnv1a`, `crc32`, `sha256`, `blake3`. [Lists and maps](../design.md#lists-and-maps) |
| `decode`, `encode` | Pending | Bytes in another encoding to a `str`, with a call-site fallback for invalid bytes, and back. Needs its page: [strings](../design.md#strings) |
| Encodings | Pending | Every encoding in the WHATWG Encoding Standard, named as identifiers: `utf8`, `utf16le`, `windows1252`, `shiftJis` and the rest. Needs its page: [strings](../design.md#strings) |
| `file` | Pending | A typed file handle, from `open(path, read)` or `open(path, "a")`, mode words or C's mode strings, with `write`, `readLine` and `close`. It closes itself at the end of its scope. Needs its page: [files](../design.md#files-networking-and-access) |
| `readFile`, `writeFile` | Pending | One-call helpers, giving a `result`, each with an async version such as `readFileAsync`. Needs its page: [files](../design.md#files-networking-and-access) |
| `tcp`, `listener` | Pending | `net.connect`, `send`, `recv`, `recvExact`, `shutdown`, `close`, `timeout`, `peer`; `net.listen` and `accept`. Blocking, closed at the end of its scope. Needs its page: [TCP and UDP](../design.md#tcp-and-udp) |
| `udp`, `datagram` | Pending | `net.bind`, `sendTo` and `recvFrom`, giving `len`, `host` and `port`; a datagram too long is cut to fit. Needs its page: [TCP and UDP](../design.md#tcp-and-udp) |
| `NetError` | Pending | `refused`, `unreachable`, `notFound`, `denied`, `closed`, `reset`, `timedOut`, `tooMany`, `other`. Needs its page: [TCP and UDP](../design.md#tcp-and-udp) |
| `http` | Pending | A plain HTTP/1.1 client, `get`, `post` and `send`, and a server, `http.serve(8080, handle)`, written in Fahr over `tcp`. TLS and `https` come after the first version. Needs its page: [HTTP](../design.md#http) |
| `request`, `response`, `method`, `HttpError` | Pending | What the client sends and the server is given, and what both get back. Needs its page: [HTTP](../design.md#http) |
| `pattern` | Pending | A readable pattern instead of a regex, built from named pieces and `+`, checked at compile time, linear time: `pattern ip = num + "." + num ...`. Needs its page: [strings](../design.md#strings) |
| `matches`, `findAll` | Pending | Testing and finding a pattern in a `str`. Needs its page: [strings](../design.md#strings) |
| `parse` | Pending | A keyword: `lazy parse(s) { template }` reads text by a template that looks like it, with captures `${i64 age}`. JSON and XML templates match by structure. Needs its page: [parse blocks](../design.md#parse-blocks) |
| `strict`, `lazy` | Pending | One of them, required in front of `parse`: whether whitespace counts. Needs its page: [parse blocks](../design.md#parse-blocks) |
| `repeat` in a parse block | Pending | `repeat(n, sep) { ... }`, `-1` for no limit; captures inside become lists. Needs its page: [parse blocks](../design.md#parse-blocks) |
| [`upper`, `lower`](upper-lower.md) | Written | Upper and lower case, from one Unicode table; `ß` upper-cases to `SS`, and `lower` knows the final sigma |
| [`trim`, `trimStart`, `trimEnd`](trim.md) | Written | Whitespace off both ends, the start, or the end, by Unicode's table |
| [`padStart`, `padEnd`](pad.md) | Written | Grow to a code-point count with a filler, in front or after |
| [`slice`, `at`](slice.md) | Written | A part of a string, and the one code point at a position; positions count code points, and `at` is proved inside |
| [`repeat`](repeat.md) | Written | A string of `n` copies; a negative `n` gives `Undefined` |
| [`indexOf`, `lastIndexOf`, `includes`, `startsWith`, `endsWith`](index-of.md) | Written | Searching a string for another, by code-point position |
| [`replace`, `replaceFirst`, `replaceLast`, `replaceIndex[n]`](replace.md) | Written | Every match, the first, the last, or the `n`th from 0; a negative `n` is refused |
| [`toStr()`](to-str.md) | Written | A `str` of an integer, a `bool` or a `str`; how a value enters a join or template |
| [`count()` on a `str`](count.md) | Written | Its length in code points, beside `s.len` in bytes |
| [`keep`](keep.md) | Written | Copies a string out of its scope's arena under `ngc`, so it outlives the block |
| [`split`, `join`](split.md) | Written | Split a string on a separator into a `list<str>`, and join an array of `str` with one |
| [`sort`](sort.md) | Written | `sort(xs)` sorts an array or a `list<T>` in place, by a method the compiler picks or the one named. [sort](../design.md#sort) |
| [`sorted`](sorted.md) | Written | A sorted copy, leaving the input as it was. [sort](../design.md#sort) |
| [`sortStable`, `sortedStable`](sort-stable.md) | Written | The stable version, or a compile error that says why. [sort](../design.md#sort) |
| [`sortBy`, `sortedBy`](sort-by.md) | Written | By a field or a comparison function. [sort](../design.md#sort) |
| [`sortDesc`](sort-desc.md) | Written | Descending. [sort](../design.md#sort) |
| [Sort methods](sort-methods.md) | Written | `bubble`, `quick`, `merge`, `select`, `insert`, `bucket`, `radix`, `count`, with the keys each takes. [sort](../design.md#sort) |
| [`alloc`](alloc.md) | Written | In a `gc` function it gives collected memory. It can take an arena: [memory](../design.md#memory) |
| [`free`](free.md) | Written | Only in `ngc` code. [Memory](../design.md#memory) |
| [`main` and `entry`](main.md) | Written | The program starts at `main` in `main.fahr`, or where `entry("file", name);` in `fahr.config` says. It needs `gc` or `ngc`; the parameters are the arguments, by name or position; the return type picks the exit code, 0 to 255, and a possibly-`Undefined` result is refused: [the entry point](../design.md#the-entry-point) |

## Memory

| Entry | Status | In Fahr |
|---|---|---|
| `defrag()` | Pending | Packs all memory, or one arena. [Memory](../design.md#memory) |
| `scatter()` | Pending | How scattered the free memory is, from 0 to 1. [Memory](../design.md#memory) |
| Arenas | Pending | `arena level;`, `alloc<T>(n, level)` and `level.reset()`. [Memory](../design.md#memory) |
| `index<xs>` | Pending | An index that knows its array, and gives `Undefined` once its slot is freed. [Memory](../design.md#memory) |
| Pinning | Pending | `pin(p)` and `unpin(p)`. [Memory](../design.md#memory) |

## Proofs

| Entry | Status | In Fahr |
|---|---|---|
| [`requires`, `ensures`](requires-ensures.md) | Written | A function's contract, part of the grammar. [Loops and contracts](../design.md#loops-and-contracts) |
| [`invariant`, `decreases`](invariant-decreases.md) | Written | What a loop keeps, and what makes a loop or a recursive function end. Part of the grammar. [Loops and contracts](../design.md#loops-and-contracts) |
| `spec` | Pending | A definition, a pure function that runs. [Proofs](../design.md#proofs-in-the-program) |
| `theorem` | Pending | A claim and its proof. [Proofs](../design.md#proofs-in-the-program) |
| `example` | Pending | A checked example. [Proofs](../design.md#proofs-in-the-program) |
| [`assert`](assert.md) | Written | A claim in ordinary code, checked at run time; on failure the run stops with exit code 126. [Proofs](../design.md#proofs-in-the-program) |
| `have`, `by` | Pending | One proof step and what it uses. [Proofs](../design.md#proofs-in-the-program) |

## Project config

| Entry | Status | In Fahr |
|---|---|---|
| [`fahr.config`](fahr-config.md) | Written | Optional instructions for the compiler, at the project's root, listing only what differs from [the defaults](../default.md). [The project config](../design.md#the-project-config) |
| [`recursion`](recursion-config.md) | Written | The statement in `fahr.config` that enables recursion, for every function or those marked `recursive`, in the project or the files listed. Off by default. [Recursion](../design.md#recursion) |
| [`default` in `fahr.config`](default-config.md) | Written | `default channel(1) all;` sets the capacity of `channel()`; `default array[0] all;` the array start, `default round(way) all;` the rounding. [The project config](../design.md#the-project-config) |
| [`express`](express-config.md) | Written | The statement in `fahr.config` that says whether an overflow mode applies after each operation, the default, or once at the end. [Overflow modes](../design.md#overflow-modes) |
| [The order of a function's words](order-config.md) | Written | `order (recursive unbound gc) all;`. [The words in front of a function](../design.md#the-words-in-front-of-a-function) |
| [`access`](access.md) | Written | The block in `fahr.config` stating the paths and addresses a project needs; the host then grants those or fewer |
| [`fileerror`](fileerror.md) | Written | The statement in `fahr.config` that picks how much a refused file access tells the program: `obstruct`, the default, `reveal` or `both` |
| [`cbit`](cbit-config.md) | Written | Swaps `&&`, `\|\|` with `&`, `\|`: `cbit all;`, `cbit file { ... }`, `cbit exclude file { ... }`. [The project config](../design.md#the-project-config) |
| [Memory and library options](memory-config.md) | Written | `memory ngc strict all;` and [`libs { }`](libs-config.md). [Memory](../design.md#memory) |
| [`libs`](libs-config.md) | Written | The block in `fahr.config` that lists dependencies, from a folder or git first, with a lock file. [Packages](../design.md#packages) |
| `modules` | Pending | `modules "./lib", "./vendor";` in `fahr.config`: the folders where modules are looked for, in order. A module in two is a compile error. Needs its page: [modules](../design.md#modules-and-host-calls) |
| [`version`](version-config.md) | Written | `geometry version "1.4.2";`, an exact version. [Packages](../design.md#packages) |
| [`latest`](version-config.md) | Written | The newest version, resolved at `lock` or `build`. [Packages](../design.md#packages) |
| [`first`](version-config.md) | Written | The earliest available version, for compatibility, resolved at `lock` or `build`. [Packages](../design.md#packages) |
| [`lock`](version-config.md) | Written | Resolve `latest` or `first` at `frc update`, and pin it in the lock file. [Packages](../design.md#packages) |
| [`build` in `libs`](libs-config.md) | Written | Resolve `latest` or `first` at every compile, which is not reproducible. [Packages](../design.md#packages) |
| [`package`](package-config.md) | Written | The `fahr.config` block that names a library and its version; `frc pack` reads it, and checks the version against the commit's git tag. [Packages](../design.md#packages) |
| [`publish`](publish-config.md) | Written | The `fahr.config` statement that says what a library's bundle holds; `frc pack` adds it to a registry. [Packages](../design.md#packages) |
| `window`, `draw`, `sound` | Pending | The packages for windows and their events, fahrdraw's drawing, and sound out with mixing. Needs their pages: [windows, drawing and sound](../design.md#windows-drawing-and-sound) |
| [`report`](report-config.md) | Written | `report long;`, the default, or `report short;`: how frc writes errors and warnings. `report short "logs" "frc.log";` also writes them to a log. `--concise` is `report short` for one run. [The compiler and the prover](../design.md#the-compiler-and-the-prover) |
| Hot reload option | Pending | `hot all;` or `hot file { }`. [Language](../design.md#language) |

## Modules

| Entry | Status | In Fahr |
|---|---|---|
| [`.ifahr` files](ifahr.md) | Written | The interface of a module, written by hand and checked against its `.fahr`. A name is public exactly when its `.ifahr` declares it. [modules](../design.md#modules-and-host-calls) |
| [`import`](import.md) | Written | `import geometry;`, found along the paths in `fahr.config`, with dotted names for folders. Names stay qualified, or a list in braces brings some in; no `import *`. [modules](../design.md#modules-and-host-calls) |
| [`as` in an import](import.md) | Written | `import net.http as http;` renames a module; documented with [`import`](import.md). [modules](../design.md#modules-and-host-calls) |
| Host call names | Pending | Custom host calls are named with dots, `"acme.db.query"`, and built-in ones keep their small numbers. Needs its page: [host calls](../design.md#modules-and-host-calls) |

## Threads

| Entry | Status | In Fahr |
|---|---|---|
| [`spawn`](spawn.md) | Written | Starts a thread, its own nanoFahr instance: `thread<panic i64> t = spawn work(41);`. It takes a named function. [threads](../design.md#threads-and-async) |
| [`thread`](thread.md) | Written | `thread<T>`, the handle of a running thread whose function returns `T`. [threads](../design.md#threads-and-async) |
| [`chan`](chan.md) | Written | `chan<T>`, a channel between threads, made by `channel(16)` with its capacity reserved from the grant, or `channel()`, which holds nothing. `send` waits when it is full; `recv` blocks and returns a value. [threads](../design.md#threads-and-async) |
| `shared` | Pending | The type of a block made read-only for good by `share()`, such as `shared u8[]`, and of a channel that carries one, `chan<shared u8[]>`. A write through it is a compile error. Needs its page: [threads](../design.md#threads-and-async) |
| `protocol` | Pending | A channel's protocol, `protocol Job { send i64; recv i64; repeat; }`: who sends what, in which order. The compiler checks every thread follows it, so a program that compiles cannot deadlock on its channels. Needs its page: [threads](../design.md#threads-and-async) |
| [`join`](join.md) | Written | Waits for a thread to end, and gives `result<T, i64>`: what its function returned, or a code, -1 for an undefined failure and 2 and up for documented ones. [threads](../design.md#threads-and-async) |
| [`async`](async.md) | Written | A function that gives a `future<T>`, for I/O inside a thread. It must say `wait` or `err`. [async](../design.md#threads-and-async) |
| [`wait`, `err` on `async`](wait-async.md) | Written | `wait async` holds a throw until that future is awaited; `err async` brings it out at the next `await` of anything. A throw comes out only at an `await`. [async](../design.md#threads-and-async) |
| [`await`](await.md) | Written | Waits for a future; `await all(...)` is deterministic. [async](../design.md#threads-and-async) |
| [`future`](future.md) | Written | `future<T>`, what an `async` call gives. [async](../design.md#threads-and-async) |
| `race`, `select` | Pending | Waiting on whichever of several host I/O futures finishes first, never on a channel's `recv`. A function using one is `nondet`. Needs its page: [async](../design.md#threads-and-async) |
| `nondet` | Pending | Marks a function whose result can depend on timing. It spreads to callers and shows in the trust report. Needs its page: [async](../design.md#threads-and-async) |
| Handing a block over | Pending | Sending a block gives it away, with no copy. [Threads](../design.md#threads-and-async) |

## FahrGPU

| Entry | Status | In Fahr |
|---|---|---|
| `gpu` | Pending | Creating buffers, starting kernels and getting results back. [Language](../design.md#language) |
| `kernel` | Pending | A kernel inside a `lang fahrgpu` block. [Language](../design.md#language) |

## Concepts

| Entry | Status | In Fahr |
|---|---|---|
| [Operator precedence](precedence.md) | Written | Rust-like, so bit operations bind tighter than comparisons: [bit operations](../design.md#bit-operations) |
| [Proof](proof.md) | Written | What the compiler proves by itself. Contracts are under [Proofs](#proofs) |
| [Initial values](initial-values.md) | Written |  |
| [Names](names.md) | Written | `-` may continue a name: [names and returns](../design.md#names-and-returns) |
| [Literals](literals.md) | Written | Character literals, `c"..."` and escapes: [strings](../design.md#strings). Numbers: [number widths](../design.md#number-widths) |
| [Comments](comments.md) | Written |  |
| [Character literals](char-literal.md) | Written | `'a'` is an ASCII character as a `u8`; a code point is written `u32 e = 'é';`. A non-ASCII literal into `u8`/`i8` is a compile error: [strings](../design.md#strings) |
| [Templates](templates.md) | Written | Backticks, with values put in by `${}`: `` `${name} is ${age}` ``, desugaring to joins with `toStr()` |
| [`+` on `str`](string-join.md) | Written | Joins two `str`, and only two `str`: `"a" + 1` is a compile error |
| [Escapes](escapes.md) | Written | `\n`, `\t`, `\"`, `\\`, `\u{1F600}` |
| [Overflow modes](overflow-modes.md) | Written | How a mode is chosen and how an expression follows it. [Overflow modes](../design.md#overflow-modes) |
| Hot reload | Pending | Replacing functions while a program runs. [Language](../design.md#language) |

## Host calls

| Entry | Status | In Fahr |
|---|---|---|
| [`print`](print.md) | Written | Writes bytes to standard output; built-in host call number `1`, taken by a `read` borrow, returning nothing |
| [`scan`](scan.md) | Written | Reads bytes from standard input into an `edit` buffer; built-in host call number `2`, returning how many it read |
| `open` | Pending |  |
| `read` | Pending |  |
| `write` | Pending |  |
| `close` | Pending |  |
| `remove` | Pending |  |
| `nopen` | Pending |  |
| `nread` | Pending |  |
| `nwrite` | Pending |  |
| `nclose` | Pending |  |
| `os` | Pending |  |
| `command` | Pending |  |
| `arg` | Pending |  |
| `env` | Pending |  |
| `time` | Pending |  |
| `sleep` | Pending |  |
| `entropy` | Pending |  |
| `window_open` | Pending |  |
| `window_show` | Pending |  |
| `poll_event` | Pending |  |
| `audio_play` | Pending |  |
