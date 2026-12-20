<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>order</code></h1>

*Project config.*

## Synopsis

```
order (recursive unbound gc) all ;                          // one order, project-wide
order (recursive unbound gc) (gc recursive unbound) all ;   // either of two
order (gc recursive unbound) file { "a.fahr"; }             // for the files listed
```

## Description

The [`fahr.config`](fahr-config.md) statement that fixes the order of the words written in front of a function, so that a project's files look alike. By default the words — [`recursive`](recursive.md), [`unbound`](unbound.md), `gc` or `ngc`, [`hot`](../design.md#language), [`nondet`](../design.md#threads-and-async), `async`, `throws` — come in [any order](../design.md#the-words-in-front-of-a-function). `order` restricts a project, or the files listed, to one order or a few.

- **Each order is a parenthesised list** of the words in the order they must appear. A function need not use every word, but the words it does use must appear in one of the listed orders.
- **In the list, `gc` stands for `gc` or `ngc`.** One entry covers both.
- **Several orders may be listed,** each in its own parentheses; a function matching any of them is accepted.
- **A [scope](fahr-config.md) follows,** `all;` or `file { ... }`.

Words the config does not restrict keep their freedom. A function whose words are in none of the listed orders is a compile error.

The order words are `recursive`, `unbound`, `gc`, `hot`, `nondet`, `async` and `throws`, a subset of [the words in front of a function](../design.md#the-words-in-front-of-a-function).

## Example

Two orders are allowed, and a function written in one of them builds.

```fahr-config
order (recursive unbound gc) (gc recursive unbound) all;
```

```fahr
ngc recursive void loop() {
}
ngc panic i64 main() {
    ret 0;
}
```

Result:

```text
exit 0
```

With only one order allowed, a function whose words are in a different order is refused.

```fahr-config
order (recursive unbound gc) all;
```

```fahr-refused
ngc recursive void loop() {
}
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

The `fahr` theory does not cover the `order` option: `fahr.config` is read and applied by the launcher, outside the theory's value or kind. The page will state a theory fact if the definition ever reaches it.

## See also

[`fahr.config`](fahr-config.md), [the words in front of a function](../design.md#the-words-in-front-of-a-function), [`recursive`](recursive.md)
