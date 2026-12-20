<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>throw</code></h1>

*Keywords and statements.*

## Synopsis

```
throw value;
```

## Description

Raises an error that unwinds through callers to the nearest matching [`catch`](try-catch.md). Any copyable value may be thrown. A thrown number takes the first integer type a `catch` or a [`throws`](throws.md) descriptor names for it.

A thrown value is never left uncaught, as with Java's checked exceptions: the `throw` must be inside a [`try`](try-catch.md) with a `catch` for its type, or inside a function whose [`throws`](throws.md) descriptor names that type. A `throw` that nothing catches or declares is a compile error, and because [`main`](main.md) throws nothing, an uncaught `throw` reaching `main` is refused.

Under `ngc`, unwinding frees everything owned by the functions it leaves; values that are borrowed, returned or stored elsewhere are not freed.

## Example

A thrown value unwinds to the `catch`, so the code after the `throw` does not run.

```fahr
host void print(read str text) = 1;
ngc throws(str) void check(panic i64 in 0..100 n) {
    if (n == 0) { throw "zero not allowed"; }
    print("ok " + n.toStr() + "\n");
}
ngc panic i64 main() {
    try {
        check(5);
        check(0);
    } catch (str e) {
        print("stopped: " + e + "\n");
    }
    ret 0;
}
```

Result:

```text
exit 0
stdout:
ok 5
stopped: zero not allowed
```

A thrown number takes the integer type the `catch` names.

```fahr
host void print(read str text) = 1;
ngc throws(panic i64) void fail() { throw 404; }
ngc panic i64 main() {
    try {
        fail();
    } catch (panic i64 code) {
        print("code " + code.toStr() + "\n");
    }
    ret 0;
}
```

Result:

```text
exit 0
stdout:
code 404
```

A `throw` that nothing catches is refused.

```fahr-refused
ngc panic i64 main() {
    throw "boom";
    ret 0;
}
```

## In HOL4

The `fahr` theory does not yet define `throw`: `frc hol` reports it as not yet expressed in the theory's form. The page will state the theory fact once the definition covers it.

## See also

[`try`, `catch`](try-catch.md), [`throws`](throws.md), [`?`](question.md)
