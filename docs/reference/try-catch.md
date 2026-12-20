<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>try</code>, <code>catch</code></h1>

*Keywords and statements.*

## Synopsis

```
try { ... } catch (Type e) { ... }
try { ... } catch (Type e) { ... } catch (Type e) { ... }
```

## Description

`try` runs a block, and a `catch` after it handles an error that leaves the block. An error enters a `catch` when the block [`throw`](throw.md)s, or when a [`?`](question.md) inside it meets an `err`. The error is bound as a typed value, `catch (str e)`, read in the block as in Swift.

A `try` may have several `catch` blocks, one per thrown type, each matched by type. Every type a call in the `try` can throw must be either caught by one of its `catch` blocks or declared in the enclosing function's [`throws`](throws.md) descriptor; a type that is neither is a compile error. Because [`main`](main.md) throws nothing, a `try` in `main` must catch every type thrown inside it.

## Example

A `catch` handles a value thrown from a call in the `try`.

```fahr
host void print(read str text) = 1;
ngc throws(str) panic i64 toInt(read str s) {
    if (s.len == 0) { throw "empty"; }
    ret 7;
}
ngc panic i64 main() {
    try {
        panic i64 x = toInt("");
        print("got " + x.toStr() + "\n");
    } catch (str e) {
        print("caught " + e + "\n");
    }
    ret 0;
}
```

Result:

```text
exit 0
stdout:
caught empty
```

Several `catch` blocks are matched by the type thrown.

```fahr
host void print(read str text) = 1;
enum IoError { notFound, denied, busy }
ngc throws(str, IoError) void load(panic i64 in 0..100 k) {
    if (k == 0) { throw "bad input"; }
    throw IoError.denied;
}
ngc panic i64 main() {
    try {
        load(5);
    } catch (str e) {
        print("str: " + e + "\n");
    } catch (IoError e) {
        match (e) {
            notFound => { print("not found\n"); }
            denied => { print("denied\n"); }
            busy => { print("busy\n"); }
        }
    }
    ret 0;
}
```

Result:

```text
exit 0
stdout:
denied
```

A type thrown in the `try` that no `catch` handles, and that the function does not declare, is refused.

```fahr-refused
ngc throws(str) void boom() { throw "x"; }
ngc panic i64 main() {
    try {
        boom();
    } catch (panic i64 e) {
    }
    ret 0;
}
```

## In HOL4

The `fahr` theory does not yet define `try`: `frc hol` reports it as not yet expressed in the theory's form. The page will state the theory fact once the definition covers it.

## See also

[`throw`](throw.md), [`throws`](throws.md), [`?`](question.md), [`result`](result.md)
