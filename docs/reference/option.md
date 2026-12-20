<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>option</code></h1>

*Types.*

## Synopsis

```
option<T>
some(value)
none
```

## Description

A value that is either present or absent. `option<T>` is a standard [`enum`](enum.md) with two cases: `some(T)`, which carries a value, and `none`, which carries nothing. It is used where a function may have no answer, and for a pointer that may be absent.

A `some` is written `some(x)`, and the missing value is `none`. An `option` is taken apart like any enum, by [`match`](match.md): the `some` arm binds the payload, read through its field `.value`, as a case with an unnamed payload field is. A [call's fallback](fallback.md) and the [`?`](question.md) operator are shorter ways to reach the value or pass the `none` on.

An `option` is distinct from the arithmetic [`Undefined`](undefined.md): `Undefined` is the no-answer value of a number or pointer, while `none` is a case of a value you ask to be an `option`.

## Example

A `match` names both cases; the `some` payload is read through `.value`.

```fahr
host void print(read str text) = 1;
ngc void show(option<panic i64> o) {
    match (o) {
        some s => { print("some " + s.value.toStr() + "\n"); }
        none => { print("none\n"); }
    }
}
ngc panic i64 main() {
    show(some(42));
    show(none);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
some 42
none
```

A function gives `some` or `none`; a [call's fallback](fallback.md) turns the result back into a plain number.

```fahr
ngc option<panic i64> lookup(panic i64 in 0..10 k) {
    if (k == 0) { ret none; }
    ret some(k * 2);
}
ngc panic i64 main() {
    panic i64 n = lookup(5){panic i64 0};
    if (n is Undefined) { ret 1; }
    ret n;
}
```

Result:

```text
exit 10
```

An `option` has no value of its own: it must be taken apart with `match` first, so reading `.value` on it is refused.

```fahr-refused
ngc panic i64 main() {
    option<panic i64> o = some(5);
    panic i64 x = o.value;
    ret 0;
}
```

## In HOL4

The `fahr` theory does not yet define `option`: it is a standard [`enum`](enum.md), and the theory's value and kind do not yet carry a sum type, so `frc hol` reports it as not yet expressed in the theory's form. The page will state the theory fact once the definition covers it.

## See also

[`result`](result.md), [`enum`](enum.md), [`match`](match.md), [`?`](question.md), [a call's fallback](fallback.md)
