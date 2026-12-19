<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>while</code></h1>

*Keywords and statements.*

## Synopsis

```
while (condition) { }
while (condition) invariant e decreases e { }
unbound while (condition) { }
```

## Description

Runs a block again and again while a [`bool`](bool.md) condition holds. The parentheses and braces are required, and the condition must be a `bool`.

A loop must be proved to end, or it is a compile error. A `while` ends when something gets smaller with each turn and cannot go below a bound; this is stated with a `decreases` clause, written between the condition and the block, giving a value that falls each turn. An `invariant` clause, in the same place, states what stays true at the top of every turn. A loop that is meant to run forever is written `unbound` in front, and then needs no proof.

## Example

```fahr
ngc panic i64 main() {
    modulo i64 n = 5;
    while (n > 0) decreases n {
        n = n - 1;
    }
    ret 0;
}
```

Result:

```text
exit 0
```

A loop that runs forever must say so with `unbound`.

```fahr
ngc panic i64 main() {
    unbound while (true) {
        break;
    }
    ret 0;
}
```

Result:

```text
exit 0
```

A loop with nothing to show it ends is refused.

```fahr-refused
ngc panic i64 main() {
    while (true) {
    }
    ret 0;
}
```

## In HOL4

The statement is `Loop name c step body`, shared with [`for`](for.md); `run` works out the condition `c`, and while it holds runs `body` and then `step`, one turn at a time, until it is false: see the `fahr` theory in [hol/](../../hol).

## See also

[`for`](for.md), [`break`](break.md), [`continue`](continue.md), [if, else](if.md)
