<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>match</code></h1>

*Keywords and statements.*

## Synopsis

```
match (value) { case name => { } ... }
match (value) { case name => expr, ... }
```

## Description

Takes an [`enum`](enum.md) apart. Each arm names a case and binds its payload to a name, which reads like a declaration, `circle c`, and the fields are then `c.r`. The bound name is the payload, read-only, and holds for that arm.

A match names every case: there is no catch-all and no `else`, so adding a case to an enum is a compile error at every match that does not handle it. A match never falls through.

A guard is `if (...)` after the name, as `circle c if (c.r > 10)`. A guarded arm does not count as covering its case, so an arm without a guard is still needed. A nested pattern puts the inner case in parentheses, `wrap(num x)`, and every inner case must still be covered.

A match gives a value in the same form as a value-[`switch`](switch.md): each arm is one expression, the arms are separated by commas, and one match cannot mix block arms and value arms.

## Example

A match may be returned as a value, one expression per arm.

```fahr
enum Shape { circle(modulo i64 r), rect(modulo i64 w, modulo i64 h), empty }
ngc modulo i64 area(read Shape s) {
    ret match (s) {
        circle c => c.r * c.r,
        rect q => q.w * q.h,
        empty => 0,
    };
}
ngc modulo i64 main() {
    Shape s = rect(6, 7);
    ret area(s);
}
```

Result:

```text
exit 42
```

A guard is tried after a case's name; an arm without a guard still covers the case.

```fahr
host void print(read str text) = 1;
enum Shape { circle(modulo i64 r), rect(modulo i64 w, modulo i64 h), empty }
ngc void classify(read Shape s) {
    match (s) {
        circle c if (c.r > 10) => { print("big circle " + c.r.toStr() + "\n"); }
        circle c => { print("small circle " + c.r.toStr() + "\n"); }
        rect q => { print("rect " + q.w.toStr() + "x" + q.h.toStr() + "\n"); }
        empty => { print("empty\n"); }
    }
}
ngc panic i64 main() {
    Shape a = circle(20);
    Shape b = circle(2);
    classify(a);
    classify(b);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
big circle 20
small circle 2
```

A nested pattern puts the inner case in parentheses.

```fahr
enum Inner { num(modulo i64 n), nothing }
enum Outer { wrap(Inner i), bare }
ngc modulo i64 dig(read Outer o) {
    match (o) {
        wrap(num x) => { ret x.n; }
        wrap(nothing) => { ret 0; }
        bare => { ret 0; }
    }
}
ngc modulo i64 main() {
    Inner i = num(42);
    Outer o = wrap(i);
    ret dig(o);
}
```

Result:

```text
exit 42
```

A match that leaves a case out is refused.

```fahr-refused
enum Shape { circle(modulo i64 r), rect(modulo i64 w, modulo i64 h), empty }
ngc panic i64 kind(read Shape s) {
    match (s) {
        circle c => { ret 1; }
        rect q => { ret 2; }
    }
}
ngc panic i64 main() { ret 0; }
```

A match on an enum has no `else` arm.

```fahr-refused
enum Shape { circle(modulo i64 r), rect(modulo i64 w, modulo i64 h), empty }
ngc panic i64 kind(read Shape s) {
    match (s) {
        circle c => { ret 1; }
        else => { ret 0; }
    }
}
ngc panic i64 main() { ret 0; }
```

Mixing block arms and value arms in one match is refused.

```fahr-refused
host void log(read str text) = 1;
enum Two { one(modulo i64 a), two(modulo i64 b) }
ngc void f(read Two s) {
    modulo i64 x = match (s) {
        one a => { log("one\n"); },
        two b => 2,
    };
}
ngc panic i64 main() { ret 0; }
```

## In HOL4

The `fahr` theory does not yet define `match`: it works on an `enum`, which the theory's value and kind do not yet carry. The page will state the theory fact once the definition covers it.

## See also

[`enum`](enum.md), [`switch`](switch.md)
