<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>main</code> and <code>entry</code></h1>

*Types.*

## Synopsis

```
panic i64 main() { ... }
panic i64 main(T a, U b) { ... }
```

## Description

A program starts at `main`. Its return type picks the exit code, so a `main` that returns `0` exits with code 0; the type is an integer that carries an [overflow mode](../design.md#overflow-modes), such as `panic i64`, never a plain `i64`.

`main` may take parameters, and they are the program's arguments, matched by name or by position. A program run without an argument it needs prints `bad arguments` and exits with code 2. To read the arguments as values instead, `args()` gives them as a [`list<str>`](list.md).

A program can also start at a function named by `entry("file", name);` in `fahr.config`, rather than at `main`; this is set out under [the entry point](../design.md#the-entry-point).

## Example

The smallest program: it starts at `main` and its return value is the exit code.

```fahr
ngc panic i64 main() {
    ret 0;
}
```

Result:

```text
exit 0
```

A parameter of `main` is a program argument; run with none, the program reports it and exits 2.

```fahr
ngc panic i64 main(panic i64 n) {
    if (n is Undefined) { ret 0; }
    ret n;
}
```

Result:

```text
exit 2
stdout:
bad arguments
```

`args()` reads the arguments as a [`list<str>`](list.md); with none, the list is empty.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    list<str> a = args();
    print(`count ${a.len}\n`);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
count 0
```

The return type must carry an overflow mode; a plain `i64` is refused, as it does not say what happens to a number that does not fit.

```fahr-refused
ngc i64 main() {
    ret 0;
}
```

## In HOL4

The `fahr` theory does not yet cover the entry point: how a program starts and how its result becomes an exit code is the compiler's and the runtime's work, not part of the theory's `value` or `kind`. The page will state a theory fact once the definition reaches it.

## See also

[`union`](union.md), [`list<T>`](list.md), [the entry point](../design.md#the-entry-point)
