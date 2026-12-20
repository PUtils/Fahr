<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Range types, <code>T in from..to</code></h1>

*Types.*

## Synopsis

```
panic i64 in 0..21 name = value;
i64 in 0..21 name = value;
```

## Description

A range type is an integer type narrowed to a half-open range `from..to`: it holds the numbers from `from` up to, but not including, `to`. So `i64 in 0..21` holds 0 to 20. The compiler carries the range through the program and uses it to prove bounds, such as that an array index is inside its array.

The [overflow mode](../design.md#overflow-modes) in front is optional, and it decides what a value outside the range does:

- **With no mode, or with `panic`,** every write is *proved* in range. A value that cannot be proved inside is a compile error; narrow it first with a test, `if (x in from..to)`.
- **With another mode,** a value outside is handled at the range's ends: `clamp` holds it at the nearest end.

A number literal outside the range is always a compile error, whatever the mode.

## Example

```fahr
ngc panic i64 main() {
    panic i64 in 0..21 age = 18;
    ret age;
}
```

Result:

```text
exit 18
```

A range type proves an index is inside its array, so the index needs no run-time check.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    panic i64[3] a = 0;
    a[0] = 7;
    a[1] = 8;
    a[2] = 9;
    panic i64 in 0..3 i = 2;
    print(`${a[i]}\n`);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
9
```

A number outside the range is refused.

```fahr-refused
ngc panic i64 main() {
    panic i64 in 0..21 n = 25;
    ret n;
}
```

With a mode, a value outside the range is handled at its ends. Here `clamp` holds 100 at the top of `0..21`, which is 20.

```fahr
ngc panic i64 main() {
    panic i64 base = 100;
    clamp i64 in 0..21 n = base;
    ret n;
}
```

Result:

```text
exit 20
```

## In HOL4

In the `fahr` theory an integer type is `Int d`, where the destination `d` carries a range. `holds d (Num i)` is `from d <= i /\ i < to d`, so a ranged value is exactly one in `[from d, to d)`. `inner` captures that a range with no mode or with `panic` is proved where it is written, while the other modes apply at the range's ends: see the `fahr` theory in [hol/](../../hol).

## See also

[`in`, `..`](in.md), [`[]` index](index.md), [overflow modes](modulo.md), [`clamp`](clamp.md), [`i64`](i64.md)
