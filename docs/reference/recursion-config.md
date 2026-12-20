<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>recursion</code></h1>

*Project config.*

## Synopsis

```
recursion disable ;                                 // none at all, the default
recursion enable all all ;                          // every function, project-wide
recursion enable all function ;                     // only functions marked recursive
recursion enable file all { "a.fahr"; }             // every function, in the files listed
recursion enable file function { "a.fahr"; }        // only recursive ones, in the files listed
```

## Description

The [`fahr.config`](fahr-config.md) statement that turns recursion on. Recursion is off by default, since the stack is laid out before the program runs; a function that calls itself with recursion off is a compile error. See [recursion](../design.md#recursion) and the [`recursive`](recursive.md) keyword.

The second word is `disable` or `enable`. When it is `enable`, two words follow:

- **Where it applies:** `all` for the whole project, or `file` with a list of files in braces.
- **Which functions it covers:** `all` for every function, which then needs no `recursive` marker, or `function` for only those written [`recursive`](recursive.md).

| Written as | Lets a function call itself |
|---|---|
| `recursion enable all all;` | anywhere, with or without `recursive` |
| `recursion enable all function;` | anywhere, only when marked `recursive` |
| `recursion enable file all { ... }` | in the listed files, with or without `recursive` |
| `recursion enable file function { ... }` | in the listed files, only when marked `recursive` |
| `recursion disable;` | nowhere (the default) |

Whichever form is used, a recursive function is still treated as a loop: it is bounded, with a [`decreases`](../design.md#loops-and-contracts) clause and a range type that gives its largest depth, or it is marked [`unbound`](unbound.md). Enabling recursion does not lift that requirement.

**Both `file` forms may be in one config** if no file appears in both. A file listed twice across the two is a compile error. This is the one option that may be stated more than once.

## Example

Recursion enabled only for a single file, which holds a bounded recursive function.

```fahr-config
recursion enable file function { "a.fahr"; }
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

Enabling it project-wide with `all all` lets a function recurse without the `recursive` marker.

```fahr-config
recursion enable all all;
```

```fahr
ngc panic i64 fact(i64 in 0..21 n)
    decreases n
{
    ret if (n == 0) 1 else n * fact(n - 1);
}
ngc panic i64 main() {
    panic i64 f = fact(4);
    if (f is Undefined) { ret 1; }
    ret f;
}
```

Result:

```text
exit 24
```

With recursion disabled, the default, a function that calls itself is refused.

```fahr-config
recursion disable;
```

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

The `fahr` theory does not cover the `recursion` option: `fahr.config` is read and applied by the launcher, outside the theory's value or kind, and the theory does not yet express recursion at all. The page will state a theory fact if the definition ever reaches it.

## See also

[`recursive`](recursive.md), [`decreases`](../design.md#loops-and-contracts), [`unbound`](unbound.md), [`fahr.config`](fahr-config.md), [recursion](../design.md#recursion)
