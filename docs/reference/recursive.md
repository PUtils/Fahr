<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>recursive</code></h1>

*Keywords and statements.*

## Synopsis

```
recursive ngc T f(...) decreases e { ... f(...) ... }
recursive ngc unbound T f(...) { ... }
```

## Description

Marks a function that may call itself. Recursion is refused unless [`fahr.config`](../design.md#recursion) enables it: `recursion enable all function;` allows it for functions marked `recursive`, and `recursion enable all all;` for every function. A function that calls itself without the mark, or without the config, is a compile error.

A recursive function is treated as a loop, so it must be shown to end. It carries a `decreases` clause, a value that falls with each call and cannot go below a bound, or it is marked `unbound` to run forever. The compiler turns recursion into a loop where that does not change what the program does. Recursion that cannot become a loop needs a largest depth the compiler can work out, which a range type gives: `fact(i64 in 0..21 n)` is at most 21 levels deep. Without a bound it is a compile error, since the stack is sized when the program is built.

## Example

A bounded recursion, enabled in the config.

```fahr-config
recursion enable all function;
```

```fahr
host void print(read str text) = 1;
recursive ngc panic i64 fact(i64 in 0..21 n)
    decreases n
{
    ret if (n == 0) 1 else n * fact(n - 1);
}
ngc panic i64 main() {
    panic i64 f = fact(5);
    if (f is Undefined) { ret 1; }
    print(f.toStr() + "\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
120
```

Without a config that enables recursion, a function that calls itself is refused.

```fahr-refused
recursive ngc panic i64 fact(i64 in 0..21 n)
    decreases n
{
    ret if (n == 0) 1 else n * fact(n - 1);
}
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

The `fahr` theory does not yet define `recursive`: there is no marker on a function in its value or kind, and `frc` does not yet express recursion in the theory's form. The page will state the theory fact once the definition covers it.

## See also

[`while`](while.md), [`ret`](ret.md), [recursion](../design.md#recursion)
