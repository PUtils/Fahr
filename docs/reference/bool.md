<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>bool</code></h1>

*Types.*

## Synopsis

```
bool name = true;
```

## Description

A truth value, `true` or `false`. A condition has to be this type, so `if (n)` on a number is a compile error. A `bool` has only `==` and `!=`, along with `and`, `or` and `not`. A number does not become one: `bool b = 1;` is a compile error.

## Example

```fahr
ngc panic i64 main() {
    bool big = 4 > 3;
    if (big) {
    }
    ret 0;
}
```

Result:

```text
exit 0
```

A number given to a `bool` is refused.

```fahr-refused
ngc panic i64 main() {
    bool b = 1;
    ret 0;
}
```

## In HOL4

The core's definition has a kind `Truth`, whose values are `Bool T` and `Bool F`: see the `fahr` theory in [hol/](../../hol).

## See also

[true, false](true-false.md), [if, else](if.md)
