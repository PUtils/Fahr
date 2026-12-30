<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>fahr.config</code></h1>

*Project config.*

## Synopsis

```
// fahr.config, at the project's root
option
option
...
```

## Description

A project may have a `fahr.config` file at its root, beside `main.fahr`: instructions for the compiler, written as statements in Fahr's own style. It is read by the `frc` launcher, which applies it to every build and check of the project. See [the project config](../design.md#the-project-config).

- **It is optional.** Without it, every option has its default, listed in [the defaults](../default.md). A project with no `fahr.config` builds with the defaults.
- **It lists only what differs** from the defaults. There is no need to restate a default.
- **Each option is stated once.** A second statement of the same option is a compile error. The exception is `recursion`, where one statement may cover some files and another the rest, as long as no file is in both.
- **Comments work** as in Fahr, `//` to the end of the line and `/* ... */`.
- **An option that can differ between files** ends in `all;` for the whole project, or `file { "a.fahr"; "b.fahr"; }` for the files listed. File names are string literals, relative to the `fahr.config` directory.

The options are each on their own reference page:

| Option | Sets |
|---|---|
| [`recursion`](recursion-config.md) | Whether a function may call itself |
| [`order`](order-config.md) | The order of the words in front of a function |
| [`express`](express-config.md) | Whether an overflow mode applies after each operation or once at the end |
| [`default`](default-config.md) | The default channel capacity, array start and rounding |
| [`memory`](memory-config.md) | Whether a file or project is `gc` only or `ngc` only |
| [`cbit`](cbit-config.md) | Swap `&&`, `\|\|` with `&`, `\|`, as in C |
| [`report`](report-config.md) | How `frc` writes errors and warnings |
| [`libs`](libs-config.md), [`version`](version-config.md) | The project's dependencies and how their versions are pinned |
| [`package`](package-config.md), [`publish`](publish-config.md) | A library's name and version, and what its bundle holds, for `frc pack` |
| [`access`](access.md), [`fileerror`](fileerror.md) | The filesystem and network reach, and how a refusal is disclosed |
| `underentry`, `entry` | Where the program starts and what an `Undefined` result does: [the entry point](../design.md#the-entry-point) |

The grammar of the whole file is in [grammar.md](../grammar.md#fahrconfig).

## Example

A `fahr.config` that enables recursion for one file and makes warnings errors, and a program it governs.

```fahr-config
recursion enable all function;
pedantic all;
```

```fahr
host void print(read str text) = 1;
recursive ngc panic i64 fact(i64 in 0..21 n)
    decreases n
{
    ret if (n == 0) 1 else n * fact(n - 1);
}
ngc panic i64 main() {
    panic i64 f = fact(4);
    if (f is Undefined) { ret 1; }
    print(f.toStr() + "\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
24
```

A project with no `fahr.config`, or an empty one, builds with every default.

```fahr-config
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

The `fahr` theory does not cover `fahr.config`: the file is a launcher and compiler concern, read and applied by the build, and it is not part of the theory's value or kind. The page will state a theory fact if the definition ever reaches it.

## See also

[the project config](../design.md#the-project-config), [default.md](default.md), [grammar.md](../grammar.md#fahrconfig)
