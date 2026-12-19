<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>ret</code></h1>

*Keywords and statements.*

## Synopsis

```
ret value;
ret;
```

## Description

Leaves a function, giving a value of the function's return type; the value must be proved to be of that type. In a function whose return type is `void`, the value is left out, `ret;`. A function that returns a value must do so on every path, or it is a compile error. `return` is a second spelling of `ret`, valid wherever `ret` is.

## Example

```fahr
ngc panic i64 twice() {
    ret 2 * 21;
}
ngc void nothing() {
    ret;
}
ngc panic i64 main() {
    ret 0;
}
```

Result:

```text
exit 0
```

A function that returns a value but can reach its end without one is refused.

```fahr-refused
ngc panic i64 f() {
}
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

The statement is `Return k e` for a value, and `ReturnVoid` for none; `run` of `Return k e` works the value out into the return type `k` and ends the function with the signal `Returns (SOME v)`, while `ReturnVoid` ends it with `Returns NONE`: see the `fahr` theory in [hol/](../../hol).

## See also

[if, else](if.md), [`while`](while.md), [`break`](break.md)
