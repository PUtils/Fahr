<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Initial values</h1>

*Concepts.*

## Synopsis

```
panic i64 n = 0;        // a value is given
panic i64 m;            // no value yet: reading m before it is written is a compile error
```

## Description

A variable has no value until one is written to it. There is no implicit zero: a freshly-declared variable is not quietly set to 0, and reading one that has not been given a value on every path to that point is a compile error, `this does not have a value on every way to here`. A value must reach the variable, by an initializer or an assignment, before it is read.

The initializer `= 0` *clears* a value: it is the one way to set a whole value at once, and it works on every type. On a number it writes 0; on an [array](array.md) it clears every element; on a [`struct`](struct.md) it clears every field. The elements or fields are then written one at a time.

- **A local** may be declared with an initializer, `panic i64 n = 0;`, or without one, `panic i64 n;`, in which case it must be assigned before it is read.
- **A field or element of a cleared value** starts at 0, since `= 0` reaches all of it.
- **A global's initial value is a constant,** worked out at compile time: see [memory](../design.md#memory).

The rule is simple: reading a variable with no value is a compile error.

## Example

A local declared without a value is assigned before it is read, so the read is sound.

```fahr
ngc panic i64 main() {
    panic i64 n;
    n = 42;
    ret n;
}
```

Result:

```text
exit 42
```

`= 0` clears a whole value. Here a struct is cleared, so every field starts at 0.

```fahr
struct Point { panic i64 x; panic i64 y; }
host void print(read str text) = 1;
ngc panic i64 main() {
    Point p = 0;
    print(p.x.toStr() + "\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
0
```

Reading a variable that does not have a value on every path to the read is refused. Here `a` is written only when the test holds, so the `ret` cannot be sure it has a value.

```fahr-refused
ngc panic i64 main() {
    panic i64 a;
    if (1 == 1) { a = 5; }
    ret a;
}
```

The compiler reports `this does not have a value on every way to here: a`.

## Notes

A `panic` value can also be `Undefined`, which is a value, not the absence of one: it is reached by signed overflow or by a divisor or index that could not be proved, and it is checked with [`is Undefined`](is-undefined.md). "Has no value yet" and "is `Undefined`" are different states: the first is a compile-time flow fact the compiler tracks, the second is a run-time value the type can hold.

## In HOL4

The `= 0` clear is a construct of the `fahr` theory: a cleared value is the expression `Clear kind`, which evaluates to a zeroed value of that `kind`. Reading a name is `Var name`, and the theory's evaluator looks it up, `lookup s x`, and refuses when it is absent, `NONE => Refuse`; that is the semantic echo of the rule. The stronger, compile-time guarantee that every read has a value on every path is the compiler's flow analysis, not a fact the theory states. See the `fahr` theory in [hol/](../../hol).

## See also

[`is Undefined`](is-undefined.md), [arrays](array.md), [`struct`](struct.md), [overflow modes](overflow-modes.md)
