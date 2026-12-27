# Typed bindings: calling Fahr from other languages

**Status: decided 2026-12-27; not built yet.** Each section says what was decided, and the alternatives that were weighed. What is
still open is listed at the end, in [Still open](#still-open).

## The problem

A C program that embeds a Fahr program today uses nanoFahr's VM API, `nanoFahr/hol/vm/rt/nf_vm.h`: `nf_init`, `nf_new`, then it
fills `nf_code` and `nf_mem` by hand, sets `nf_state_of(inst)->pc`, calls `nf_run`, and reads `halt_code`. Nothing says where a
function starts, where its arguments go or how its result comes back. Those are frc's private conventions, and they already differ
from mfc's: mfc passes the first five words in `r1` to `r5`, frc passes every argument on the stack, below the caller's `r14`.

The goal is that a host calls a Fahr function as it calls one of its own:

```c
add_module *m = add_open(&opts);          // one instance, set up once
int64_t r;
fahr_status s = add_add(m, 2, 3, &r);     // r == 5, s == FAHR_OK
```

with the types checked by the host's compiler, every failure a typed value, and the sandbox still in plain view: the instance
reaches only what the host granted it, by name.

A throwaway spike, outside this repository, called a function this way through `libnfvm.a`: the program had one extra entry,
the host set only `pc`, `status` and `fuel` between runs, and the arguments and the result crossed as `hostio` bytes. The same
instance served three calls and then still ran its `main`. That is the design below.

## 1. The calling convention

### 1.1 Which functions can be called

**Decided: the names a module's `.ifahr` declares,** with `frc bind --export add,sub` for a quick try on a file that has none.

| Weighed | What | For | Against |
|---|---|---|---|
| **The `.ifahr`** (chosen) | The names a module's [interface](../../frc/README.md#separate-compilation) declares | It is already the public API: checked against the library, compared by `frc sigdiff`. No new syntax | A single-file program needs an `.ifahr` to be bound |
| A keyword, as `export` | Marked in the source | Visible where the function is written | New syntax, and a second notion of public beside the `.ifahr` |
| Every top-level function | | No work for the author | Exposes helpers; any rename is a break no tool sees |
| A flag alone | | Nothing in the source | The API lives in a build script |

### 1.2 How a call enters the instance

**Decided: one bind entry, which takes the export by number.**

| Weighed | What | For | Against |
|---|---|---|---|
| **One bind entry, export by number** (chosen) | frc adds one entry to the program. It asks the host which export to run and with what, runs it, hands back the result and halts | The host sets only `pc`, `status` and `fuel`. frc's call ABI stays private and free to change. One place for every check | One more indirection per call, a few instructions |
| One entry per export | The manifest gives each export's `pc` | No dispatch | As many entries as exports; nothing else gained |
| The host enters the function itself | It writes the frame below `r14`, sets `r15` to a `halt`, and jumps to the function's label | No extra code | Ties every binding to frc's register and frame layout, which changes with each optimisation; skips every boundary check |
| Only `main` | A selector word in the arguments | Nothing new in frc | Not typed; one function per program |

**Decided: the codes below.** A module to bind has no `main`; the bind form gives it one, which asks the host which export to run. The bound program has two ways
in, and the manifest names the second by its `pc`:

| Entry | Does | Halts with |
|---|---|---|
| start, `pc` 0 | As any program's: `global { }`, the heap and the map seed, then that `main`, which is told there is no export to run | 0: ready |
| bind | The start without its setup: that `main` again, which asks for an export number and its arguments, checks them, calls the function and gives back the result | 1: answered, or 3: no such export |

A function that ends the program, as an `assertive` number that does not fit (126), a list out of memory (125) or threads that all
wait (124), halts with that code instead, so the glue tells the two apart by the code.

### 1.3 Where the arguments and the result go

**Decided: through a binding capability, by `hostio`.**

| Weighed | What | For | Against |
|---|---|---|---|
| **A binding capability** (chosen) | The bind entry calls `hostio` on one capability to pull the export number and the encoded arguments, and again to push the result | The host never writes into the instance's memory: nanoFahr's `hostio` theorems already say the copy lands only in the stated range, and a refused call changes nothing. The same encoding as host calls (1.4). The capability is visible in the file's list, like every other | Arguments are bounded by the instance's `io_cap`; one copy each way |
| A marshalling area | The glue writes the arguments at a fixed address through `nf_mem`, and reads the result from it | No `hostio` | The glue must know frc's memory layout; a bug in it writes anywhere in the instance |
| Registers | `nf_regs` | Fast for two or three numbers | Five words at most; nothing for a `str`, a struct or a list |

The glue's host function serves the binding capability itself and passes every other capability to the handlers the host granted
(section 5). **Decided: its number is 32,** apart from the standard ones and those of files and the network (1 to 12).

### 1.4 The encoding

**Decided: one encoding for both directions,** so that a language's codec serves calls into Fahr and host calls out of it. The
[host-call design](../design.md) already says that only copied values cross a host call, through the I/O buffer; this is their
encoding too.

| Type | Bytes |
|---|---|
| integers to 64 bits, `bool`, `f32`, `f64` | 8, little-endian. Signed types sign-extended, `bool` 0 or 1, floats as their IEEE 754 bits (`f32` widened to `f64` exactly) |
| `i128` to `u256` | 16, 24 or 32, the low word first, as frc keeps them |
| `str` | its length in bytes, 8, then the UTF-8 bytes |
| `T[N]`, `T[]`, `list<T>` | the count, 8, then each element |
| struct | each field in the order written |
| enum, `option<T>`, `result<T, E>` | the case number, 8, then that case's payload |
| a function value | 8: a handle (2.3) |

No padding, no alignment, no pointers. Each side checks every length against what is left of the buffer before it reads.

**Decided: the rest of the encoding, for structs, enums and what a host gives back.**

- **A struct** is its fields one after another, each encoded by its own type, nested structs and arrays included, with nothing
  between them and nothing for its padding in memory.
- **An enum's case number** is the case's place in the enum as written, counting from 0, the number frc keeps as its tag. A case
  given a number of its own, as in `enum Http : u16 { ok = 200 }`, is still known by its place: the number is what `as` gives, not
  what crosses. `option<T>` is `some` 0 and `none` 1, and `result<T, E>` is `ok` 0 and `err` 1. A case with no payload is the case
  number alone.
- **A `str` in a struct, an array or a case's payload** is encoded as one that stands alone, and holds no more than a `str` there can.
  frc gives every such `str` in a program one room, so a host whose answer can hold one makes that room 4088 bytes: each `str` in a
  struct, an array or a payload anywhere in that program then takes 4096 bytes of memory, used or not.
- **An unsigned integer** is zero-extended to the word, and a word whose upper bits do not match is refused, as for a signed one.
- **A range on a field** crosses as the field's type does, and is checked on the way in: a value outside it is refused.
- **What is refused,** on the way in: a length or a count past what is left, a `str` past its room or not UTF-8, a `T[N]` whose count
  is not `N`, a number that does not fit its type, a `bool` that is neither 0 nor 1, a field outside its range, a case number that names no case, and bytes left
  over after the value.

**A host's answer** is the value it gives back, so encoded, whole, in the area the call lends it for its output: one room of 4088 bytes
for every host, which the source does not say. A host that gives back a word as before still answers in `r0`. A host that gives
back anything larger takes no `edit` parameter of its own, as the output area is its answer's.

### 1.5 One instance, many calls

**Decided:** the glue makes the instance once and runs init. Every call after that runs bind on the same instance, so a module's
globals keep their values from one call to the next, as a library's do in any language.

- **Not chosen: a fresh instance per call.** nanoFahr frees instances only all at once, by `nf_clear`, so each call would leak
  an instance until then.
- **With it: `reset`.** After init, the glue keeps a copy of the instance's memory, registers and state; `add_reset(m)` puts
  them back, through the pointers `nf_vm.h` gives. For a host that wants every call to start from the same state.

### 1.6 Errors

Every way a call can end is one value of `fahr_status`, with details in a `fahr_error` the glue keeps:

| The call | Status | Details |
|---|---|---|
| returned a value | `FAHR_OK` | |
| returned `Undefined` where the result type allows it | `FAHR_UNDEFINED` | (see 2.1) |
| threw | `FAHR_THREW` | which type, and the value, decoded |
| was refused at the boundary: an argument out of its range, failing `requires`, too long for its `str`, not UTF-8 | `FAHR_REFUSED` | which parameter, and why |
| ran out of fuel | `FAHR_OUT_OF_FUEL` | can be resumed with more: `add_resume(m, fuel, &r)` |
| called a capability that was not granted | `FAHR_NO_CAPABILITY` | its name and number |
| trapped | `FAHR_TRAP` | which trap, and the `pc` |
| ended the program | `FAHR_ENDED` | the code, as 126 |
| arguments or result larger than `io_cap` | `FAHR_TOO_LARGE` | |
| was made from a host function, or another thread is in the VM | `FAHR_BUSY` | |
| used a module after `fahr_clear` | `FAHR_STALE` | |

A trap or an ending leaves the instance as it was when it stopped; the next call starts from bind again, so globals may be half
written. `reset` (1.5) is the way back to a known state.

**The C signature. Decided: the status comes back and the result goes through a pointer,** as above: every failure has to be
looked at, or at least is in front of the caller.

| Weighed | Form | For | Against |
|---|---|---|---|
| **Status, result by pointer** (chosen) | `fahr_status add_add(m, a, b, int64_t *out)` | Nothing is lost; every other language maps it to its own exceptions, `Result` or `error` | One more argument |
| The value, and a sticky error | `int64_t r = add_add(m, a, b);` then `fahr_ok(m)` | Reads like a call in C | An unchecked failure gives a plausible number |
| Both | the second as a thin layer over the first, generated alongside | Either style | Twice the names |

## 2. Types

### 2.1 What can cross

| Fahr | C | Notes |
|---|---|---|
| `i8` to `i64`, `u8` to `u64`, with any mode or range | `int8_t` to `uint64_t` | The bind entry checks the range, as a Fahr caller would have to prove it |
| `bool` | `bool` | |
| `f32`, `f64` | `float`, `double` | |
| `i128` to `u256` | `fahr_i128` … `fahr_u256`: a struct of little-endian words | |
| `str` | in: `const char *`, `size_t`; out: `fahr_str` | Checked for UTF-8 and against the room frc gave the parameter |
| `T[N]` | `const T *` with `N` known | |
| `read T[]` | `const T *`, `size_t` | |
| `edit T[]`, `edit` struct, `edit str` | `T *`, `size_t` | Copied in, and back out when the call returns |
| `list<T>`, `T` any of these | in: `const T *`, `size_t`; out: `fahr_list_T` | The bind entry builds the list in the instance, and flattens the result |
| struct | a generated C struct with the same fields | Copied field by field; frc's layout in memory stays private |
| enum | a C `enum` for the case and a `union` for the payloads | Each constant is the case's number in the source (below) |
| `option<T>`, `result<T, E>` | generated tagged structs | |
| `T fn(P…)` | `fahr_fn` | A handle, not a C function pointer (2.3) |

**Decided: an enum's C constants are the source's numbers, and the wire carries places.** In C each case is the number the source
gives it, so with `enum Http : u16 { ok = 200, not_found = 404 }` the constant `PREFIX_Http_ok` is 200. A case the source gives no
number (`as` gives `Undefined` for one) is its place from 0, as a C enum with no numbers would have it. What crosses stays the case's
place, as 1.4 says: the glue turns the constant into the place on the way in and the place into the constant on the way out, and a
value that is no case's constant is `FAHR_BAD_INPUT`. An enum two of whose cases would have the same constant that way, as
`{ a = 5, b, c = 1 }` where `b` is 1 by its place, or with a number a C enum constant cannot hold, is refused. The manifest gives
each case both, its `tag` (the place) and its `number` (the constant).

**`Undefined`.** A `panic i64` result can be `Undefined` unless frc can show otherwise, and frc keeps it as the lowest value
(`INT64_MIN` for `i64`). **Decided: such a result is the status `FAHR_UNDEFINED`,** and a result frc shows defined, by a range or
`ensures`, never has it. Not chosen: passing the sentinel through as a number, or an `optional` result type.
For an argument, the parameter's own type decides: a range excludes `Undefined`, and the bind entry refuses it; a plain `panic i64`
takes it, as a Fahr caller could pass it.

**Checks happen inside the instance.** The bind entry checks each argument as frc compiles `assert`: its range, the room of a
`str`, UTF-8, the length of `T[N]`, and the function's `requires`. So the checks are frc's own code, the same for every
language, and a function's [`frc prove`](../../frc/README.md#frc-prove) theorem, which assumes its types and `requires`,
applies to every call that gets past them. A `requires` frc cannot compile, one with `forall` for example, makes the function
not bindable, and frc says so.

### 2.2 Not bindable in v1

**Decided as listed.** frc refuses to bind these and says why, as it refuses what it cannot compile:

- pointers, `ptr<T>`, arenas, `gc` blocks and `map<K, V>`: they are addresses in the instance, and a copy of one means nothing
  outside it. `map` could come later as a list of pairs;
- `chan<T>`, `thread<T>`, `future<T>`, `async` functions, generic functions and `impl` methods (a free function that takes the
  struct can be bound);
- a C function as a Fahr function value: the code a function value points at has to be inside the instance. A host function the
  program can call is a capability (section 5);
- a `requires` frc cannot compile, or a type in 2.1 nested inside one it cannot encode yet.

### 2.3 Memory, ownership and lifetimes

- **The host never holds a pointer into an instance.** Everything that crosses is copied (1.3). A `str` or list given back is
  memory the glue allocated, which the caller frees with `fahr_free`. Not chosen: a caller-given buffer with a length, and
  `FAHR_TOO_LARGE` when it is short.
- **One VM per process.** `nf_init` sets up one heap for every instance, and the VM is not thread safe. The glue's runtime owns
  it: it calls `nf_init` once, with a size from `fahr_init` or a default, and holds one lock around every call, so two threads,
  or Go's goroutines, can use bindings safely, one after the other.
- **`nf_clear` frees every instance at once.** The runtime wraps it as `fahr_clear()`, which raises an epoch; each module
  handle keeps the epoch it was made in, and a call with an old one is `FAHR_STALE` instead of a write into freed memory. This
  holds only if nothing else in the process calls `nf_clear` directly, which the binding's documentation has to say.
- **`add_close(m)`** marks the handle dead. It frees nothing, since nanoFahr cannot free one instance; a host that opens and
  closes modules many times should `reset` instead, or `fahr_clear` and open again.
- **Function values** are a one-word pointer to `[code address, captures…]` in the instance's heap. Given to the host, the word
  goes into a table of roots that frc adds to the bound program as a global, so the collector keeps the block alive; the host
  gets `fahr_fn`, the slot's number, the instance and the epoch. It can pass it back to a function that takes `T fn(P…)`, call
  it through a bind export frc generates for each function type that appears in the interface, and `fahr_fn_release` it.
- **A host function cannot call back in.** `nf_vm.h` gives `NF_API_BUSY` to a host function that calls the API; the glue says
  `FAHR_BUSY`. Callbacks from Fahr to the host are capabilities, and they cannot re-enter the instance that called them.
- **Threads in an exported function** run in the instance's own machine. Those not joined when it returns are dropped, as the
  program's threads are when `main` ends, and the bind entry starts each call with an empty ring. Not chosen: keeping them, to
  run at the next call's first wait.

## 3. The generator: `frc bind`

```
frc bind FILE [--lang c] [-o DIR] [--prefix NAME]
```

**Names. Decided:** each module gets a handle type of its own, `add_module`, so a function of one module cannot be called on another's
instance, and each export is `<module>_<function>`, as `add_add`; `--prefix` puts another word in front. Not chosen: one
`fahr_vm` handle for every module.

It sits with `frc fmt`, `frc test` and `frc doc`, outside the trusted base: what it writes can be wrong, and the instance stays a
sandbox either way. Two parts:

1. **The manifest.** frc bind writes the bind form, as Fahr, from each function's signature and contracts as `frc doc` reads them,
   and frc compiles it, checks and all; a `requires` frc cannot compile, or cannot show from the checks, fails the build, which says
   so. The manifest, as JSON lines, has each export's number, name, parameters with their types, the bytes its arguments take, its
   result and its `requires`; the capabilities the module asks for; and the bind entry's `pc`. What only frc knows, such as the room
   of a `str` and the capabilities each export can reach, comes from a command of the frc binary, as `symbols` is, when the types
   that need it are bound.

   **Decided: frc builds a `str` or `T[]` argument itself.** The frc binary emits the code that takes such an argument from the
   input, checks it (UTF-8 and the room for a `str`, the count for a `T[]`) and lays it out as frc keeps it: a `str` as its length
   and then its bytes, a `T[]` as the address and the count of its elements. Fahr has no expression that makes a `str` from bytes,
   or an array as long as a number known only when the program runs, so the bind form cannot write these in Fahr; built by frc,
   the checks stay frc's own code, and the language does not change. Not chosen: builtins for both in the language, which would
   change the grammar, the semantics in HOL and the reference for every program; and building them in the assembly `frc bind`
   writes, which would put the UTF-8 and room checks outside frc.
2. **The glue, from the manifest.** One emitter per language. For C: `NAME.h`, the types and functions; `NAME.c`, the codecs and
   the bytecode as a C array, so nothing is read from disk at run time; and `fahr_rt.h`/`fahr_rt.c`, the runtime shared by every
   module (the lock, the epoch, the host function, loading the bytecode into an instance), copied once and versioned. The
   manifest is also written out, `NAME.bind.json`, for tools.

**Decided: the emitters are awk,** as `fmt.awk` and `doc.awk` are, reading the manifest's lines; frc's launcher needs nothing
else. Not chosen: Python, which is easier for many languages but is a dependency the launcher does not have today.

**Tests** (`tests/check_bind.py`): for each type in 2.1, a module that takes and gives it, bound and called from C, against what
the same function gives when frc runs it in a program; each status in 1.6 made to happen; every refusal of 2.2; and the codecs fed
random and cut-short buffers, run under the address sanitizer, which must refuse cleanly and never read or write past them.

## 4. Languages

**Decided: C, C++, Rust, Zig, Go, Python, C#, Swift, JavaScript/TypeScript, Java, Ruby, Lua, and HolyC** if it is feasible (it is,
as below). One pull request each, in that order.

### Two C layers

Every language but HolyC sits on the C runtime, which links `libnfvm.a`. The runtime offers two layers, and a language uses one:

| Layer | What | For |
|---|---|---|
| **Typed** | `NAME.h`: a C function per export, C structs, `fahr_status` | languages that read C headers or mirror C types cheaply: C, C++, Rust, Zig, Go, Swift |
| **Bytes** | one function, `fahr_call(m, export, in, in_len, out, out_limit, &out_len)`, and a byte-form host handler, with the encoding of 1.4 done in the language itself | languages whose FFI is easiest with pointers and integers only: Python, C#, Java, Ruby, Lua, JavaScript |

The bytes layer is the binding capability's own form, so it costs nothing extra in C, and it spares each dynamic language from
mirroring C struct layouts in its FFI, which is where such bindings usually break. Each emitter writes the codec in its own
language from the manifest.

| Language | Route | Its form |
|---|---|---|
| **C** | `libnfvm.a`, `nf_vm.h` | the binding itself |
| **C++** | the typed layer | a header: `std::expected` or exceptions, `std::string_view`, a module handle that is RAII |
| **Rust** | the typed layer, `extern "C"` | a safe module: `Result<T, fahr::Error>`, `&str`, `Vec<T>`, `build.rs` linking |
| **Zig** | the typed layer, `@cImport` | the C header as it is, and a few lines of wrapper returning error unions |
| **Go** | the typed layer, cgo | a package returning `(T, error)`; the runtime's lock covers goroutines |
| **Python** | the bytes layer, `ctypes` | a module, `FahrError` subclasses, no compiler at install. Alternative: `cffi` |
| **C#** | the bytes layer, P/Invoke | a class with exceptions; `[UnmanagedCallersOnly]` for host handlers |
| **Swift** | the typed layer, a module map | a struct whose calls `throws` |
| **JavaScript/TypeScript** | the bytes layer, over WebAssembly | a module with `.d.ts` types; below |
| **Java** | the bytes layer, Panama (FFM); below | a class with checked exceptions |
| **Ruby** | the bytes layer, Fiddle; below | a module raising `Fahr::Error` subclasses |
| **Lua** | the bytes layer, a native module through the Lua C API; below | a module whose functions return the result, or `nil` and an error table |
| **HolyC** | its own runtime over `templeos/NfVm.HC`; below | functions returning a status, in HolyC's own classes |

**JavaScript/TypeScript.** No C FFI in a page, so the VM itself has to be WebAssembly. nanoFahr's proved runner, `nfrun.wasm`,
exports only a whole-program `main`, and has no way to run an instance's entry again. **The JavaScript binding ships on the proved
route:** an instance API in `hol/wasm`, an instance made, its entry run again with `pc`, `status` and `fuel` set, and `hostio`
answered by the page, compiled to WebAssembly in the logic as `nfrun.wasm` is. That API is nanoFahr's work, a v1 prerequisite
on nanoFahr, in progress as `nfvm.wasm`, with a theorem for running its entry again. Until it lands, a stopgap may ship, labelled tested and not proved: `web/nf_vm.c`, the C VM of the retired version
that `nfweb.wasm` already is, compiled with the C runtime's bytes layer into a WebAssembly module that exports `fahr_call` and
imports the host handlers, as `nfweb.wasm` imports `nfw_hostio`. Its trust is the web build's: tested on every conformance vector,
not proved. The JavaScript glue is the same over either, so the stopgap is replaced, not rewritten. Node uses the same module.

**Java: Panama (FFM), over JNI.** The foreign function and memory API, final since JDK 22, calls `fahr_call`
through a `MethodHandle`, passes the buffers as `MemorySegment`s, and makes host handlers upcalls, all in Java: no C shim to
compile for each platform, and no JNI conventions to get wrong. Against it: JDK 22 or later. JNI works on any JDK, but needs a
small C library per platform built alongside, with its own reference-handling rules, which is more untrusted C. If an older
JDK matters, JNI can come later as a second route over the same bytes layer.

**Ruby: Fiddle, over the FFI gem.** Fiddle is in Ruby's standard library, so the binding needs no gem with a native
extension to build at install, and the bytes layer needs only what Fiddle does well: pointers, integers, and a closure for the
host handler. The FFI gem has the nicer API for structs and runs on JRuby and TruffleRuby too; it is the choice if those matter,
and the generated code would differ only in its lowest layer.

**Lua: a native module through the Lua C API, over LuaJIT's `ffi`.** The emitter writes a small C file per module
that registers one Lua function per export over the bytes layer, with the codec in Lua or in that C, and is linked with the C
runtime into a module `require` loads. Written to the C API's common part, with the few differences behind macros, it builds for
Lua 5.1 to 5.4 and for LuaJIT, which keeps that C API. `ffi` needs no C compiled for the binding, and is faster on LuaJIT, but
exists only on LuaJIT, not on the Lua most hosts embed; and the C runtime has to be compiled for either, so `ffi` saves little.
Errors come back as `nil` and a table with the status and its details, the usual Lua way, or are raised, as the caller chooses.

### HolyC: feasible, last

TempleOS has no C compiler, no dynamic linking and no C FFI, so nothing above reaches it. What it has is
`nanoFahr/templeos/NfVm.HC`: the same retired C VM, `web/nf_vm.c` with the `.nfb` parser, translated into HolyC by
`templeos/c2hc.py`, with `NfFloat.HC` for floats and `NfRun.HC` as a runner. It runs in TempleOS V5.03 under QEMU, the four
benchmarks end exactly as on macOS, and all 20,571 conformance vectors end in the C VM's state. Tested, not proved.

What a binding needs, and whether it is there:

| Needs | There? |
|---|---|
| making an instance, setting `pc`, `status` and `fuel`, and running it | Yes: the caller lays out `nf_prog` and `nf_state` itself and calls `nf_step` until the status changes, as `NfRun.HC` does |
| a byte-form host function, for the binding capability | Yes: `nf_prog` has `host_io`, a function pointer, and `io_buf`; HolyC calls through function pointers |
| the bytecode in the program | Yes: as a `U8` array in the emitted HolyC, or a file read by `FileRead` |
| the f64 module | Yes: `NfFloat.HC` |
| codecs | Can be emitted: they are byte copies and integer arithmetic, which HolyC does in 64 bits |

So the emitter writes `NAME.HC`, the codecs and one function per export, and `FahrRt.HC`, a small runtime that lays out an
instance on TempleOS's heap and drives `nf_step`, in place of the C runtime. Typed host handlers are HolyC functions. What
differs, and what the emitter has to keep to:

- **No `typedef`, `enum` or block scope.** Structs become classes, case numbers `#define`s, locals go at the top, as `c2hc.py` does.
- **No float arithmetic in the glue.** HolyC's `F64` arithmetic is the x87's and rounds twice; floats cross as their bits, and the
  glue never computes on them. HolyC has no 32-bit float: an `f32` is a `U32` of bits.
- **Precedence and signedness.** HolyC binds `&`, `|` and `^` tighter than `+`, and compares and shifts as unsigned when either side
  is; the emitter parenthesises every operand and casts, as `c2hc.py` does.
- **A `str`** crosses as a pointer and a length, not a NUL-terminated string, since a Fahr `str` can hold a 0.
- **One task, no lock.** TempleOS has no threads in the sense the C runtime's lock is for. `FahrRt.HC` runs one call at a time.

It is tested the way the VM there is, by `templeos/test.sh`'s machinery: a disk with the HolyC and the calls on it, booted under
QEMU, writing results to the serial port, compared with the same calls made from C. That needs the TempleOS ISO and QEMU, so it
is a test run on its own, not on every change. The trust is the TempleOS VM's: the translated C VM, tested and not proved, with
HolyC's compiler trusted, and the HolyC glue untrusted as all glue is. Speed is that of a C interpreter translated into HolyC,
without the prepared interpreter `nf_run` uses.

## 5. Capabilities through the typed API

The sandbox stays visible: nothing is granted by default, and the glue never grants on its own.

- **The manifest lists the capabilities** a module asks for, and for each export the ones it can reach through the functions it
  calls, so a reader of `NAME.h` sees, in a comment by each function, what calling it can touch.
- **Each `host` declaration becomes a typed handler.** For `host i64 query(read str sql, edit u8[] out) = "acme.db.query";`
  the header has `typedef int64_t (*add_query_fn)(void *ctx, const char *sql, size_t sql_len, uint8_t *out, size_t out_len);`,
  and the glue decodes the `hostio` bytes into it. That is the matching C header the host-call design already says frc
  generates.
- **Granting is a step of its own, by name:**

  ```c
  add_options opts = add_defaults();
  add_grant_print(&opts, my_print, NULL);          // capability 1
  add_grant_query(&opts, my_query, db);            // "acme.db.query"
  add_module *m = add_open(&opts);
  ```

  **Decided:** `add_open` succeeds with capabilities missing, and a call that reaches one ends with `FAHR_NO_CAPABILITY`
  naming it, so a host may bind a module and use only the functions it trusts. Not chosen: `add_open` refusing until every
  capability the module lists is granted.
- **The standard hosts** for print, input, entropy, the clocks and arguments (1, 2, 6 to 9) can be offered as ready handlers,
  `fahr_std_print` and the like, still granted one by one. Files and the network keep the path and address rules of their own
  designs.
- **The binding capability (1.3) is always granted** by the glue and serves only the bind entry. It is listed with the rest, so
  a reader of the file sees that it is bound.
- **Fuel is the host's limit,** in `add_options` per call, with `add_resume` to give more. The limits of a native host call, in
  time and bytes, stay the embedder's, as the host-call design says.

## 6. What the proofs cover

Honestly, and in nanoFahr's [TRUST.md](https://github.com/PUtils/nanoFahr/blob/main/TRUST.md)'s terms:

- **Covered.** The instance is nanoFahr's: it reaches only its own memory and the capabilities it was granted, whatever the glue
  does. `nf_run` does what the machine's `run` does: `vm_prep_correct` and `vm_fast_correct` at the level of Pancake, carried to
  the compiled export by the from-C theorems in `hol/capi`, which rest on the two named hypotheses `cake_enter_ok` and
  `cake_sys_enter_ok`, and ask the caller for `lay_ok` and a way back to an entry state. The `hostio` theorems say an argument
  transfer writes only the range the instance asked for, and that a refused one changes nothing.
- **Open: the reset between calls.** Each call writes `pc`, `status` and `fuel` into the instance's control block and then calls
  `nf_run`, which is what `nf_vm.h` allows. `hol/capi` was checked for what that gives:
  - Each `nf_run` on its own is an instance of `nf_pk_run_from_c`, which holds from any machine state whose memory represents a
    running VM state (`cb`) and keeps CakeML's invariant (`cml_inv`). The state with the new `pc` and `fuel` is such a state, if
    the memory still represents it.
  - The theorem that composes calls, `nf_pk_step_drives_run`, asks the caller to re-enter by a path that leaves memory unchanged.
    Writing the control block changes memory, so that theorem does not cover a sequence of bound calls.
  - That the C writes of the three words keep `cb` and `cml_inv` is not proved. It holds by construction, as for every embedder
    that sets fuel before `nf_run`, and the tests exercise it; it is not a guarantee.

  So the claim is per call: given the state the glue sets up, `nf_run` does what `run` does, under the two hypotheses. A
  guarantee across a sequence of calls needs the reset to be shown to keep `cb` and `cml_inv`, or a reset entry in `api.pnk`
  with its own theorem; neither exists.
  - On the JavaScript route the question is answered by `nfvm.wasm` (section 4): its theorem for running the entry again covers the
    reset between calls there, once it lands. The C route's question above stays open.
- **Not covered: the glue is untrusted marshalling.** The C runtime and codecs, and every language's wrapper over them, are host
  code, trusted as any host function is. A bug there can give a function the wrong arguments or report a wrong result, or, being C,
  break the host's own memory; it cannot let the instance out. The tests of section 3 are tests and not proofs.
- **Not covered: what frc adds.** The bind entry, its checks and its decoders are compiled by frc, and nothing relates frc's code to
  [the definition](../../hol/fahrScript.sml) in HOL4 yet, as for any program frc builds. A function's `frc prove` theorem is about
  the definition, and applies to calls that pass the checks of 2.1, if frc compiled both rightly.
- **Not covered: loading.** The glue copies the bytecode and data into the instance itself, as every `nf_vm.h` embedder does today.
  The proved loader is `nfrun.pnk`'s parse, which this path does not use; `nf_file.c` is an unproved copy.
- **A later step:** the C runtime is small and the codecs are regular, which makes them a fair target for a proof in VST, whose
  toolchain nanoFahr already builds against, or for being written in Fahr and run as a sandboxed instance.

## Implementation plan

One pull request each:

1. frc: the bind form (entries, checks, root table) and the manifest command, with tests of the manifest and of calls through a
   small C harness.
2. `frc bind --lang c`: the C emitter and runtime, `tests/check_bind.py`, and a section in `frc/README.md`.
3. Each further language in the order of section 4, each with tests that build and call a module from that language.
4. Typed host handlers (section 5) can land with 2 or after it; the same codec serves both.

## Still open

- **The reset between calls on the C route,** and what the proofs say of a sequence of calls there (section 6).
- **The instance API in `hol/wasm`,** which nanoFahr adds for the JavaScript binding (section 4).
- **Each export's own capabilities.** The header lists those the module asks for; which of them each export can reach needs frc's
  call graph (section 5).
