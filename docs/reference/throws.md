<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>throws</code></h1>

*Keywords and statements.*

## Synopsis

```
ngc throws(Type) ReturnType name(...) { ... }
ngc throws(Type, Type) ReturnType name(...) { ... }
```

## Description

The descriptor on a function that may [`throw`](throw.md). It is written beside `gc` or `ngc`, in [any order](../design.md#the-words-in-front-of-a-function), and names each type the function can let escape, separated by commas: `throws(str, IoError)`.

A call to a function that `throws` must itself be inside a [`try`](try-catch.md) with a `catch` for each type it can throw, or inside a function whose own `throws` names those types, so that nothing is ever left uncaught. A `throw` inside the function body is handled the same way: caught in a local `try`, or declared here. Because [`main`](main.md) throws nothing, `main` has no `throws`.

## Example

A function declares what it throws, and a caller that throws the same passes it on; the `main`'s `try` catches it.

```fahr
host void print(read str text) = 1;
ngc throws(str) panic i64 parseDigit(read str s) {
    if (s.len == 0) { throw "empty"; }
    ret 1;
}
ngc throws(str) panic i64 twice(read str s) {
    panic i64 v = parseDigit(s);
    ret v + v;
}
ngc panic i64 main() {
    try {
        print("twice " + twice("").toStr() + "\n");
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

A call to a throwing function that is neither in a `try` nor in a function that `throws` is refused.

```fahr-refused
ngc throws(str) panic i64 toInt(read str s) { throw "e"; }
ngc panic i64 main() {
    panic i64 x = toInt("a");
    ret x;
}
```

## In HOL4

The `fahr` theory does not yet define `throws`: it describes a function that may [`throw`](throw.md), which `frc hol` reports as not yet expressed in the theory's form. The page will state the theory fact once the definition covers it.

## See also

[`throw`](throw.md), [`try`, `catch`](try-catch.md), [`gc`, `ngc`](gc-ngc.md), [`result`](result.md)
