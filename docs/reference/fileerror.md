<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>fileerror</code></h1>

*Project config.*

## Synopsis

```
fileerror obstruct ;
fileerror reveal ;
fileerror both ;
```

## Description

A `fileerror` statement in [`fahr.config`](../design.md#files-networking-and-access) picks how much a refused file access tells the program. How much a refusal discloses is a choice, and the safe one is the default: `obstruct`, which holds even when no `fileerror` statement is written.

A file access can fail three ways: the path is absent, the path is outside the [`access`](access.md) block or the needed right is not granted, or the path is granted but the operating system refuses it. The mode decides which of these the program can tell apart:

| Mode | Absent path | Outside `access`, or right not granted | Granted, but the system refuses |
|---|---|---|---|
| `fileerror obstruct;` (default) | `notFound` | `notFound` | `notFound` |
| `fileerror reveal;` | `notFound` | `denied` | `denied` |
| `fileerror both;` | `notFound` | `denied` | `permission` |

Under `obstruct`, the default even when unstated, a program cannot tell a missing path from one it is not allowed, so it cannot map what the `access` block holds. `reveal` tells it that a path is blocked, but not whether the block is the project's or the system's. `both` tells it which: a policy denial is `denied`, an operating-system refusal is `permission`.

`exists` gives a plain `bool` and follows `obstruct` whatever the mode is, so it is never a way around the setting.

The statement is written once, like every other option in `fahr.config`; a second `fileerror` is a compile error.

## Example

Setting `reveal`, so a blocked path is distinguished from an absent one. The program only returns, since the file-operation library is not yet present; the directive parses and is applied by the build.

```fahr-config
fileerror reveal;
access {
    files "./data" read;
}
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

A `fileerror` statement is stated once, so a second one is refused.

```fahr-config
fileerror obstruct;
fileerror reveal;
```

```fahr-refused
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

The `fahr` theory does not cover `fileerror`: how a refusal is disclosed is a compiler and host concern, written in `fahr.config` and applied by the build, and it is not part of the theory's value or kind. The page will state a theory fact if the definition ever reaches it.

## See also

[`access`](access.md), [access](../design.md#files-networking-and-access), [the project config](../design.md#the-project-config)
