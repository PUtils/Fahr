<h1><img src="docs/logo/fahr.svg" alt="Fahr" height="64"></h1>

> **Work in progress — not finished.** Fahr is under active development: its syntax, standard library, and proofs are still changing, there are known gaps, and it is not ready for production use. It is public so the work can be followed and built on as it develops, not because it is complete.

Fahr is a systems language that compiles to the [nanoFahr](https://github.com/PUtils/nanoFahr) bytecode VM and runs inside its sandbox, so a bug in a program or in its compiler can make a wrong program, but not an escape.

Fahr is formally proven where it matters most. The core virtual machine and its Arm64 and x86-64 native backends are machine-checked in HOL4, and each proved track embeds a build-time no-cheat gate: the theory cannot build unless it is free of cheats, axioms, and non-`DISK_THM` oracles. The rest of the toolchain — further compiler passes and the other backends — is built on that proven core and tested against it, with machine-checked proofs landing release by release. Homomorphic lowering has no cheats or axioms and a continuous gate is being added, and is machine-checked relative to standard TFHE cryptographic assumptions. Throughout, "proven" means machine-checked; where something is tested but not yet proved, it says so.

## Quick look

A range type carries a fact the compiler uses: `i` is known to be in `0..10`, so the array access below is proved in bounds and compiled with no run-time check.

```fahr
// The index is an i64 known to be in 0..10, so the compiler proves the
// array access is in bounds and emits no run-time check.
ngc panic i64 get(read panic i64[10] xs, i64 in 0..10 i) {
    ret xs[i];
}

ngc panic i64 main() {
    panic i64[10] xs = 0;
    xs[3] = 42;
    ret get(xs, 3);
}
```

Build it, run it, or just check it:

```bash
frc/frc build get.fahr    # makes a program, ./get
./get                     # runs it
frc/frc check get.fahr    # names, types and proofs, without building
```

See [Getting started](docs/getting-started.md) for the full setup, and [frc, the compiler](frc/README.md) for every command.

## What's proven, and what's tested

"Proven" means machine-checked in HOL4. The gate that enforces it lives in the build itself: a proved theory does not build at all if it still contains a cheat, an axiom, or a non-`DISK_THM` oracle. (GitHub CI here covers GPU conformance, not these proofs.)

**Machine-checked, with a build-time no-cheat gate.** Each of these embeds the gate above — no cheats, axioms, or non-`DISK_THM` oracles.

- nanoFahr's core VM: its semantics are proved in HOL4.
- The Arm64 native runner: `nfrun_compiled_correct` holds of the actual emitted machine code.
- The x86-64 backend (Backend B): the emitted code is proved against the target's L3 hardware model.

**Implemented and tested against the proven core, proofs landing incrementally.** The frc compiler front-end and the passes beyond the proved subset, and the further backends marked direct/tested, are built on the proven core and checked against it by the test suite, not yet proved. Per-target tiers are listed by `frc version`, which reads them from nanoFahr's [`backends.txt`](https://github.com/PUtils/nanoFahr/blob/main/backends.txt) portability table.

**Homomorphic encryption (FHE).** The homomorphic lowering has no cheats or axioms and a continuous gate is being added, and is machine-checked relative to standard TFHE cryptographic assumptions. It is not in the same embedded-gate tier as the core and the native backends.

## What's in this release

- The proven core VM, nanoFahr, with its semantics machine-checked in HOL4.
- frc, the compiler and language reference, written in microFahr.
- microFahr: the bootstrap compiler `mfc` and its host runner `mfrun`.
- Capability surface: stdout/stdin, window, entropy, clocks, args, and files.
- Standard library: lists and maps, modules, strings, threads and async, file I/O, pointers and arenas, and sorting.
- Native backends: Arm64, and x86-64 (Backend B).
- FHE: homomorphic lowering, with the proof status described above.
- GPU conformance passing on NVIDIA and Apple M1.
- The reference: a page for every keyword, type, operator and host call.

## Known boundaries, and what comes next

These are boundaries of this release, not defects:

- More native backends: Thumb, MIPS64, RISC-V 32/64, Silver, 32-bit, and SIMD.
- A network capability.
- `q64` rationals: currently trap as an unsupported module on native backends.
- Wider GPU coverage: AMD and Intel are in progress.
- The decrypting `reverse(){}` runtime.
- Remaining proof coverage, landing incrementally.
- Post-quantum FHE is deferred; the scheme is already lattice-based.

## Getting started

New here? [docs/getting-started.md](docs/getting-started.md) walks through the toolchain, the three repositories, and building and running a first program.

## Links

- [The design](docs/design.md): what is decided, and what is still open.
- [The grammar](docs/grammar.md), checked against its examples and the programs in [examples](examples).
- [frc, the compiler](frc/README.md): what it compiles, and how to run it.
- [The core's meaning in HOL4](hol/README.md): what is defined and proved.
- [The reference](docs/reference/README.md): a page for every keyword, type, operator and host call.
- [Defaults](docs/default.md): every option of `fahr.config`, and its default.
- [nanoFahr](https://github.com/PUtils/nanoFahr), the sandboxed VM, and [microFahr](https://github.com/PUtils/microFahr), its first thin slice.
