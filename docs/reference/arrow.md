<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>=&gt;</code> the arm arrow</h1>

*Operators.*

## Synopsis

```
case value => expr
pattern => expr
```

## Description

Separates an arm from its result in a [`match`](match.md) or a [`switch`](switch.md) used as a value: `case 1 => 20` and `Shape.circle c => c.r`. It is used nowhere else. It is not implication, which is written [`implies` or `==>`](../design.md#implication-and-equivalence), because `=>` sits too close to `>=`; and the equivalence arrow `<=>` is left unused for the same reason, next to `<=`.

An arm whose body is a block, `case 1: { ... }`, uses `:` and braces instead; the arrow is for arms that give a value.

## Example

```fahr
ngc panic i64 main() {
    panic i64 op = 1;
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
exit 20
```

## In HOL4

The `fahr` theory does not yet define `match` or `switch`: they are surface forms, not yet lowered into the theory's statements, so the arrow that joins their arms has no construct of its own there yet. The page will state the theory fact once the definition covers it.

## See also

[`match`](match.md), [`switch`](switch.md), [`case`](case.md), [`default`, `else` in a switch](default.md)
