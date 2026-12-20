<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>read</code></h1>

*Keywords and statements.*

## Synopsis

```
return-type name(read Type p) { }
```

## Description

`read` in front of a parameter lends the argument to the function for the length of the call, to read but not to write. Nothing is copied: the function sees the caller's own value.

**A borrow never outlives its call.** It cannot be stored, returned or captured; a value that must be kept is a pointer. While a value is lent nothing frees it. Writing through a `read` borrow is a compile error — that is what [`edit`](edit.md) is for.

## Example

```fahr
struct Point { i64 in 0..1000 x; i64 in 0..1000 y; }
ngc i64 in 0..2000 sumc(read Point p) {
    ret p.x + p.y;
}
ngc panic i64 main() {
    Point p = 0;
    p.x = 3;
    p.y = 4;
    ret sumc(p);
}
```

Result:

```text
exit 7
```

Writing through a `read` borrow is refused.

```fahr-refused
struct Point { i64 in 0..1000 x; i64 in 0..1000 y; }
ngc void spoil(read Point p) {
    p.x = 1;
}
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

A parameter's way of being passed is `Copy`, `Read` or `Edit` in the `fahr` theory, and a lent argument is `Lend name steps`; a `Read` parameter is given the caller's place and nothing is written back. See the `fahr` theory in [hol/](../../hol).

## See also

[`edit`](edit.md), [`gc`, `ngc`](gc-ngc.md)
