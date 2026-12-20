<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>ret if</code></h1>

*Keywords and statements.*

## Synopsis

```
ret if (cond) a else b;
ret if (cond) a else if (cond2) b else c;
```

## Description

A conditional return: `ret if (cond) a else b;` leaves the function with `a` when the `bool` `cond` holds, and with `b` otherwise. Both values must be of the function's return type, and only the side chosen is worked out. `return` is a [second spelling](ret.md) of `ret`, valid here too.

**The `else` is required.** A chain with `else if` is allowed, with a warning, as it can be hard to read. Leaving the `else` out, even with [`unbound`](unbound.md) in front, is refused: a function that could reach a `ret if` and meet no branch can come to its end without giving anything back.

## Example

Return the larger of two values.

```fahr
ngc panic i64 main() {
    modulo i64 a = 3;
    modulo i64 b = 7;
    ret if (a > b) a else b;
}
```

Result:

```text
exit 7
```

A chain reads to the right: the first condition that holds gives its value.

```fahr
ngc panic i64 main() {
    modulo i64 x = 95;
    ret if (x > 90) 1 else if (x > 80) 2 else 3;
}
```

Result:

```text
exit 1
```

A `ret if` that leaves out its `else`, even marked `unbound`, is refused.

```fahr-refused
ngc panic i64 f(modulo i64 a) {
    unbound ret if (a > 0) a;
}
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

`ret if (c) a else b;` lowers to an `If` whose two blocks each `Return`: `If c (block [Return k a]) (block [Return k b])` in the `fahr` theory, where `k` is the return type. The condition is worked out, and the matching block ends the function with its value. See the `fahr` theory in [hol/](../../hol).

## See also

[`ret`](ret.md), [`?:` conditional value](conditional.md), [if, else](if.md), [`unbound`](unbound.md)
