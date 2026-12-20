<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>global</code></h1>

*Keywords and statements.*

## Synopsis

```
global {
    gc  type name = value;
    ngc type name = value;
}
```

## Description

Declares one or more global bindings, in a `global { }` block outside any function. A global lives for the whole run, and every function sees it by its name, so it is how state is shared between functions. Each global states where it lives, [`gc` or `ngc`](gc-ngc.md), as its own words in front; a global with neither is a compile error. Its type carries an [overflow mode](../design.md#overflow-modes) like any other, and its initial value is a constant, worked out at compile time.

While a global is lent to a function with [`read`](read.md) or [`edit`](edit.md), its own name is restricted inside that function and everything it calls, so nothing changes it behind a function's back: see [a lent global](../design.md#a-lent-global).

## Example

A global counter, written by one function and read by another.

```fahr
host void print(read str text) = 1;
global { ngc modulo i64 counter = 0; }
ngc void bump() {
    counter = counter + 1;
}
ngc panic i64 main() {
    bump();
    bump();
    bump();
    print(`${counter}\n`);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
3
```

A global without `gc` or `ngc` is refused.

```fahr-refused
global { modulo i64 counter = 0; }
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

The globals are a list `(name, kind, initial)` in the `fahr` theory, each with its kind and an optional initial expression; the counter above is `[("counter", Int (ty Modulo I64), SOME (Const 0))]`. A `Var (Global "counter")` reads one and a `Store (Global "counter")` writes it. See the `fahr` theory in [hol/](../../hol).

## See also

[`gc`, `ngc`](gc-ngc.md), [`read`](read.md), [`edit`](edit.md)
