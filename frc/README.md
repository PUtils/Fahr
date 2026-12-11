<h1><img src="../docs/logo/fahr-mark.svg" alt="" height="32"> frc, the Fahr compiler</h1>

**Status: begun, 2026-12-03. It reads all of Fahr, and checks and compiles [its core](#what-it-checks). Life and the fire run.**

frc is [written in microFahr](../docs/design.md#the-compiler-and-the-prover) and built with `mfc`, so it runs in nanoFahr's sandbox: a bug in it can read a program wrongly,
but cannot touch anything else on the machine. What it makes is nanoFahr bytecode, which runs in the same sandbox.

```bash
python3 tests/check_frc.py      # builds it, and tests it. mfc is looked for in ../microFahr/build, or where MFC says
frc/frc build examples/life.fahr    # makes a program, ./life. -o says another name
frc/frc check examples/life.fahr    # names, types and proofs
frc/frc prove examples/sum_to.fahr  # has HOL4 prove its contracts. HOLDIR says where HOL4 is
frc/frc asm examples/life.fahr      # its nanoFahr assembly
frc/frc read examples/life.fahr     # only how it is written
frc/frc tree examples/life.fahr     # its tree
frc/frc hol examples/life.fahr      # the program as the definition in HOL4 has it
```

`frc build` takes microFahr's assembler and runner from `../microFahr/build`, or from where `MFAHR` says.

```
a.fahr:1:16: error: this does not say what happens to a number that does not fit: write panic, clamp, modulo, assertive or wassertive in front of i64, or a range after it
```

## How it reads a program

[The grammar](../docs/grammar.md) is the only place where Fahr's syntax is written. [`tables.py`](tables.py) turns its rules into a small program for a parsing machine, and
the machine runs it over the source. The machine keeps its own stacks, since microFahr has no recursion.

| File | What it does |
|---|---|
| [`tables.py`](tables.py) | Writes `tables.mfahr` from the grammar. Where one token of looking ahead decides between two ways to go on, the machine goes one way and never back. That leaves 43 of 2,183 instructions as choices to come back to |
| [`store.mfahr`](store.mfahr) | What the other files share: the sizes, and everything that is kept |
| [`text.mfahr`](text.mfahr) | Writing text out, and messages with a line and a column |
| [`tokens.mfahr`](tokens.mfahr) | The source into tokens, with labels replaced, and which names are types |
| [`parse.mfahr`](parse.mfahr) | The machine, and the tree it makes. A rule with only one part is left out of the tree, and its part stands for it |
| [`main.mfahr`](main.mfahr) | The commands. frc's whole input is on standard input, since microFahr's host has no files: a command, the source's name, and the source |

## `fahr.config`

`frc` reads the [`fahr.config`](../docs/default.md) in the file's folder, or in the nearest folder above it that has one. What it does with each option so far:

| Option | Now |
|---|---|
| `recursion`, `cbit`, `order`, `memory`, `pedantic`, `underentry`, `entry`, `seed` | Done. `entry` matters where it names the file being built. `seed N all` fixes the map hash seed; `seed random all` is the default. Both `strict` and `lazy` refuse the word in the project's own code, as there are no libraries yet |
| `express end`, `default array` other than 0 | Refused, as they change what a program means, and frc does not compile that yet |
| `proof`, `endian`, `hot`, `default channel`, `infi` and `round`, `fetch`, `compatible`, `libs`, `access` | Read, and there is nothing yet that they change |

Each option is stated once. A file with no `main` is built into a program that does nothing, with a warning.

## Recursion

It is off [unless `fahr.config` allows it](../docs/design.md#recursion). Where it is on:

- **`decreases` is proved** at each call back, also between functions that call each other. It can be variables and numbers with `+` and `-`, and `*` by a number, and an argument can also
  be divided, as in `f(n / 2)`.
- **A call back that is the last thing a function does is a jump,** and takes no room, so it can go on for ever in an `unbound` function. It has to be `ret f(x);`, or `f(x);` with nothing
  after it, give back the same type, and have at most five words of arguments, with no struct or array by value, and no variable of its own lent.
- **Any other needs a largest depth,** which comes from the types of the parameters, as `fact(i64 in 0..21 n)` is at most 21 levels. The stack has room for all of them.

## Contracts

frc shows [contracts](../docs/design.md#loops-and-contracts) in the way it shows everything else, from how small and how large each variable can be, and uses only those it has shown.

| Clause | Shown | Used |
|---|---|---|
| `requires` | At each call. Where it is not, the call is refused | From the start of the function |
| `ensures` | Wherever the function gives something back | After a call, as in `a[f(9)] = 1;` with `ensures ret in 0..10`. Not between functions that call each other, as what one ensures rests on the other |
| `invariant` | Before the loop, after each turn and at each `continue` | At the start of each turn, and after the loop if it has no `break` |
| `decreases` | See below | |

- **A clause that works with `Undefined` does not hold.** So `requires n >= 0` also says that `n` is a number.
- **Clauses that need each other** are first all believed, and those that then do not hold are taken out, until the rest hold with nothing but each other.
- **What frc cannot show is a warning,** and is not used. It shows `c >= 0` and `i in 0..a.len`, and not `c <= i`, as it does not compare variables with each other. That is for
  [`frc prove`](#frc-prove). A clause with a call, `forall`, `exists` or `old` is not checked by either yet. The design has the build fail where a contract is not shown, and that waits
  until `frc prove` covers more of the language.

### `frc prove`

```
$ frc/frc prove examples/sum_to.fahr
proved sum_to : it ends, 9 s
proved main : it ends, 0 s
```

`sum_to` says `2 * total == i * (i + 1)` in its loop. HOL4 proves that, with nothing written by hand.

- **What is proved about a function:** run by [the definition](../hol/fahrScript.sml) on any arguments that its types and `requires` allow, it never does what the definition has no
  meaning for, such as an index outside an array, a range not kept or an `Undefined` that is used. Where it ends, its `ensures` hold. It ends, if every loop says what gets smaller or is
  one where frc sees it.
- **How:** frc prints each function in the definition's form, with its contracts as expressions of the same definition. [`fahrProveScript.sml`](../hol/fahrProveScript.sml) has a formula
  that is worked out from a function's statements, and the theorem that a function for which it holds is as above. [`fahrProveLib.sml`](../hol/fahrProveLib.sml) proves the formula, going
  through conditions in the order the program runs, and deciding what it can by arithmetic. It knows sums, products of variables with known ends, and `/` and `%` by a number.
- **What it rests on:** HOL4's kernel and its axioms, the definition, and that frc prints the function it compiles. Each theorem is checked to use no oracle and no axiom of its own.
- **What it covers so far:** functions whose parameters and variables are numbers and `bool`, and calls between them. A function with a struct, an array, a global, a host call, recursion or
  bits is left out, and said to be.
- **What is open** is shown with what is left to prove, as in `c + 2 <= i + 1`. That can be because it is false, because an invariant is missing, or because the arithmetic is too hard.
  `FRC_LIMIT` is how many seconds a function gets, 300 if it is not set.
- **What was proved is used.** It is written to `FILE.proved`, with a checksum of the file and of what `fahr.config` says about it. As long as that is right, `frc check` and `frc build`
  take the contracts of the functions in it as shown, and ask nothing more about them.

### Loops that end

**A loop has to be shown to end, or be `unbound`.** frc sees it in these:

- a `for` that counts to an end that its body does not move;
- one whose condition compares two sums, such as `lo < hi`, where something brings them closer in every turn, nothing takes them apart, and no number wraps or stays where it is.
  That is `i = i + 1`, `i--` or `n = n / 2`, in the body itself and not inside an `if`, and without a `continue`;
- one where the same is so of what is after `decreases`. If it is not, there is a warning, as for the other clauses;
- one that always leaves in its first turn.

## What it checks

The core: the integers from 4 to 256 bits with their modes and ranges, `bool`, arrays, structs, globals, host calls, functions, `if`, `while`, `for`, `ret if`, named loops, `else` and `skip`.
Anything else is refused with "frc cannot compile this yet".

- **Names:** each is declared, means one thing, and is used where it can be.
- **Types:** from the inside of an expression out, and then back in, since an expression [follows its destination](../docs/design.md#overflow-modes). In `clamp i16 c = a + b;` the `+` is done in
  `clamp i16`. Where there is no destination, as in a comparison, both sides need the same mode.
- **Numbers as they are written** are worked out, so `H * W - 1` is one number, and has to fit where it goes.
- **What has to be proved,** by following each function once in the order it runs, with what is known about each variable:
  - an index is inside its array, a divisor is not 0, and a range is kept;
  - a value that is compared, used as an index or given to a host call is not `Undefined`;
  - unsigned arithmetic in `panic` does not go past its type. The other modes say what happens there, and frc knows it: after `a = a + 100;` with `clamp u8 a`, `a` is at least 100;
  - a variable has a value on every way to where it is read, and a function always gives one back;
  - a global that is lent is [not used by its own name](../docs/design.md#a-lent-global), and no call leads back to the same function.
- **Where a proof comes from:** a test such as `if (i in 0..8)`, a counting `for`, a range type, `else` and `skip`, and arithmetic on what is known. A call can change any global, so it ends
  what is known about them.
- **Order:** an expression is worked out from left to right, and the second side of `and` and `or` only where it is needed. So `g + f()` reads `g` before `f` runs.
- **After an `if`,** frc knows what both ways through it say.

| File | What it does |
|---|---|
| [`types.mfahr`](types.mfahr) | Types, and the names a program declares |
| [`exprs.mfahr`](exprs.mfahr) | The types in an expression, and where each part goes |
| [`stmts.mfahr`](stmts.mfahr) | Declarations and statements |
| [`prove.mfahr`](prove.mfahr) | What is proved about variables and expressions |
| [`vows.mfahr`](vows.mfahr) | Contracts, and whether a loop ends |
| [`follow.mfahr`](follow.mfahr) | The same for statements, in the order they run |
| [`config.mfahr`](config.mfahr) | `fahr.config`. Its options for a file become one line of text, which comes with the command |
| [`circle.mfahr`](circle.mfahr) | Recursion: what gets smaller, which calls are jumps, and how deep it goes |
| [`proofs.mfahr`](proofs.mfahr) | Prints functions with their contracts, for `frc prove` |
| [`hol.mfahr`](hol.mfahr) | Prints the program in the form of [the definition](../hol/fahrScript.sml), with what each comparison, index and cast works in |

## The code it writes

The registers, the calls and the way a program is packed are [`mfc`'s](https://github.com/PUtils/microFahr), so a Fahr program runs on the same runner.

- **Where values are.** In a register a number is a whole word, and `Undefined` is the lowest one. In memory each type has its own size, and its own lowest number is
  `Undefined`. A struct's fields are in the order they are written.
- **Each step in its own mode,** as [the definition](../hol/fahrScript.sml) has it. Where frc proved that a number fits, there is no check. `panic` on `i64` is one
  instruction of nanoFahr's. For `clamp`, `assertive`, and ranges that wrap, arithmetic on 64 bits gives the exact result in 128, and a routine puts that in the type.
- **No check on an index or a divisor,** since each is proved. If frc were wrong there, the program could read or write another of its own variables, and not leave the sandbox.
- **Variables and numbers in registers.** The variables, numbers and addresses that a function uses most are kept in the registers it has no other use for. A use in a loop counts as
  8, and in a loop inside it as 64. frc goes through each function until what is kept and what is free agree. Around a call, what is kept is put away.
- **Sums.** Arithmetic on variables where nothing can go past the ends is only a sum, so `((y + 1) * 2 + row - 2) * 1280` is `y * 2560 + row * 1280`. The numbers in an index, as in
  `heat[y + 1][x - 1]`, go into the instruction that reads it, so five neighbours need one address.
- **Comparisons** and the jumps after them are one or two instructions, as `x <= 5` is `x < 6`.
- **The stack is as large as it has to be,** worked out from the calls, and from how deep recursion can go.
- **Not decided yet:** a `wassertive` number wraps and says nothing, and an `assertive` one that does not fit ends the program with code 126, saying nothing.
- **Bits.** `&&`, `||`, `^`, `~`, `<<`, `>>`, `<<|` and `|>>` work on the bits of the type, and `implies` and `iff` on bools. A shift or rotate has to be by less
  than the width, and so does `n` in `x#n`, which frc has to see from a test or a constant. `x##n` wraps `n`. `x#n = v` writes `x with #n = v` back.
- **`i4` and `u4`** are a byte each on their own, and two to a byte in an array, the first in the low half. One in an array has no address, so it is not lent.
- **`i128` to `u256`** are kept in memory, the low word first, and in a register as their address, as a struct is. Arithmetic is exact: both sides are
  made into nine words, which hold any sum, difference or product, and a routine puts the result in the type by its mode. Division goes bit by bit. A shift's
  amount or a bit's number of one of these types is used by its low word, as it is proved to be inside the type.
- **`str`** is a length word and then the UTF-8 bytes, in room that frc works out from the whole program: each variable, parameter, result and part of an expression
  has the most bytes it can hold, and a read of a local counts only what was put in it before, so `s = s + "!"` is fine. What grows in a loop without a bound is refused.
  Every `str` in an array or a struct has the same room, so a program has one size for all of them. `keep()` copies; a function that writes a `str` it is given works on
  its own copy, unless it is lent to edit. The methods are a library written in microFahr, [`lib/str.mfahr`](lib/str.mfahr), whose code is put in frc by
  [`lib/make.py`](lib/make.py), and only what a program uses goes in it. Case and white space are Unicode's, from one table. A template, `` `${a} and ${b}` ``, is read as
  `("" + (a).toStr() + " and " + (b).toStr() + "")`. `c"..."` is an `i8` array ending in 0. `for (T x in e)` walks an array, or the code points of a `str`, and
  `for (edit T x in e)` writes the elements where they are.
- **`switch`** works its value out once and keeps it in the frame, then tries each case's values in turn, and jumps to the body of the first that holds, or to
  `default`. The bodies follow each other, so `fallthrough;` is a jump to the next one, and after the last to the end. A switch that gives a value, as all of what a
  variable is given or of what `ret` gives, leaves each arm's value in the same place. frc proves each case from what was known before the switch, but for what the
  switch writes, and does not yet use which case holds.
- **`enum`** is kept as a struct is: its tag first, as small as the number of cases allows, and then the payload of any case, where the most aligned of
  them can be. Each case is a struct of its payload, and a field with no name is `value`. A case is written short, `circle(2)`, where the value goes to its enum,
  or where only one enum has it, and `Shape.circle(2)` otherwise. `match` tries each arm's tag in turn, and the case inside it, then gives its name the address of
  the payload, which can be read and not written, and tries the guard. Every case has to be named in an arm without a guard. A match that gives a value works as a
  switch does. `c as T` gives the number of a case of an enum whose cases hold nothing, or `Undefined` for a case with none, and a `switch` on such an
  enum compares tags. Not yet: generic enums of a program's own, and a str in a case of one.
- **`option<T>`** and **`result<T, E>`** are enums that frc makes once for each set of types: `some` and `none`, `ok` and `err`. `x?` tests the tag: on
  `none` or `err` the function gives back its own `none`, or an `err` with the same value, and otherwise `x?` is what is in `some` or `ok`. A function that
  uses `?` gives an `option` for an `option`, and a `result` with the same error type for a `result`. All the str inside cases and structs share one length, so
  a str taken out of one and put back in a longer one is refused.
- **`throw`, `try` and `catch`.** `throw Undefined;` is caught by `catch (Undefined)`, which names nothing, and said as `throws(Undefined)`. One word in memory says which type was thrown, or 0, and the value is after it, in room for the largest type thrown.
  A `throw`, and a `?` on an `err`, go straight to the nearest `catch` of the type in the same function, if there is one. Otherwise `throw` writes the word and
  the value and leaves the function, and each call to a function that `throws` tests the word after it: to a `catch` here, or on out. Every type that can be
  thrown has to be caught or said in `throws( )`, and `main` throws nothing. A number thrown goes as the first integer type a `catch` or `throws( )` has.
  frc proves each `catch`, and what comes after the `try`, from what was known before it, but for what the `try` writes.
- **A call's fallback,** `f(x){v}`, gives what is in the `ok` or `some` the call gives, or `v` for an `err` or a `none`, and for a call that can give
  `Undefined`, `v` in its place. A type in front of `v` is the call's own. `f(x){err v}` makes an `option` a `result`, with the `err` `v` for a `none`. Not yet:
  a fallback on a call that throws, or to a function with contracts.
- **Methods.** `impl T { ... }` gives a struct or an enum of the program's own its methods, whose first parameter is `self`, `read self` or `edit self`. Before
  anything is checked, `x.f(a)` becomes `f(x, a)` in the tree, for each name some `impl` has, and the function is found by the type of `x`, so two types can each
  have a method of a name. From there a method is a function. `trait` is a list of headers, and `impl Trait for T` has to give each one, with `T` for `self`.
  A trait is only that for now. Not yet: a method's value that is not in a variable given to `read self`, a trait with type parameters, and `T.f(x)`.
- **Generics.** `struct Pair<A, B>` and `T max<T>(T a, T b)` are copied once for each list of types they are used with, and each copy is checked and
  compiled as if it were written out. A call's types are written, as `max<i64>(a, b)`, or come from its arguments: a parameter of type `T`, `T[]` or
  `G<T, U>` gives them. A bound, as `T : Shape + Named`, refuses a type with no `impl` of the trait at the use. As frc has no recursion, a body that calls
  a copy not made yet is checked again once it is made. Not yet: generic enums and traits, a generic method, an array as a type's argument, and
  generics in HOL4's form.
- **`list<T>`** is three words where its variable is: its first node, its last, and how many there are. A node is the next one, the one before, and the element. Nodes
  are taken from 16 MB after the globals, which a program has only if it uses a list, and one that is let go is kept for the next node of its size. A program that
  runs out ends with 125, saying nothing, which is not decided yet. A list starts as `[a, b]` or `[]`. `push`, `pushFront` and `clear` change it, `insert(i, v)`
  gives `false` and changes nothing if `i` is past the end, and `pop`, `popFront`, `remove(i)` and `get(i)` give an `option`. Each method is a function frc makes
  for each list type, so its arguments are checked and proved as any call's are, and its code is written where it is called. `for (T x in xs)` walks the nodes,
  and nothing in the loop may change how many there are: a call that could, or that is given `xs` to edit, is refused. A generic parameter `list<T>` gives `T`
  its type. A list in a block lets its nodes go when the code leaves the block, as an arena is reset, and a global list keeps them. A list is a value: given by
  value, given back, put in another with `=` or started from another, it is a copy with nodes of its own, and a call's list moves instead. A call that gives
  one back is the value of a declaration, of `=` or of `ret`. A `str` in a node is kept as one in a struct is. A list or a map can be in a struct, an array or another list or map, and is copied and let go
  with what holds it: frc writes a routine for each such type that lets its nodes go, and one that copies them. Not yet: reading such an element out as a
  copy, by `get`, `pop`, `popFront`, `remove` or `for` without `edit`, and lists in HOL4's form.
- **`map<K,V>`** is five words: a list's three, its table of buckets, and the log2 of how many there are. An entry is linked in the order it was put in, so
  `for (K k, V v in m)` walks them in that order, and is in its bucket's chain too. A key is hashed with SipHash-1-3: a word as its eight bytes, and a `str`, which is kept in the entry after the value, as its bytes, and then found by its
  bytes too, and the table starts with 8 buckets and
  doubles when there are more entries than buckets. Entries and tables come from the same memory as a list's nodes. A map starts as `{ k: v, ... }`, or `= 0`
  for none. `for (edit K k, V v in m)` changes each value where it is, and the keys are copies. `set(k, v)` puts a value in or replaces it, `get(k)` and `remove(k)` give an `option`, and `has(k)` a `bool`. A generic parameter `map<K, V>`
  gives `K` and `V` their types. A map lets its entries and table go, and is copied, as a list is. SipHash is keyed from a seed the host writes at the start through its `entropy` capability, so bucketing differs between runs while the order above does not; `seed N all` in `fahr.config` fixes the seed instead. Not yet:
  keys that are not integers of 64 bits or less, `bool` or `str`, `hash(x, method)`, and maps in HOL4's form.
- **Modules.** `import geometry;` brings in `geometry.ifahr`, and `geometry.fahr` if there is one, and `import a.b;` brings in `a/b.ifahr`. The launcher looks for
  them from the folder of `fahr.config`, or of the program if there is none, and gives frc each file after a line of its own, with each module before those
  that import it. Modules that import each other are refused, with the circle. A module's own names are made qualified, so `area` in `geometry` is
  `geometry.area`, and `import net.http as http` and `import geometry { area, Point }` work as [the design](../docs/design.md#modules-and-host-calls) says.
  A name is public exactly when the `.ifahr` declares it, and each name the `.ifahr` declares has to be declared in the `.fahr`, whose declarations are the
  ones compiled. A module with only an `.ifahr`, of host calls and types, is compiled from it. A message names the file it is about. Not yet: a label from
  another module, checking that a declaration in the `.fahr` is the same as the one in the `.ifahr`, the folders that `fahr.config` lists, `fahr.config`
  options for each module's own files, and compiling a module apart.
- **Threads.** `chan<T> c = channel(n)` makes a channel that holds `n` values, and `channel()` one that holds none, so a send waits until its value is
  received. `c.send(v)` waits for room and `c.recv()` for a value. `thread<T> w = spawn f(...)` starts a thread, or `spawn f(...);` one that is not kept,
  and `join(w)` waits for it to end and gives `result<T, i64>`. For now every thread runs in the one machine, and a thread runs until it waits, when the
  next in a ring goes on. A receive always waits, and nothing can ask whether a value is there, so the output never depends on the order threads run in.
  A thread is given only integers, `bool`, floats, channels and threads, by value, and nothing it calls may use a global, so it shares nothing but its
  channels. Channels and threads are blocks in the same memory as a list's nodes, and a thread's stack is the rest of its block, as big as its function needs.
  When every thread waits, none can go on, and the program ends with 124, saying nothing, which is not decided yet. When `main` ends, so does the program.
  Not yet: a thread's own machine, protocols and `c.other()`, sending what is not a word, `share()`, a capacity that is not written there, `spawn` with a
  closure or of a function that throws or is generic, a channel or thread in a struct, an array, a global or given back, `join` giving an `err`, as a panic in
  a thread ends the whole program, letting a thread's memory go, and threads in HOL4's form.
- **`async` and `await`.** A call to an `async` function gives a `future<T>`, kept as `future<T> x = f(...)` or awaited straight away, `await f(...)`.
  The call only puts the future in the queue of its thread. Each `await` runs that queue, the oldest future first, on a stack of the future's own, and then
  takes the value, so nothing runs a future but an await and the output is the same every time. `await all(x, y)` awaits them in the order written and gives
  an array of their values. A future is kept only in a variable of the function that makes it, which awaits it once, in the block it was made in, and one
  never awaited is a compile error. What `wait async` throws comes out where its future is awaited; what `err async` throws, at the next await of anything in
  the function that made it, and again at its own await. An async function that throws says one of the two, and one that does not says neither. Not yet:
  futures of what is not a word, an async function given more than words or throwing what is not a word, an async method, `race` and `select`, `nondet`,
  `sleep`, and I/O that waits, such as `readFileAsync`.
- **Pointers.** `T *` and `ptr<T>` are a word: an address, and from bit 48 the generation of the block it is in. `&x` and `pointer_to(x)` take the address
  of a global or a part of one, whose generation is 0 and which is always alive. `alloc<T>(n)` gives a `T[] *` of `n` elements, or `Undefined` when there is
  no room, and `alloc<T>(n, a)` puts the block in arena `a`. `free(p)` lets a block go, and raises its generation, so every copy of a pointer to it is dead;
  `a.reset()` lets all of an arena's blocks go. An arena is a global, or a variable of a block, which is reset when the code leaves the block by its
  end, `break`, `continue`, `fallthrough` or a way out of the function, or a parameter lent with `edit`. `p == q` and `p != q` say whether two live
  pointers point at the same place; there is no `<`, as addresses are not visible. `pin(p)` and `unpin(p)` mark a block that is not to be moved, and
  `scatter()` gives 1 less the largest free block over all that is free, as an `f64`. `defrag()` slides blocks down over the free ones, and
  `defrag(a)` only those of arena `a`. A block that a word outside the blocks points at stays where it is, as does a pinned one. Each block keeps the
  type of its elements, and for each type alloc is given frc writes where its pointers are, so every pointer in a block to one that moves is changed to
  where it went. Above 64 pointers in an element, or a pointer in an enum, what the block points at stays where it is instead. What moves gets a
  generation above any before it, so a dead pointer stays dead. A function that lends something, or calls one that could defrag, does not. Blocks of `i4` and `u4` hold two elements in a byte. A pointer is followed only from a variable, as `p.x`, `p[i]`, `p.len`, `*p` and `*p = v`, and frc has to
  prove it alive there: tested with `is Undefined`, or made by `alloc` or `&` and not passed by a call since, as a call could free it. Indexes are proved
  inside `p.len` the same way as an array's. A `T[] *` goes to a `T *` only when it has an element. Blocks are powers of two from 64 bytes, in a region
  of their own with a list of each size; when there is no room, the free ones next to each other are merged, and a bit for each 32 bytes says where a
  block starts, so a pointer into a merged block is dead too.
- **`gc`.** In a `gc` function `alloc` gives a block that is collected, and `free` and `reset` are refused. When alloc finds no room, it marks every `gc`
  block that a word points at, from the globals, the nodes of lists, the stack in use and every other block, and lets the rest go. A word points at a
  block only if it has the block's address and generation and the bit says a block starts there; the registers are put away first, as around a call.
  Threads take turns in one machine, so a thread can collect while the others wait; then the first stack is scanned from its top to where it is in use, or all of it from a thread, and the stacks of the
  others are in the nodes of lists. An arena of a block is reset when the code leaves the block, by its end, `break`, `continue`, `goto`, `ret` or a
  throw to a `catch` outside it; a `goto` into an arena's block past where it starts is refused. Not yet: an arena in a struct or given back, a pointer
  to a list, a map or a handle, which waits for lists in globals and structs, and pointers in HOL4's form, so a function that uses one is not proved.
- **Sort.** `sort`, `sortDesc`, `sortStable` and `sortBy` sort an array or a `list<T>` in place, and `sorted`, `sortedStable` and `sortedBy` give a copy as
  the value of a declaration. After what is sorted come, in any order, a method, `desc`, `stable` and `by:` a field of a struct or a function
  `bool f(read T a, read T b)`, true when `a` comes before `b`. frc writes a routine for each kind of sort a program has. An array is sorted in place by
  `bubble`, `insert`, `select` or `quick`, and `sort(xs)` picks `insert` for 16 elements or fewer and `quick` for more, or `insert` when it is to be stable.
  A stable `select` moves the first of those left down one place at a time. A list is sorted by a merge sort that relinks its nodes, which is stable, whatever
  method is named. A `str` is ordered by its bytes. A key that does not fit the method, such as `count` without a range type, is refused. `merge`,
  `radix` (a counting pass for each byte of the key), `count`, `bucket` (a counting pass into a bucket for each element, then `insert`) and a stable
  `quick` (each part copied out before, the same as and after its pivot, in order) take memory as long as the array, and a table. For an array whose
  length frc knows it is in the frame, up to 1 MB, so frc's count of the stack says it is there; otherwise it comes from `alloc`, and when there is none
  the sort throws `Undefined`, caught by `catch (Undefined)`. Not yet: sorting by a function that throws or requires something.
- **An array written out,** `[a, b, c]`, is the value of a declaration, of `=` or of `ret`, and has as many elements as the array. It is put together in the
  frame before the statement. Not yet: one anywhere else, and one inside another.
- **`assert c;`** is tested while the program runs, and one that does not hold stops it with 126, as `assertive` does. frc proves what comes after
  it from `c`.
- **`bitSize(x)`, `byteSize(x)` and `byteBits()`** are numbers frc works out, for a value of an integer, a `bool`, or an array of them, packed as it
  is kept. Not yet: a type in the parentheses, which the grammar has no form for, and the size of a struct, an enum or a `str`.
- **`x as bits T`** reads the bits of an integer, a float, or an array of them as another integer or float of the same `bitSize`, with the sign or zeros above them. An
  array reads in the machine's byte order, so `u8[4] as bits u32` is the four bytes least-significant first. A `panic` type can get its reserved value, which has to be
  proved away before use. Not yet: a struct, and reading into an array.
- **`f32` and `f64`** use nanoFahr's float instructions. An `f32` is worked out in `f64` and rounded once to `f32`, which gives the same for `+`, `-`, `*` and `/`.
  A float written in the program is its digits as a whole number, times or over a power of ten, both held exactly, so the one operation rounds it once. Up to
  2^53 and 10^22 for `f64`, and 2^24 and 10^10 for `f32`. An integer as `f32` keeps the bits under 2^11 as one, so it is rounded once too, and a
  `panic` integer's `Undefined` is NaN. `round(x, way)` takes the whole part with `ftoi`, the fraction exactly, and adds or takes one by the way; a NaN, or what
  `i64` cannot hold, is `Undefined`. `%` is C's `fmod`, exact, as musl works it out on the bits as whole numbers. A float is not refined by what the program tests. `round` gives what it goes to, when it is the whole value: a float, whole and with the sign of 0 kept, or an integer of 64 bits or fewer in any mode, where NaN is 0 in `clamp` and `modulo`, an infinity is the end it is past in `clamp` and 0 in `modulo`, and a float past 2^63, whole already, is wrapped or clamped exactly. Elsewhere it is `panic i64`. Not yet: `f16` and the other widths, and
  a float written with more digits than these.
- **`over(x, mode);`** gives a variable, a field such as `over(p.x, modulo)`, or every integer in an array, another mode in the code written from
  there to the end of its block, and the declared one again after it. A field over reaches that field of that variable alone. Not yet: a whole `lazy struct`.
- **`goto name;`** jumps to `name:` anywhere in the function. A loop's name is a label too, so `goto` to it starts the loop over, a `for` with its
  first statement. One back says `unbound`, or `decreases` and what gets smaller, which frc does not prove yet. frc knows nothing at a label of what the function writes.
- **`crypt { }`** is refused until nanoFahr has a runtime for fully homomorphic encryption.
- **`reverse(key) { }`** ships the code inside it encrypted, and the VM decrypts it as it runs: it is refused until nanoFahr has a decrypting runtime. Its design is [reverse.md](../docs/reverse.md).
- **Not yet:** an index of `i128` to `u256`, a range or an array length past 2 to the 61, lending one `i4` or `u4` of an array or a host an array of them or of
  `i128` to `u256`, `with` on a number that has a range, a `main` with parameters or one that gives back `i128` to `u256`, and lending a host a `bool` to edit.

| File | What it does |
|---|---|
| [`emit.mfahr`](emit.mfahr) | Single instructions, where things are in memory, and the routines that some operations call |
| [`gen.mfahr`](gen.mfahr) | Expressions, places and calls |
| [`wide.mfahr`](wide.mfahr) | `i128` to `u256`: their arithmetic, bits and casts, and the routines for them |
| [`code.mfahr`](code.mfahr) | Statements, functions and the whole program. It is gone through twice: first to see how much room everything takes, then to write it |
| [`strs.mfahr`](strs.mfahr) | `str`: text in quotes, the methods' types, what has to be proved of them, `keep()`, and how long each `str` can be |
| [`strgen.mfahr`](strgen.mfahr) | The code for `str`, and the calls to the library |
| [`lists.mfahr`](lists.mfahr) | `list<T>`: its type, its methods, a loop over it, their code, and the routines for its nodes |
| [`maps.mfahr`](maps.mfahr) | `map<K,V>`: its type, its methods, a loop over it, their code, SipHash-1-3, and the routines for its table |
| [`threads.mfahr`](threads.mfahr) | Channels and threads: their types, `spawn`, `send`, `recv` and `join`, and the routines that run the threads in turn |
| [`futures.mfahr`](futures.mfahr) | `async`, `await` and `future<T>`: the checks, the queue each thread runs at an await, and where what is thrown comes out |
| [`pointers.mfahr`](pointers.mfahr) | Pointers, `alloc`, `free` and arenas: their types, what proves a pointer alive, and the routines that make, free, merge, collect and pack blocks |
| [`modules.mfahr`](modules.mfahr) | The files of a program and its modules, made one program, with each module's names qualified and only public ones used |
| [`strcode.mfahr`](strcode.mfahr) | The library, as `lib/make.py` writes it. Not to be changed by hand |

## How it is tested

[`check_frc.py`](../tests/check_frc.py) compares the tree frc makes with the one [`check_grammar.py`](../tests/check_grammar.py) finds, which reads the same rules in a different
way and shows that there is only one reading. It does so for each example in the grammar, each program in [examples](../examples), a list of odd numbers, texts and
signs, and programs made up from the rules at random, some with a token left out, doubled, changed or moved. What the grammar refuses, frc has to refuse. Common
mistakes have a message of their own, and each is checked too, as are 305 small programs about names and types, 63 about proofs, and 103 about contracts and loops, wrong ones and right ones that look wrong, and 73 about `fahr.config` and recursion.

**The definition runs what frc prints.** [`programs.py`](../hol/programs.py) has frc print five programs in HOL4's form, and [a theory](../hol/fahrProgramsScript.sml) runs each by the
definition. Life, the fire, `sum_to` and [`shared.fahr`](../tests/shared.fahr) have to give what microFahr's compiler makes of the same source, byte for byte.
[`own.fahr`](../tests/own.fahr) has what only Fahr has, and checks itself. A wrong type, mode or destination would show there.

**What frc takes must never go wrong.** [`check_proofs.py`](../tests/check_proofs.py) makes up programs full of tests, loops, contracts, indexes, and calls that change what was tested. Where frc
refuses a statement, it is taken out, until frc takes the program. The program is then run by the definition, as [`run_hol.py`](../tests/run_hol.py) has it in Python, with values at the
ends of their types, and must never do what the definition has no meaning for. This is a test and not a proof.

**The code does what the definition says.** [`check_code.py`](../tests/check_code.py) compiles each operation, cast and comparison, in each mode, on each integer type and on
ranges, and runs it with numbers at the ends of the types and past them. It does the same with the made-up programs, which print what their functions give back and what is in
their variables, and with [`structs.fahr`](../tests/structs.fahr) and [`kept.fahr`](../tests/kept.fahr), about what is kept in registers. Programs of `str` methods on
characters whose case and white space are not simple, and [`strs.fahr`](../tests/strs.fahr), are run the same way, and [`each.fahr`](../tests/each.fahr), [`pointers.fahr`](../tests/pointers.fahr), [`gc.fahr`](../tests/gc.fahr) and [`defrag.fahr`](../tests/defrag.fahr) have to print what they should.
`lib/make.py --test` runs the library on thousands of calls and compares each with Python. All has to be what the definition gives, as `run_hol.py` has it. Life, `shared.fahr` and 30 frames of the fire
have to be what `mfc` makes of them. These are tests and not proofs, and nothing relates the code to the definition in HOL4 yet.

**HOL4 proves what is right, and nothing else.** [`check_prove.py`](../tests/check_prove.py) runs `frc prove` on [`prove.fahr`](../tests/prove.fahr) and two examples, where it has to prove
every function, and on [`prove_bad.fahr`](../tests/prove_bad.fahr), whose functions do not do what they say, go past a range, call what they may not or do not end.

**microFahr's checker, on microFahr's tests.** [`against_mfc.py`](../tests/against_mfc.py) turns microFahr's 340 or so checker tests and reference examples into Fahr, and frc has to take
what microFahr takes and refuse what it refuses, but for a list of differences that are meant.

## Limits

A million bytes of source, 262,143 tokens and 65,535 different names. A file that is larger is refused, and says so.

## How fast it is

60 frames of [the fire](../examples/fire.fahr), 320 by 200, without its window, in processor time on an M1 Pro, 2026-12-03:

| | nanoFahr's first interpreter | Its [prepared interpreter](https://github.com/PUtils/nanoFahr/blob/main/docs/design/speed.md) |
|---|---|---|
| `mfc` | 24.6 s | 6.7 s |
| frc before it kept anything in registers | 17.7 s | |
| frc | 5.6 s | 0.66 s |

The last is 11 ms a frame. microFahr's runner has to be built with the prepared interpreter, which nanoFahr has had since 2026-11-25.

## What comes next

1. What the language has and frc does not compile yet, listed as "Not yet" above, before it is proved.
2. Then each is proved, one at a time: its meaning in [the definition](../hol/README.md), `frc prove` for it, and the code against the definition.
