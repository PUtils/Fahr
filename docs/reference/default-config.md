<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>default</code> in <code>fahr.config</code></h1>

*Project config.*

## Synopsis

```
default channel(<n>) all ;             // the capacity of channel()
default array[<i>] all ;               // the first index of an array
default round(<way>) all ;             // the rounding way left out of round()
default infi(<n>) all ;                // the digit limit of infi and inff
```

## Description

The [`fahr.config`](fahr-config.md) statement that changes a project-wide default. It is one word, `default`, then which default, then a [scope](fahr-config.md) (`all;` or `file { ... }`). Each kind of `default` is stated once.

This is a different `default` from the [`default` arm of a `switch`](default.md); they share only the word.

| Written as | Sets |
|---|---|
| `default channel(1) all;` | the capacity a bare `channel()` reserves |
| `default array[0] all;` | the index the first element of an array has |
| `default round(banker) all;` | the way `round(x)` uses when none is written |
| `default infi(1000000) all;` | the digit limit of [`infi`](../design.md#number-widths) and `inff` |

What each default means in the language is on the page of the thing it governs; this page is the config statement.

**What `frc` accepts today.** `default channel(n)`, `default array[0]` and `default round(way)` parse and build. `default array[-1]` and `default array[1]` parse but are refused by this compiler: a first index other than 0 is a decision `frc` does not compile yet. `default infi(n)` is not accepted by this compiler's reader at all. These are noted below and left for a later compiler.

## Example

A project default for the capacity of `channel()`, applied to a program that does not itself open a channel.

```fahr-config
default channel(1) all;
```

```fahr
ngc panic i64 main() {
    ret 0;
}
```

Result:

```text
exit 0
```

The rounding default, naming the way `round(x)` uses when the call leaves it out.

```fahr-config
default round(banker) all;
```

```fahr
ngc panic i64 main() {
    ret 0;
}
```

Result:

```text
exit 0
```

A first index other than 0 is written in the config, but this compiler does not compile it yet, so the build is refused.

```fahr-config
default array[-1] all;
```

```fahr-refused
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

The `fahr` theory does not cover the `default` option: `fahr.config` is read and applied by the launcher, outside the theory's value or kind. The page will state a theory fact if the definition ever reaches it.

## See also

[`fahr.config`](fahr-config.md), [the project config](../design.md#the-project-config), [the defaults](../default.md)
