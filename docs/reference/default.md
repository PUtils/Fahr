<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>default</code>, <code>else</code> in a switch</h1>

*Keywords and statements.*

## Synopsis

```
switch (value) { case ...: { } default: { } }
switch (value) { case ...: { } else { } }
```

## Description

The arm of a [`switch`](switch.md) that runs when no [`case`](case.md) holds. It is optional in a statement switch: a value that no case matches simply does nothing. A switch used as a value must cover every value, so it needs a `default` or an `else`.

`default:` and `else { }` are two spellings of the same arm, and either may be written. `else` with no `:` reads like the `else` of an `if`, a small quirk kept because it reads well. Both a `default` and an `else` in one switch is a compile error.

## Example

A value-switch gives its `else` arm when no case matches.

```fahr
ngc panic i64 main() {
    panic i64 op = 7;
    panic i64 r = switch (op) {
        case 0 => 10,
        case 1 => 20,
        else => 99,
    };
    ret r;
}
```

Result:

```text
exit 99
```

`default:` and `else { }` stand for the same arm.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    panic i64 op = 7;
    switch (op) {
        case 0: { print("zero\n"); }
        default: { print("via default\n"); }
    }
    switch (op) {
        case 0: { print("zero\n"); }
        else { print("via else\n"); }
    }
    ret 0;
}
```

Result:

```text
exit 0
stdout:
via default
via else
```

Both a `default` and an `else` in one switch is refused.

```fahr-refused
ngc panic i64 main() {
    panic i64 op = 1;
    switch (op) { default: { } else { } }
    ret 0;
}
```

## In HOL4

The `fahr` theory does not yet define `switch`: it is a surface form, not yet lowered into the theory's statements. The page will state the theory fact once the definition covers it.

## See also

[`switch`](switch.md), [`case`](case.md), [`fallthrough`](fallthrough.md), [if, else](if.md)
