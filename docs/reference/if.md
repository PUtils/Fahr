<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>if</code>, <code>else</code></h1>

*Keywords and statements.*

## Synopsis

```
if (condition) { } else if (condition) { } else { }
```

## Description

Runs a block when a [`bool`](bool.md) condition holds. The parentheses and braces are required, and the condition must be a `bool`, so `if (1)` is a compile error. What the condition says is proved inside the branch; if a branch always leaves, what must hold to get past it is proved from there on.

## Example

```fahr
ngc panic i64 f() {
    bool ok = 2 > 1;
    if (ok) {
        ret 1;
    } else {
        ret 0;
    }
}
ngc panic i64 main() {
    ret 0;
}
```

Result:

```text
exit 0
```

A number is not a condition.

```fahr-refused
ngc panic i64 main() {
    if (1) {
    }
    ret 0;
}
```

## In HOL4

A statement is `If c a b`; the core's `run` steps into `a` when `c` holds and into `b` otherwise: see the `fahr` theory in [hol/](../../hol).

## See also

[bool](bool.md), [true, false](true-false.md)
