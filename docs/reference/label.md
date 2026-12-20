<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Labels, <code>@</code></h1>

*Keywords and statements.*

## Synopsis

```
@NAME (value)
```

## Description

A label is a named compile-time constant, C's `#define` without its traps: `@NAME (value)` binds `NAME` to a value worked out at compile time, and the name stands for that value wherever it is used. The parentheses are required, and the value may be any constant expression, a number or a [`str`](str.md). A label is written outside any function.

**The name is used without its `@`.** The `@` marks the definition only; at a use, `NAME` is written plainly, and `@NAME` there is read as a second definition and refused as already defined.

A label is local to its file, unless the module's `.ifahr` declares it; it is then used qualified or brought in by name, like any other name. This is Fahr's only way to name a constant: there is no [`const`](const.md).

## Example

A numeric label, used by its name.

```fahr
host void print(read str text) = 1;
@MAX (100)
ngc panic i64 main() {
    modulo i64 n = MAX;
    print(`${n}\n`);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
100
```

The value needs its parentheses: a label without them is refused.

```fahr-refused
@MAX 100
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

A label is substituted before the `fahr` theory's form: at every use the compiler puts the value in place, so `@MAX (100)` leaves only `Const 100` where `MAX` was read. The label itself is not a construct in the theory. See the `fahr` theory in [hol/](../../hol).

## See also

[`const`](const.md), [`str`](str.md)
