<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>case</code></h1>

*Keywords and statements.*

## Synopsis

```
case value: { }
case value => expr
case a, b, c: { }
case lo..hi: { }
```

## Description

A case of a [`switch`](switch.md). It holds when the switch's value equals one of its values, or falls inside one of its ranges. A case names one value, or several separated by commas, or a range written `a..b`. Only integers have ranges.

A case's body is a block after `:`, as `case 0: { }`, or a single expression or statement after `=>`, as `case 0 => run();`. Both spellings are allowed in either kind of switch; mixing the two in one switch is a warning. In a switch used as a value each arm is one expression, `case 0 => 10`.

## Example

A case takes several values, and a range covers everything between its ends.

```fahr
ngc panic i64 main() {
    panic i64 n = 14;
    panic i64 r = switch (n) {
        case 0, 2, 4 => 1,
        case 10..19 => 2,
        else => 0,
    };
    ret r;
}
```

Result:

```text
exit 2
```

A range is only for integers, so a range on a `bool` is refused.

```fahr-refused
ngc panic i64 main() {
    bool b = true;
    switch (b) {
        case true..false: { }
        default: { }
    }
    ret 0;
}
```

## In HOL4

The `fahr` theory does not yet define `switch` or its cases: they are a surface form, not yet lowered into the theory's statements. The page will state the theory fact once the definition covers it.

## See also

[`switch`](switch.md), [`default`, `else`](default.md), [`fallthrough`](fallthrough.md)
