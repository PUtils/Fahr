<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>cbit</code></h1>

*Project config.*

## Synopsis

```
cbit all ;                              // for the whole project
cbit file { "a.fahr"; }                 // for the files listed
cbit exclude file { "a.fahr"; }         // for every file except those listed
```

## Description

The [`fahr.config`](fahr-config.md) statement that swaps the meanings of `&&`, `||` and `&`, `|`, so that `&&` and `||` are logical and `&` and `|` are bitwise, as in C. See [the project config](../design.md#the-project-config).

Without `cbit`, Fahr's defaults are the other way round: `&` and `|` are the logical operators, and `&&` and `||` are bitwise and work on integers. A `bool` used with `&&` is a compile error in that default. Where `cbit` is in force, a `bool` used with `&&` or `||` is the logical operator, and `&` or `|` is bitwise.

`cbit` is one of the options that can differ between files:

- **`cbit all;`** turns the C meanings on for the whole project.
- **`cbit file { ... }`** turns them on only for the files listed.
- **`cbit exclude file { ... }`** turns them on for every file except those listed.

The swap is purely how the four operators are read; it changes no types or results beyond which operator each token names. The grammar notes this swap too: see [grammar.md](../grammar.md#fahrconfig).

## Example

With `cbit all;`, `&&` and `||` are logical and apply to `bool` values, as in C.

```fahr-config
cbit all;
```

```fahr
ngc panic i64 main() {
    bool a = true;
    bool b = false;
    if (a && (b || a)) {
        ret 0;
    }
    ret 1;
}
```

Result:

```text
exit 0
```

Without `cbit`, `&&` is the bitwise operator and works on integers, so a `bool` used with it is refused.

```fahr-refused
ngc panic i64 main() {
    bool a = true;
    bool b = a && a;
    if (b) {
        ret 0;
    }
    ret 1;
}
```

`cbit exclude file` turns the C meanings on everywhere except the files listed, so a file named in the list keeps the default meaning and is refused for the same use.

```fahr-config
cbit exclude file { "a.fahr"; }
```

```fahr-refused
ngc panic i64 main() {
    bool a = true;
    bool b = a && a;
    ret 0;
}
```

## In HOL4

The `fahr` theory does not cover the `cbit` option: `fahr.config` is read and applied by the launcher, which decides how the four operators are read before the theory sees a program. The page will state a theory fact if the definition ever reaches it.

## See also

[`fahr.config`](fahr-config.md), [the project config](../design.md#the-project-config), [bit operations](../design.md#bit-operations)
