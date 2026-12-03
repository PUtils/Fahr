<h1><img src="../docs/logo/fahr-mark.svg" alt="" height="32"> frc, the Fahr compiler</h1>

**Status: begun, 2026-12-03. It reads Fahr, and says where a program's first mistake in writing is. It does not check types or compile yet.**

frc is [written in microFahr](../docs/design.md#the-compiler-and-the-prover) and built with `mfc`, so it runs in nanoFahr's sandbox: a bug in it can read a program wrongly,
but cannot touch anything else on the machine.

```bash
python3 tests/check_frc.py      # builds it, and tests it. mfc is looked for in ../microFahr/build, or where MFC says
frc/frc check examples/life.fahr
frc/frc tree examples/life.fahr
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

## How it is tested

[`check_frc.py`](../tests/check_frc.py) compares the tree frc makes with the one [`check_grammar.py`](../tests/check_grammar.py) finds, which reads the same rules in a different
way and shows that there is only one reading. It does so for each example in the grammar, each program in [examples](../examples), a list of odd numbers, texts and
signs, and programs made up from the rules at random, some with a token left out, doubled, changed or moved. What the grammar refuses, frc has to refuse. Common
mistakes have a message of their own, and each is checked too.

## Limits

A million bytes of source, 262,143 tokens and 65,535 different names. A file that is larger is refused, and says so.

## What comes next

1. Names and types: what each name is, and whether each value fits where it goes.
2. Ranges, modes and contracts: what microFahr's checker proves, with Fahr's five overflow modes.
3. nanoFahr bytecode, until Life and the fire run, and give what [the definition in HOL4](../hol/README.md) gives.
