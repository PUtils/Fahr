<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>true</code>, <code>false</code></h1>

*Keywords and statements.*

## Synopsis

```
bool b = true;
bool c = false;
```

## Description

The two values of [`bool`](bool.md). They are the only literals of that type, and the only values a condition may hold. They are not numbers: `true` is not `1`, and neither side of `==` may mix a `bool` with a number.

## Example

```fahr
ngc bool yes() {
    ret true;
}
ngc panic i64 main() {
    bool b = false;
    if (b) {
    }
    ret 0;
}
```

Result:

```text
exit 0
```

## In HOL4

Each is an expression `BoolConst T` or `BoolConst F`, worked out to the value `Bool T` or `Bool F`: see the `fahr` theory in [hol/](../../hol).

## See also

[bool](bool.md), [if, else](if.md)
