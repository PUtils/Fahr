<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Methods and traits</h1>

*Keywords and statements.*

## Synopsis

```
impl Counter { ngc panic i64 get(read self) { ret self.n; } }   // a method on a struct
trait Valued { ngc panic i64 value(read self); }                // a trait: method signatures
impl Valued for Box { ngc panic i64 value(read self) { ... } }  // a struct implements a trait
```

## Description

An `impl` block gives a [`struct`](struct.md) methods. A method's first parameter is `self`, the value it is called on, borrowed [`read`](read.md) or [`edit`](edit.md) as any parameter is, and a method is called as `value.method(args)`. A method carries `gc` or `ngc` like [every function](gc-ngc.md).

A `trait` is a set of method signatures, each with a body left out. `impl Trait for Type` gives a type those methods, and the compiler refuses an `impl` that leaves one of the trait's methods out. A trait is how a [generic](generics.md) bound names what a type must provide.

This is the whole of it: there are no classes, no inheritance, and nothing in Fahr requires a method or a trait. A struct has only the fields its declaration lists and the methods its `impl` blocks give; calling a method a type does not have is a compile error.

## Examples

A method reads the value it is called on through `self`.

```fahr
struct Counter { panic i64 n; }

impl Counter { ngc panic i64 get(read self) { ret self.n; } }

ngc panic i64 main() {
    Counter c = 0;
    c.n = 42;
    panic i64 r = c.get();
    if (r is Undefined) { ret 0; }
    ret r;
}
```

Result:

```text
exit 42
```

A trait declares method signatures, and `impl Trait for Type` provides them. The value is then used through the trait's method.

```fahr
trait Valued { ngc panic i64 value(read self); }

struct Box { panic i64 v; }

impl Valued for Box { ngc panic i64 value(read self) { ret self.v; } }

ngc panic i64 main() {
    Box b = 0;
    b.v = 42;
    panic i64 r = b.value();
    if (r is Undefined) { ret 0; }
    ret r;
}
```

Result:

```text
exit 42
```

A method that takes `edit self` may change the value.

```fahr
struct Counter { panic i64 n; }

impl Counter {
    ngc void bump(edit self) { self.n = self.n + 1; }
    ngc panic i64 get(read self) { ret self.n; }
}

ngc panic i64 main() {
    Counter c = 0;
    c.n = 41;
    c.bump();
    panic i64 r = c.get();
    if (r is Undefined) { ret 0; }
    ret r;
}
```

Result:

```text
exit 42
```

An `impl` of a trait must provide every method the trait declares, so one that leaves a method out is refused.

```fahr-refused
trait Valued { ngc panic i64 value(read self); }

struct Box { panic i64 v; }

impl Valued for Box { }

ngc panic i64 main() { ret 0; }
```

## In HOL4

A method is a function and a method call is a call to it; the `trait` and the `impl` are resolved before the `fahr` theory sees the program, which reads the resolved calls, not a separate method or trait construct.

## See also

[`struct`](struct.md), [Generics](generics.md), [`gc`, `ngc`](gc-ngc.md), [`read`](read.md), [`edit`](edit.md)
