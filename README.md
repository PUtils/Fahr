<h1><img src="docs/logo/fahr.svg" alt="Fahr" height="64"></h1>

**Status: designed. The language is decided but for a few questions, its meaning in HOL4 is begun, and the compiler reads it and checks its names and types, but does not compile yet.**

Fahr is the language planned above [nanoFahr](https://github.com/PUtils/nanoFahr), a sandboxed VM proved in HOL4, and above
[microFahr](https://github.com/PUtils/microFahr), its first thin slice. A Fahr program runs inside nanoFahr's sandbox, so a bug in
it or in its compiler can make a wrong program, but not an escape. Its meaning is to be defined in HOL4, and its proofs written next
to its code.

Fahr source files end in `.fahr`, and what a file imports in `.ifahr`.

- [The design](docs/design.md): what is decided, and what is still open.
- [The grammar](docs/grammar.md), checked against its examples and [four programs](examples).
- [frc, the compiler](frc/README.md), written in microFahr: what it does so far.
- [The core's meaning in HOL4](hol/README.md): what is defined and proved so far.
- [The reference map](docs/reference/README.md): the pages Fahr's reference will have.
- [Defaults](docs/default.md): every option of `fahr.config`, and its default.
- [nanoFahr's roadmap](https://github.com/PUtils/nanoFahr/blob/main/docs/roadmap.md#3-above-nanofahr), where most of it was decided.
- [microFahr's design](https://github.com/PUtils/microFahr/blob/main/docs/design.md).
