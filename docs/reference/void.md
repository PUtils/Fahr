<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>void</code> no value</h1>

*Types.*

## Synopsis

```
ngc void name(params) { ... }
host void name(params) = number;
```

## Description

The type of a call that returns no value. A function written `void` runs for its effect and gives nothing back, so its result cannot be read or assigned. A built-in [host call](../design.md#modules-and-host-calls) such as `print` is declared `void`. A `void` function may end with a bare `ret;`, or by reaching the end of its body.

A `void` call is a statement, not a value: `panic i64 x = print("a");` is a compile error, because there is nothing to put in `x`.

## Example

```fahr
host void print(read str text) = 1;
ngc void greet(read str who) {
    print(`hello, ${who}\n`);
}
ngc panic i64 main() {
    greet("world");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
hello, world
```

A `void` call gives nothing, so it cannot be assigned.

```fahr-refused
host void print(read str text) = 1;
ngc panic i64 main() {
    panic i64 x = print("a");
    ret 0;
}
```

## In HOL4

The `fahr` theory has no `void` among the `kind` constructors. A function's return type is a `kind option`, and a `void` function's is `NONE`; its return statement is the constructor `ReturnVoid`, and running it gives the signal `Returns NONE`: see the `fahr` theory in [hol/](../../hol).

## See also

[`ret`](ret.md), [`gc`, `ngc`](gc-ngc.md), [`str`](str.md)
