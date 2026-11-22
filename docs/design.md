# Fahr

**Status: design, 2026-11-22. Nothing here is built.** This page gathers what is already decided about Fahr, which so far is spread
over nanoFahr's and microFahr's pages, and lists what is still open, in the order it needs deciding. Nothing technical blocks
starting. What is missing is a specification, and the first decision below.

Links to nanoFahr go to its `main` branch. Links to microFahr's proof work go to its `pr1nted/prover-in-mfc` branch, where it is.

## What Fahr is

The language above [nanoFahr](https://github.com/PUtils/nanoFahr). It compiles to nanoFahr bytecode, and runs inside its sandbox.
[microFahr](https://github.com/PUtils/microFahr) is its first thin slice, built to find out what real code needs. Fahr adds what
microFahr left out on purpose: `gc` and `ngc`, overflow modes, loops that must end, inline `lang` blocks, hot reload, modules and,
later, threads. ENOUGH!, the planned engine, is to be written in Fahr.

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

Each row links to where it was decided. "Decided, not designed" means the rule is fixed and its details are not.

### Language

| What | Decided | Where |
|---|---|---|
| **Overflow per variable** | Part of the type: `clamp i16 x` stays at its limit, `modulo i16 x` wraps, `panic i16 x` gives `Undefined`, `assertive i16 x` stops with an error, `wassertive i16 x` warns and wraps. An expression follows the mode of where it is written, so `a + b` going into a `clamp` clamps. Only `panic` reserves its lowest value and needs proof before use. Decided, not designed | [roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr) |
| **Loops must end** | A loop not proved to end is a compile error, unless marked `unbound`. A reachable `break` alone is not a reason; a counter moving towards a bound is. Some loops that end will be refused | [roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr) |
| **`lang nano { ... }`** | Inline nanoFahr, as C's `asm volatile`. No optimiser moves or removes it. It declares its registers and the variables it reads and writes. What comes out counts as unproved. No C blocks | [roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr) |
| **`lang fahrgpu { ... }`** | Declares named kernels, not inline code. The program loads and dispatches them through the `gpu` capability. The channel's meaning is sequential, so there is no explicit wait. What comes out is unproved unless Fahr proves the kernel race-free. Proposed in the roadmap, with the kernel text and channel calls in graphics.md | [roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr), [graphics.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/graphics.md#writing-a-kernel) |
| **Hot reload per function** | A function descriptor marks a function that can be replaced while the program runs. A config file can enable it for whole files, or forbid it. New code is checked, then runs as bytecode in the function's slot, in the sandbox. Proving it is required, later. Not a JIT | [roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr) |
| **File extensions** | `.fahr` for Fahr source, `.ifahr` for what a file imports, like a header. `.mfahr` is microFahr's, `.nfahr` nanoFahr's. microFahr does not use `.fahr` | [roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr) |
| **Integer widths** | Stated in the type, `i32`, `i64`. No `int` or `long`. The machine word is 64 bits on every target | [fahr-memory.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/fahr-memory.md#globals) |

### Memory

From [fahr-memory.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/fahr-memory.md). Its status is "proposed": these are
the decisions it records, to be tested against a prototype.

| What | Decided |
|---|---|
| **`gc` or `ngc` on every function** | An unmarked function is a compile error |
| **Two separate questions** | Who frees (`gc` or `ngc`) and who times defragmentation (the programmer or the runtime). All four combinations allowed |
| **Config only restricts** | A file or project can be `ngc` only or `gc` only. It never changes what code means |
| **Nodes** | Runtime, stack, `gc` and `ngc` share the memory the `.nfb` declares, fixed at load |
| **One `global { }` per project** | In any file, run first, top to bottom, each global stating where it lives |
| **Crossing changes authority, not the address** | A value passed between `gc` and `ngc` stays where it is. `slreturn` places a value on the border |
| **Dead pointers give `Undefined`** | A generation in the allocation's header and in the pointer's top bits |
| **Pointer maps, not handles** | So casts between pointers and integers are forbidden, unions holding pointers too, and addresses are not visible |
| **`defrag()`** | The programmer's call, compaction per chunk. Or the runtime decides, from the fragmentation metric, never a clock |
| **Values by default** | A struct in a struct or an array sits inline |

### Proofs in the program

The prover's syntax follows Fahr's: braces, `;`, types before names. It is built in nanoFahr's prover and used by
[`mfc --proofs`](https://github.com/PUtils/microFahr/blob/pr1nted/prover-in-mfc/docs/prover.md), though
[prover.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/prover.md)'s status still says nothing in it is decided.

| Written as | Meaning |
|---|---|
| `spec T name(...) { ... }` | A definition: a pure, total function, which runs |
| `theorem name(params) requires ... ensures ... { ... }` | A claim: the signature is the statement, the body the proof |
| `requires`, `ensures` on a function | Its contract |
| `invariant`, `decreases` on a loop | What stays true, and what gets smaller |
| `have fact by reason;` | One proof step |
| `example { assert ...; }` | A checked example |

No `end`, `qed` or `proof` keyword. HOL4's kernel checks every theorem.

### From microFahr

microFahr's design says everything valid in microFahr should stay valid in Fahr. Whether that holds is
[the first decision](#fahr-and-microfahr). These are what it brings, all in
[its design](https://github.com/PUtils/microFahr/blob/main/docs/design.md) and [reference](https://github.com/PUtils/microFahr/blob/main/docs/reference/README.md):

| What | In microFahr |
|---|---|
| **`Undefined`** | A reserved value, the lowest of each signed type. Signed arithmetic spreads it with `cadd`, `csub` and `cmul`. A value must be proved before a condition, an index, a divisor or a host call: `is Undefined`, `else`, or `skip` |
| **Range types** | `i64 in 0..100`: never `Undefined`, always in range. How a proof crosses a call or goes into memory. Every write is proved |
| **Proof by the compiler** | An index not proved in range, a divisor not proved non-zero, and unsigned arithmetic not proved not to wrap are compile errors. Ranges learnt from C-style `for` and from conditions |
| **`modulo`** | The first overflow mode, on unsigned types |
| **Labels** | `@NAME (value)`, C's `#define` without its trap. No `const`, which may return |
| **Loop invariants** | `invariant` and `decreases` between a loop's condition and its body, checked by HOL4 through `mfc --proofs` |
| **Borrows** | `read` and `edit`, for the call only. Nothing is freed while borrowed |
| **Manual allocation** | `alloc<T>(n)` gives `T[] *` or `Undefined`. A 15-bit generation; a block that reaches the top is retired, not wrapped |
| **No implicit conversions** | `as` is always written. `and`, `or`, `not`; conditions are `bool` |
| **Initial values** | Reading a variable with no value is a compile error |
| **A stack that cannot run out** | Sized from the whole program, as recursion is refused |
| **Hosts** | `host` declarations naming a capability |

## Fahr and microFahr

**Waiting on the user. This is the first decision, and the HOL definition cannot start without it.**

Either Fahr extends microFahr, so that a valid `.mfahr` program is Fahr or close to it, or Fahr starts fresh and takes only ideas.

### Already not quite Fahr

A `.mfahr` file is not valid Fahr as it stands, whichever way this goes:

| microFahr | Fahr |
|---|---|
| Functions have no `gc` or `ngc` | Every function must have one |
| `while (go) { ... }` is allowed | A loop not proved to end is an error |
| `-` continues a name, `my-value` | Not decided |
| Recursion refused | Bounded recursion may return |

So "extends" means: a valid `.mfahr` program becomes Fahr by a small, mechanical change, such as adding `ngc` to each function and a
`decreases` or `unbound` to each loop the compiler cannot see ends. A tool could make the change.

### What carries over

| Work | Extend | Start fresh |
|---|---|---|
| `slice` in HOL4: `i64` with `Undefined`, locals, `if`, `while`, read-only arrays, calls, and `compiled_program_correct` | Becomes the core of Fahr's definition | Ideas only, redone in the new shape |
| `sliceRules`: `while_rule`, `while_terminates`, call rules, `interp` | Kept, extended | Redone |
| `mfc --proofs`: items, invariants, generated loop checks proved with no proof written | Kept, as Fahr's front end grows | Redone |
| The checker's rules: ranges, `Undefined`, borrows | Kept, and stated in HOL as plan step 4 | Redesigned |
| 86 reference pages, checked by `tests/check_reference.py` | Become Fahr's, with pages added | Rewritten |
| Life, the fire, `sum_to`, `count` | Test programs from day one | Ported |
| `mfc` itself, C built with CompCert | A base for Fahr's first compiler, or a second implementation to compare against | Kept for microFahr only |

**The cost of extending:** microFahr's syntax is frozen into Fahr, small mistakes included (see
[syntax to settle](#small-syntax-to-settle)), and Fahr's features have to fit around range types and `Undefined` as microFahr
made them.

**The cost of starting fresh:** the slice is small, so its proofs are cheap to redo now. The larger loss is the checker's rules and
the proof workflow, which were found by writing real programs, and the "valid microFahr stays valid" promise, which microFahr's
design already makes.

**Recommendation: extend,** with the breaks in the table above listed as the only ones, and a tool that applies them. The HOL work
so far is small, but it is the right shape: Fahr's definition is the slice with more in it. Starting fresh is cheap only now, so this
is worth deciding before Fahr's definition is begun.

## Open decisions, in order

Each says what it blocks. The order is the order they block each other.

### 1. Memory

**Blocks:** the HOL definition of values and pointers, the runtime, and threads. From
[fahr-memory.md's open questions](https://github.com/PUtils/nanoFahr/blob/main/docs/design/fahr-memory.md#open-questions).

**1a. A handed-over value that points to other values.** When `gc` hands a tree to `ngc`, do its children go too? The biggest open
question.

| Option | Cost |
|---|---|
| Transfer the whole graph, walking it | Time grows with the graph. Every pointer in it moves authority |
| Only flat values cross without a copy; others are copied | Simple. A large tree costs a copy |
| A graph crosses as its arena: hand over the block that holds it | One authority change. Needs arenas, and a rule that pointers inside stay inside |

**Recommendation:** flat values and arenas cross without a copy, everything else is copied. Handing over an arena is the same
mechanism as handing a block between instances in [threads level 3](https://github.com/PUtils/nanoFahr/blob/main/docs/design/simd-and-threads.md#levels-2-and-3),
so one design serves both.

**1b. Other references to a claimed value** give `Undefined`, maybe far from the transfer. How much the compiler warns. Open;
the compiler already tracks what it proves, so it can at least warn where a claim ends a proof.

**1c. A borrow that outlives its call.** **Recommendation:** none can. Borrows stay second-class, as in microFahr: they cannot be
stored, returned or captured. A value to keep is a pointer, written as one.

**1d. Generation wrap.** **Recommendation:** microFahr's answer, retire a slot whose generation reaches the top. It wastes address
space, not correctness.

**1e. Does "`ngc` only" cover libraries?** fahr-memory.md recommends yes. **Recommendation:** yes.

**1f. Tight loops.** How often a pointer is proved live. Measured, not decided: see fahr-memory.md's "What to measure first".

**1g. Threads.** See 2.

**Also open, smaller:** pointer syntax (microFahr's `T *` and `&`, or fahr-memory.md's deliberate `ptr<T>`); where arenas and
borrows live among the nodes; whether a global's initial value may call a function (**recommendation:** constants only, as
microFahr does); pinning; K&R parameters.

### 2. Threads

**Blocks:** whether memory has to be designed for them now. Nothing is decided; the proposal is
[simd-and-threads.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/simd-and-threads.md#threads).

| Option | For | Against |
|---|---|---|
| None in the first Fahr | Nothing to prove | Engines need parallel work |
| Level 1: each thread an instance, with messages; `recv` blocks, no `try_recv` | Deterministic by Kahn's rule. Each instance has its own nodes, so a collection stops only one | Messages copy, unless level 3 |
| Up to level 3: hand blocks between instances | Cheap messages, parallel loops over split arrays | Memory that changes owner, in the model |
| Level 4: shared memory, with fork and join and locks ordered by fuel | Most like other languages | A new semantics, and atomics outside CompCert's |

**Recommendation:** the first Fahr is sequential within an instance. Threads are instances and messages, level 1, then level 3, with
the hand-over of 1a. Level 4 waits for a real program. Then the memory design needs no thread awareness inside an instance.

### 3. Types beyond microFahr

**Blocks:** the HOL definition past the slice, the standard library, and ENOUGH!.

| Feature | Options | Recommendation |
|---|---|---|
| **Structs** | Exist, inline, as values | Keep. Add struct literals |
| **Methods** | None; `p.length()` as sugar for `length(read p)`; methods inside a struct | The sugar only. No inheritance. It needs nothing new in the definition |
| **Generics** | None, labels for the rest; monomorphised, with constraints; type-erased | Monomorphised, so no pointer hides in a type the compiler cannot see, which pointer maps need. `alloc<T>` and `index<nodes>` already need it. Not first |
| **Error handling** | `Undefined` only; tagged sum types with `match`; exceptions | `Undefined` for arithmetic, and tagged sum types with `match` for results, as graphics.md's `match (gpu.load(scale))` already uses. No exceptions. A tag tells pointer maps where pointers are, so a tagged union is allowed where an untagged one is not |
| **Strings** | Byte arrays, `read u8[]` with its length, and a library; a built-in string type | Bytes and a library. A literal is a `read u8[]`. UTF-8 is the library's |
| **`f32`** | Out of microFahr | In: FahrGPU kernels use it, and nanoFahr specifies `f32` through `f64` |
| **Function values** | None; function pointers; closures | Function pointers first. Closures wait on memory, since they capture |
| **`const`** | Labels only; `const` returns | `const`, typed, with labels kept for code |

### 4. Modules and `.ifahr`

**Blocks:** libraries, separate compilation, and hot reload's "re-check only what changed".

Decided: `.ifahr` is what a file imports, like a header. Open: what is in it, and who writes it.

| Option | For | Against |
|---|---|---|
| Written by hand, checked against the `.fahr` | Like C. The interface is a document | Kept in step by hand |
| Generated from the `.fahr`, checked in | No drift | A change of interface is easy to miss in review |
| No separate file, modules by path | Least to learn | Contradicts the decided extension |

**What the interface must carry** is set by what microFahr gets from seeing the whole program: signatures with range types and
contracts, struct layouts, `gc` or `ngc`, whether a function can free (for "nothing is freed while borrowed"), and its stack depth
(for a stack that cannot run out). A function's proof depends only on the signatures it calls, so an `.ifahr` is also the unit of
proof and of hot reload.

**Recommendation:** written by hand, checked against its `.fahr`, carrying contracts and the facts above. The first compiler still
compiles a whole program from source, as `mfc` does; separate compilation comes later and needs no language change.

### 5. The compiler

**Blocks:** when programs run, and what can be claimed about them.

| Option | For | Against |
|---|---|---|
| Unproved C first, built with CompCert, as `mfc` | Fast to start. microFahr shows it works, and is safe, since a bug cannot escape | Two implementations of the meaning until the proof |
| In HOL4 and built with CakeML from the start | One implementation, and "equivalent to" from day one | Slow. Every language change redoes proofs, while the language is still moving |

Either way the meaning is in HOL from the start, by [the rule](#the-rule). **Recommendation:** unproved C first, tested against an
interpreter derived from the HOL definition, as `interp` in `sliceRules` and nanoFahr's `hol/ref` oracle are. Then microFahr's
proof plan, steps 4 to 7, for Fahr. Whether that C grows out of `mfc` depends on [Fahr and microFahr](#fahr-and-microfahr).

### 6. The prover's place in the language

**Blocks:** the loop rule, since a loop's reason to end is a proof, and the grammar.

| Question | Options | Recommendation |
|---|---|---|
| Are contracts syntax? | Items beside the code, as `mfc` takes them out before lexing; or part of Fahr's grammar | Part of the grammar: `requires`, `ensures`, `invariant`, `decreases`, and `spec`, `theorem`, `example` as items |
| Who proves a loop ends? | The compiler only, for shapes it knows; the prover for the rest | Both. The compiler proves C-style `for` and what it recognises; anything else needs a `decreases`, checked by the prover, or `unbound` |
| Does building need HOL4? | Always; only when a proof changed, with a stored certificate; never, proofs as a separate step | Only when a proof changed. Otherwise a programmer without HOL4 cannot build a program whose loops need the prover |
| Do proved facts drop checks? | No; yes, as prover.md's `count` drops its `Undefined` check | Yes, and the build says which checks were dropped on what |

## Small syntax to settle

None blocks the others, but all must be settled before the grammar is written down.

| Question | Why |
|---|---|
| `ret` or `return` | microFahr uses `ret`. The prover's `spec` functions use `return` |
| `&` and `\|` | microFahr spells `and` and `or` also as `&` and `\|`, and `&` takes an address. Fahr adds bitwise operators, which want both |
| `-` inside names | `my-value` is one name and `a - b` needs spaces. Simple to drop now, not later |
| The overflow mode when none is written | microFahr's plain signed type is `panic`, and its plain unsigned type must be proved not to wrap, which is none of the five modes |
| Mixed modes | The roadmap says an expression follows its destination. microFahr's `modulo` also wraps if either operand is `modulo` |
| Hot reload's descriptor | Its name is not chosen |
| The compiler's name | Not chosen |

## Order

1. **Decide [Fahr and microFahr](#fahr-and-microfahr).** The user's call.
2. **Settle the [small syntax](#small-syntax-to-settle)** and 1c to 1e, which have clear recommendations. Write the grammar of the
   core: microFahr plus `gc` and `ngc`, the overflow modes, loops that must end, and contracts as syntax.
3. **Define that core in HOL4,** starting from `slice`, with an interpreter for tests, and the reference pages as statements about it.
   microFahr's proof plan step 3, for Fahr.
4. **Decide 1a and pointer syntax,** then measure what fahr-memory.md lists first, using `mfc` programs as the workload.
5. **Decide the compiler (5) and the prover's place (6),** then build the first compiler on the core, and compile Life and the fire
   as Fahr.
