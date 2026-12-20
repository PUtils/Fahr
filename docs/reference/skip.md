<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>skip</code></h1>

*Keywords and statements.*

## Synopsis

```
Type name = value skip;
target = value skip;
```

## Description

`skip` after a declaration or an assignment handles a value that could be [`Undefined`](undefined.md): if the value is `Undefined`, the function returns `Undefined` at once; otherwise the value is stored and the function goes on, now knowing it is defined. It is the one-word form of testing with [`is Undefined`](is-undefined.md) and returning, and the analog of Rust's `?`.

Because `skip` can return `Undefined`, the function it is in must have a type that can hold `Undefined` — a signed integer type or a pointer. In a `void` function, or one whose return type is a range or an unsigned type that is never `Undefined`, `skip` is a compile error.

## Example

```fahr
ngc panic i64 step(panic i64 a) {
    panic i64 t = a + 1 skip;
    if (t > 100) { ret 100; }
    ret t;
}
ngc panic i64 main() {
    panic i64 r = step(5);
    if (r is Undefined) { ret 1; }
    ret r;
}
```

Result:

```text
exit 6
```

`skip` where the function's type cannot hold `Undefined` is refused.

```fahr-refused
ngc void f(panic i64 a) {
    panic i64 t = a + 1 skip;
}
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

`skip` has no statement of its own in the `fahr` theory: a declaration with `skip` is the `If (IsUndefined e) (Return e) Skip` that the compiler prints for it, so the value is tested and the function returns `Undefined` where it is. See the `fahr` theory in [hol/](../../hol).

## See also

[`is Undefined`](is-undefined.md), [`Undefined`](undefined.md), [`ret`](ret.md)
