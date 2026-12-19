<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>break</code></h1>

*Keywords and statements.*

## Synopsis

```
break;
break outer;
```

## Description

Leaves the loop around it at once. With a name, `break outer;`, it leaves the [named loop](../design.md#named-loops) with that label, which must be a loop this one is inside; a label is written in front of a loop as `outer:`. A `break` is only inside a loop, and `break` on its own, outside any loop, is a compile error. A `break` that can be reached does not, by itself, prove a loop ends: a loop still needs its own reason to end, or `unbound`.

## Example

```fahr
ngc panic i64 main() {
    for (panic i64 i = 0; i < 10; i = i + 1) {
        if (i == 5) {
            break;
        }
    }
    ret 0;
}
```

Result:

```text
exit 0
```

A `break` outside a loop is refused.

```fahr-refused
ngc panic i64 main() {
    break;
    ret 0;
}
```

## In HOL4

The statement is `Break lab`, with `lab` the optional label; `run` of it ends the current block with the signal `Breaks lab`, which the matching loop turns into leaving: see the `fahr` theory in [hol/](../../hol).

## See also

[`continue`](continue.md), [`while`](while.md), [`for`](for.md)
