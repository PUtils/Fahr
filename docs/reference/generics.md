<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Generics</h1>

*Types.*

## Synopsis

```
struct Pair<A, B> { A first; B second; }
ngc T pick<T>(bool hi, T a, T b) { if (hi) { ret a; } ret b; }
ngc panic i64 label<T : Named>(read T x) { ret x.tag(); }
```

## Description

A [`struct`](struct.md) or a function may take type parameters, written after the name in angle brackets. The same names stand for those types through the body: `struct Pair<A, B>` has a field of each, and `T pick<T>(...)` takes and returns a `T`.

A call's types are worked out from its arguments where they settle them, or written at the call: `pick<panic i64>(hi, a, b)`. Literals alone do not settle a type parameter, so a call whose arguments are all literals writes the types.

A type parameter may carry a **bound**, a [trait](../design.md#methods-and-traits) the type must implement, written `T : Named`. The body may then use that trait's methods on the value, and a type that does not implement the trait is refused at the call. Without a bound, the body is checked for each type it is used with, and may only move the value, not operate on it.

A generic takes types only, never numbers: an array's length comes from a label or from `alloc`, not from a type parameter. One copy is compiled per concrete type a generic is used with.

## Examples

A generic struct holds a value of each of its type parameters. Its memory is given with [`gc` or `ngc`](gc-ngc.md), and its fields are set after it is declared.

```fahr
struct Pair<A, B> { A first; B second; }

ngc panic i64 main() {
    Pair<panic i64, panic i64> p = 0;
    p.first = 7;
    p.second = 9;
    panic i64 r = p.first;
    if (r is Undefined) { ret 0; }
    ret r;
}
```

Result:

```text
exit 7
```

A generic function moves a value of its type parameter through. Here `pick` returns one of its two `T` arguments, with the type written at the call because the arguments are literals.

```fahr
ngc T pick<T>(bool hi, T a, T b) { if (hi) { ret a; } ret b; }

ngc panic i64 main() {
    panic i64 r = pick<panic i64>(true, 7, 9);
    if (r is Undefined) { ret 0; }
    ret r;
}
```

Result:

```text
exit 7
```

A bound lets the body operate on the value through a trait. `label` takes any `T` that implements `Named` and calls its `tag`.

```fahr
trait Named { ngc panic i64 tag(read self); }

struct Box { panic i64 v; }

impl Named for Box { ngc panic i64 tag(read self) { ret self.v; } }

ngc panic i64 label<T : Named>(read T x) { ret x.tag(); }

ngc panic i64 main() {
    Box b = 0;
    b.v = 42;
    panic i64 r = label<Box>(b);
    if (r is Undefined) { ret 0; }
    ret r;
}
```

Result:

```text
exit 42
```

Literals do not settle a type parameter, so a call whose arguments are all literals and which writes no types is refused.

```fahr-refused
ngc T pick<T>(bool hi, T a, T b) { if (hi) { ret a; } ret b; }

ngc panic i64 main() {
    panic i64 r = pick(true, 7, 9);
    if (r is Undefined) { ret 0; }
    ret r;
}
```

## In HOL4

A generic is resolved to concrete types before the `fahr` theory sees the program: one copy is compiled per type used, so the theory's `value` and `kind` carry no type parameter. The theory reads the copies, not the generic.

## See also

[`struct`](struct.md), [`gc`, `ngc`](gc-ngc.md), [methods and traits](../design.md#methods-and-traits)
