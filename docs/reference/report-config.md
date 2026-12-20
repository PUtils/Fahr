<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>report</code></h1>

*Project config.*

## Synopsis

```
report long ;                          // the default: full messages
report short ;                         // each message on one line
report short "logs" "frc.log" ;        // short, and also written to a log file
report long "logs" "frc.log" ;         // long, and also written to a log file
```

## Description

The [`fahr.config`](fahr-config.md) statement that chooses how `frc` writes errors and warnings. See [the compiler and the prover](../design.md#the-compiler-and-the-prover).

- **`report long;`** is the default: each message says where it is, with the line and carets under the code, the reason in that place, and what can be done.
- **`report short;`** writes each message on one line. It is the same as `frc`'s `--concise` flag, which does this for one run.
- **Two string literals may follow** either word: a folder and a file name. When they are given, the messages are also written to that log file, in addition to the terminal.

Either both strings are given or neither; a `report` with exactly one string is a compile error. Like other options, `report` is stated once.

## Example

`report short "logs" "frc.log";` makes messages terse and also logs them. A program with no errors builds and runs regardless of the reporting choice.

```fahr-config
report short "logs" "frc.log";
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

`report long;`, the default, stated explicitly.

```fahr-config
report long;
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

## In HOL4

The `fahr` theory does not cover the `report` option: how `frc` writes its messages is a compiler and launcher concern, outside the theory's value or kind. The page will state a theory fact if the definition ever reaches it.

## See also

[`fahr.config`](fahr-config.md), [the compiler and the prover](../design.md#the-compiler-and-the-prover)
