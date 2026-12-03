<h1><img src="../docs/logo/fahr-mark.svg" alt="" height="32"> frc, the Fahr compiler</h1>

**Status: begun, 2026-12-03. It reads all of Fahr, and checks the names and types of [its core](#what-it-checks). It does not prove ranges or compile yet.**

frc is [written in microFahr](../docs/design.md#the-compiler-and-the-prover) and built with `mfc`, so it runs in nanoFahr's sandbox: a bug in it can read a program wrongly,
but cannot touch anything else on the machine.

```bash
python3 tests/check_frc.py      # builds it, and tests it. mfc is looked for in ../microFahr/build, or where MFC says
frc/frc check examples/life.fahr    # names and types
frc/frc read examples/life.fahr     # only how it is written
frc/frc tree examples/life.fahr     # its tree
frc/frc hol examples/life.fahr      # the program as the definition in HOL4 has it
```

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

## What it checks

The core: the integers from 8 to 64 bits with their modes and ranges, `bool`, arrays, structs, globals, host calls, functions, `if`, `while`, `for`, `ret if`, named loops, `else` and `skip`.
Anything else is refused with "frc cannot compile this yet".

- **Names:** each is declared, means one thing, and is used where it can be.
- **Types:** from the inside of an expression out, and then back in, since an expression [follows its destination](../docs/design.md#overflow-modes). In `clamp i16 c = a + b;` the `+` is done in
  `clamp i16`. Where there is no destination, as in a comparison, both sides need the same mode.
- **Numbers as they are written** are worked out, so `H * W - 1` is one number, and has to fit where it goes.
- **Not yet:** whether an index is inside its array, a value is `Undefined`, unsigned arithmetic wraps or a range is kept; contracts; recursion; whether a variable has a value before it is read;
  and whether a function always gives something back.

| File | What it does |
|---|---|
| [`types.mfahr`](types.mfahr) | Types, and the names a program declares |
| [`exprs.mfahr`](exprs.mfahr) | The types in an expression, and where each part goes |
| [`stmts.mfahr`](stmts.mfahr) | Declarations and statements |
| [`hol.mfahr`](hol.mfahr) | Prints the program in the form of [the definition](../hol/fahrScript.sml), with what each comparison, index and cast works in |

## How it is tested

[`check_frc.py`](../tests/check_frc.py) compares the tree frc makes with the one [`check_grammar.py`](../tests/check_grammar.py) finds, which reads the same rules in a different
way and shows that there is only one reading. It does so for each example in the grammar, each program in [examples](../examples), a list of odd numbers, texts and
signs, and programs made up from the rules at random, some with a token left out, doubled, changed or moved. What the grammar refuses, frc has to refuse. Common
mistakes have a message of their own, and each is checked too, as are 95 small programs with wrong names and types, or right ones that look wrong.

**The definition runs what frc prints.** [`programs.py`](../hol/programs.py) has frc print five programs in HOL4's form, and [a theory](../hol/fahrProgramsScript.sml) runs each by the
definition. Life, the fire, `sum_to` and [`shared.fahr`](../tests/shared.fahr) have to give what microFahr's compiler makes of the same source, byte for byte.
[`own.fahr`](../tests/own.fahr) has what only Fahr has, and checks itself. A wrong type, mode or destination would show there.

## Limits

A million bytes of source, 262,143 tokens and 65,535 different names. A file that is larger is refused, and says so.

## What comes next

1. Ranges and `Undefined`: what microFahr's checker proves, with Fahr's five overflow modes, and what is on the list of what it does not check yet.
2. nanoFahr bytecode, until Life and the fire run, and give what [the definition in HOL4](../hol/README.md) gives.
