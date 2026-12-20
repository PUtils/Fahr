<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>=</code> assignment</h1>

*Operators.*

## Synopsis

```
place = value
```

## Description

Puts a value into a place that already exists: a variable, a field of a struct, or an element of an array. This is assignment, distinct from [`==`](equal.md), which compares. A declaration, `panic i64 x = 1;`, uses the same `=` to give a new variable its first value; assignment on its own, `x = 42;`, writes over a variable that is already there.

The value follows the [overflow mode](../design.md#overflow-modes) of the place it goes into, the same rule as a declaration. Assignment is a statement, not part of an expression, so `y = (x = 1)` does not exist. A field is reached with [`.`](field.md) and an element with [`[]`](index.md), and an index that is a variable must be proved to be inside the array.

## Example

```fahr
host void print(read str text) = 1;
ordered struct Point { panic i64 x; panic i64 y; }
ngc panic i64 main() {
    panic i64 n = 1;
    print(`${n}\n`);
    n = 42;
    print(`${n}\n`);
    Point p = 0;
    p.y = 7;
    panic i64[3] a = 0;
    a[2] = 9;
    print(`${p.y} ${a[2]}\n`);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
1
42
7 9
```

## In HOL4

An assignment to a whole variable is `Assign x k e`, which works out `e` and stores it in the local `x` under its kind `k`; an assignment to a field or an element is `Store x path k e`, which writes to the part of `x` the `path` names: see the `fahr` theory in [hol/](../../hol).

## See also

[`.` field and `.len`](field.md), [`[]` index](index.md), [`==` equal to](equal.md), [overflow modes](modulo.md)
