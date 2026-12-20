<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>memory</code></h1>

*Project config.*

## Synopsis

```
memory ngc strict all ;                // the project uses only ngc, defragmented by the programmer
memory gc lazy all ;                   // the project uses only gc, defragmented by the runtime
memory ngc strict file { "a.fahr"; }   // for the files listed
```

## Description

The [`fahr.config`](fahr-config.md) statement that restricts which kind of memory a project, or the files listed, may use. See [memory](../design.md#memory).

Every function says where its memory lives, `gc` or `ngc`, and the config can promise that a file or project uses only one of them, so that, for example, no collector ever runs. The statement names two things:

- **`gc` or `ngc`:** which kind of function is allowed. `memory ngc ...` allows only `ngc`, and a `gc` function or global is then a compile error; `memory gc ...` allows only `gc`.
- **`strict` or `lazy`:** who times defragmentation, the programmer (`strict`) or the runtime (`lazy`). These are the two separate questions memory keeps apart.

A [scope](fahr-config.md) follows, `all;` or `file { ... }`. The restriction only narrows what is allowed; it never changes what code means. Both words are required: `memory ngc all;` with no `strict` or `lazy` is refused by the grammar.

The project's dependencies, declared in a [`libs`](libs-config.md) block, are governed by the same restriction, so whether an `ngc` library may be used in a `gc` project is part of what the config settles.

## Example

A project restricted to `ngc`, with the programmer timing defragmentation. An `ngc` program builds and runs.

```fahr-config
memory ngc strict all;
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

With the project restricted to `ngc`, a `gc` function is refused.

```fahr-config
memory ngc strict all;
```

```fahr-refused
gc void helper() {
}
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

The `fahr` theory does not cover the `memory` option: `fahr.config` is read and applied by the launcher, which allows or refuses a function's memory kind before the theory sees a program. The page will state a theory fact if the definition ever reaches it.

## See also

[`fahr.config`](fahr-config.md), [`libs`](libs-config.md), [memory](../design.md#memory)
