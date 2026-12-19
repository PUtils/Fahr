<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>!=</code> not equal to</h1>

*Operators.*

## Synopsis

```
a != b
```

## Description

The opposite of [`==`](equal.md): it gives `true` exactly when `==` gives `false`. Both sides have to be the same type and proved to hold a value, and comparisons do not chain.

## Example

```fahr
ngc bool f() {
    ret 3 != 4;
}
ngc panic i64 main() {
    ret 0;
}
```

Result:

```text
exit 0
```

## In HOL4

The expression is `Not (Compare Equal ...)`, the negation of `==`: see the `fahr` theory in [hol/](../../hol).

## See also

[equal to](equal.md), [less than](less.md)
