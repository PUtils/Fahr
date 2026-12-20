<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>gc</code>, <code>ngc</code></h1>

*Keywords and statements.*

## Synopsis

```
gc  return-type name(parameters) { }
ngc return-type name(parameters) { }
```

## Description

Every function says where its memory comes from. `gc` marks a function whose allocations are collected for it, and `ngc` one whose allocations are freed by hand. The word comes in front of the function, among [the words a function carries](../design.md#the-words-in-front-of-a-function); it is written on `main` and on every other function alike.

A function with neither `gc` nor `ngc` is a compile error. The mark is about who frees, not about what a function does: a value passed from a `gc` function to an `ngc` one, or back, stays where it is, and crossing changes only who is responsible for it.

A project may say in [`fahr.config`](../design.md#the-project-config) that it is `gc` only or `ngc` only. That restricts which mark a function may carry; it never changes what the code means.

## Example

A `gc` function and an `ngc` function in one program.

```fahr
gc panic i64 triple(panic i64 n) {
    ret 3 * n;
}
ngc panic i64 main() {
    panic i64 r = triple(7);
    if (r is Undefined) { ret 1; }
    ret r;
}
```

Result:

```text
exit 21
```

A function with no memory mark is refused.

```fahr-refused
panic i64 main() {
    ret 0;
}
```

## In HOL4

The `fahr` theory models what a function computes, not who frees its memory: a function is `Fun params body`, and a value's authority is not part of the definition. See the `fahr` theory in [hol/](../../hol). The `gc`/`ngc` distinction is a rule the compiler keeps, and is not covered by the definition yet.

## See also

[`main`](main.md), [`read`](read.md), [`edit`](edit.md)
