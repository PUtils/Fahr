<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>repeat()</code></h1>

*Built in.*

## Synopsis

```
s.repeat(n)
```

## Description

`repeat(n)` gives a [`str`](str.md) that is `n` copies of `s` one after another. With `n` zero it is the empty string. A negative `n` has no meaning and gives `Undefined`.

The length of the result is `n` times the length of `s`, so, as with [`+`](string-join.md), the compiler must be able to bound `n` for the room to be known.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    print("ab".repeat(3) + "\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
ababab
```

## In HOL4

In the `fahrStr` theory `repeat n s` is `NONE` when `n` is below zero, and otherwise `SOME` of `s` replicated `n` times and flattened: see the `fahrStr` theory in [hol/](../../hol).

## See also

[`str`](str.md), [`padStart`, `padEnd`](pad.md), [`+` join](string-join.md)
