<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>express</code></h1>

*Project config.*

## Synopsis

```
express each ;             // apply the overflow mode after each operation, the default
express end all ;          // apply it once, to the whole expression's value
express end file { "a.fahr"; }
```

## Description

The [`fahr.config`](fahr-config.md) statement that says when an [overflow mode](../design.md#overflow-modes) is applied inside an expression. An expression follows the mode of where it is written; `express` says whether that mode is enforced after every operation or only once at the end.

- **`express each;`** applies the mode after each operation, so a step that leaves the type's range is handled there. This is the default, and `express each;` states it explicitly.
- **`express end`** applies the mode once, to the value of the whole expression, so the intermediate steps may go outside the range and only the final write has to fit. It takes a [scope](fahr-config.md), `all;` or `file { ... }`.

`express each` takes no scope and ends in `;`; `express end` takes a scope.

**What `frc` accepts today.** `express each;` parses and builds; being the default, it changes nothing. `express end` parses but is refused by this compiler: applying a mode once at the end of an expression is a decision `frc` does not compile yet. It is left for a later compiler.

## Example

`express each;`, the default, stated explicitly. The program builds and runs.

```fahr-config
express each;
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

`express end` is written for the whole project, but this compiler does not compile it yet, so the build is refused.

```fahr-config
express end all;
```

```fahr-refused
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

The `fahr` theory does not cover the `express` option: `fahr.config` is read and applied by the launcher, outside the theory's value or kind. The page will state a theory fact if the definition ever reaches it.

## See also

[`fahr.config`](fahr-config.md), [overflow modes](../design.md#overflow-modes), [`over`](over.md)
