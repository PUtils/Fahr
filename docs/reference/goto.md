<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>goto</code></h1>

*Keywords and statements.*

## Synopsis

```
name:
goto name;
goto name decreases e;
unbound goto name;
```

## Description

A label is written `name:`, and `goto name;` jumps to it. The jump stays within one function, and may go forward or backward.

**A backward `goto` is a loop,** so the rule that a loop must end applies to it: it needs a `decreases e` that the prover checks, or it is marked [`unbound`](unbound.md), or it is refused. Either is written on the `goto` itself.

**Leaving a scope by a `goto`** closes the files and frees the arenas that scope holds, as [`break`](break.md) does. A label that is a loop's name jumps to the loop's start. A jump into a block is allowed, but a jump to code that reads a variable with no value yet is a compile error.

## Example

A forward `goto` leaves a loop.

```fahr
ngc panic i64 main() {
    modulo i64 total = 0;
    for (panic i64 i = 0; i < 10; i = i + 1) {
        total = total + i;
        if (total > 20) { goto stop; }
    }
    stop:
    ret 0;
}
```

Result:

```text
exit 0
```

A backward `goto` is a loop, and ends because `n` decreases.

```fahr
ngc panic i64 main() {
    modulo i64 sum = 0;
    i64 in 0..11 n = 10;
    loop:
    sum = sum + n;
    if (n > 0) {
        n = n - 1;
        goto loop decreases n;
    }
    ret 0;
}
```

Result:

```text
exit 0
```

A backward `goto` with nothing to show it ends is refused.

```fahr-refused
ngc panic i64 main() {
    modulo i64 i = 0;
    again:
    i = i + 1;
    goto again;
}
```

## In HOL4

The `fahr` theory's statements are `Seq`, `If`, `Loop`, `Break`, `Continue` and the rest; `goto` and labels are not among them. A `goto` is not covered by the definition yet.

## See also

[`break`](break.md), [`continue`](continue.md), [`unbound`](unbound.md)
