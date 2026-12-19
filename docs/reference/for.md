<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>for</code></h1>

*Keywords and statements.*

## Synopsis

```
for (init; condition; step) { }
for (init; condition; step) invariant e decreases e { }
```

## Description

Runs a block with a setup, a [`bool`](bool.md) condition tested before each turn, and a step run after each turn. The setup may declare a loop variable, which lives only for the loop. Any of the three parts may be left empty.

Like [`while`](while.md), a `for` must be proved to end. A C-style `for` that counts a variable towards a fixed bound by a constant step is recognised as ending on its own, so it needs no `decreases`; any other shape states one, or is written `unbound`. `invariant` and `decreases` clauses go between the header and the block.

## Example

```fahr
ngc panic i64 main() {
    for (panic i64 i = 0; i < 3; i = i + 1) {
    }
    ret 0;
}
```

Result:

```text
exit 0
```

## In HOL4

The statement is `Loop name c step body`, shared with [`while`](while.md): the header's step becomes `step`, which `run` runs after each turn of `body`, and the condition becomes `c`, tested before each turn: see the `fahr` theory in [hol/](../../hol).

## See also

[`while`](while.md), [`break`](break.md), [`continue`](continue.md)
