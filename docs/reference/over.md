<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>over</code></h1>

*Overflow modes.*

## Synopsis

```
over(name, mode);
```

## Description

Changes the [overflow mode](../design.md#overflow-modes) of a variable or field for the rest of its scope. The `mode` is one of [`modulo`](modulo.md), [`clamp`](clamp.md), [`panic`](panic.md), [`assertive`](assertive.md) or [`wassertive`](wassertive.md). `over` is a statement with no value, and a keyword, so no function may be named `over`.

- **It lasts to the end of its block,** from its own line on. After the block the name has its declared mode again, so the mode at every line is known at compile time and paths never disagree after an `if`.
- **Only the scope's own code changes.** The new mode applies to arithmetic written there; a function called from the scope uses the mode its author declared.
- **It takes any variable or field,** including an array, where the mode applies to every element. A whole struct is refused unless it is declared `lazy`; otherwise its fields are named one at a time, `over(p.x, modulo)`. The mode must be an integer's: `over` on a `f64` is refused.

## Example

A value that clamps by its declared mode, then wraps under `over(x, modulo)`.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    clamp i16 x = 30000;
    x = x + 10000;
    print(`${x}\n`);
    over(x, modulo);
    x = 30000;
    x = x + 10000;
    print(`${x}\n`);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
32767
-25536
```

`over` is for an integer: on a `f64` it is refused.

```fahr-refused
ngc panic i64 main() {
    f64 x = 0.0;
    over(x, modulo);
    ret 0;
}
```

## In HOL4

`over` is not covered by the `fahr` theory's definition yet: `frc hol` reports it, with `assert`, `throw` and `goto`, as not yet expressed in the theory's form. The page will state the theory fact once the definition covers it. See the `fahr` theory in [hol/](../../hol).

## See also

[`modulo`](modulo.md), [`clamp`](clamp.md), [`panic`](panic.md), [`assertive`](assertive.md), [`wassertive`](wassertive.md)
