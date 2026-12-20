<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>fallthrough</code></h1>

*Keywords and statements.*

## Synopsis

```
case ...: { ...; fallthrough; }
```

## Description

Written at the end of a [`case`](case.md) in a [`switch`](switch.md), it runs on into the next case's body, whatever that case's own values or range, as in Go. A case otherwise ends by itself, so `fallthrough;` is how one case continues into another.

It is a statement, written last in a case whose body is a block. It is not for a switch used as a value, where each arm is one expression and there is nothing to fall into.

## Example

Case `0` falls through into case `1`, which then ends by itself.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    panic i64 op = 0;
    switch (op) {
        case 0: { print("a\n"); fallthrough; }
        case 1: { print("b\n"); }
        default: { print("c\n"); }
    }
    ret 0;
}
```

Result:

```text
exit 0
stdout:
a
b
```

A switch used as a value cannot fall through.

```fahr-refused
ngc panic i64 main() {
    panic i64 op = 0;
    panic i64 r = switch (op) {
        case 0 => fallthrough,
        else => 1,
    };
    ret r;
}
```

## In HOL4

The `fahr` theory does not yet define `switch` or `fallthrough`: they are a surface form, not yet lowered into the theory's statements. The page will state the theory fact once the definition covers it.

## See also

[`switch`](switch.md), [`case`](case.md), [`default`, `else`](default.md), [`break`](break.md)
