<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>continue</code></h1>

*Keywords and statements.*

## Synopsis

```
continue;
continue outer;
```

## Description

Skips the rest of this turn and goes on with the loop around it: in a [`for`](for.md), the step runs next, then the condition is tested. With a name, `continue outer;`, it goes on with the [named loop](../design.md#named-loops) with that label, which must be a loop this one is inside. A `continue` is only inside a loop, and on its own, outside any loop, it is a compile error.

## Example

```fahr
ngc panic i64 main() {
    for (panic i64 i = 0; i < 10; i = i + 1) {
        if (i == 5) {
            continue;
        }
    }
    ret 0;
}
```

Result:

```text
exit 0
```

A `continue` outside a loop is refused.

```fahr-refused
ngc panic i64 main() {
    continue;
    ret 0;
}
```

## In HOL4

The statement is `Continue lab`, with `lab` the optional label; `run` of it ends the current block with the signal `Continues lab`, which the matching loop turns into going on to the next turn: see the `fahr` theory in [hol/](../../hol).

## See also

[`break`](break.md), [`while`](while.md), [`for`](for.md)
