<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>iff</code>, <code>&lt;==&gt;</code></h1>

*Operators.*

## Synopsis

```
a iff b
a <==> b
```

## Description

Logical equivalence of two [`bool`](bool.md) values, giving a `bool`: true when the two sides are the same, false when they differ. It is the same as `==` on `bool`. `iff` and `<==>` are two spellings of the one operator, and mean exactly the same. `<=>` is not used for it, as it sits too close to `<=`: see [`<=>`](equivalence-arrow.md). Both sides must be `bool`. Unlike [`and`](and.md), [`or`](or.md) and [`implies`](implies.md), it always works out both sides.

**It binds looser than [`implies`](implies.md), and does not chain:** `a iff b iff c` is a compile error. Equivalence joins exactly two sides; write `(a iff b) iff c` to say which pairing is meant. `a implies b iff c` is `(a implies b) iff c`. See [operator precedence](precedence.md).

## Example

Two equal bools are equivalent, so `true iff true` is true and this returns 1.

```fahr
ngc panic i64 main() {
    bool a = true;
    bool b = true;
    ret (a iff b) ? 1 : 0;
}
```

Result:

```text
exit 1
```

Sides that differ are not equivalent; `<==>` is the same operator.

```fahr
ngc panic i64 main() {
    ret (true <==> false) ? 1 : 0;
}
```

Result:

```text
exit 0
```

Equivalence does not chain, so three sides in a row are refused.

```fahr-refused
ngc void f() {
    bool x = true iff true iff true;
}
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

The `fahr` theory has no node for equivalence, and the compiler does not yet put `iff` into the theory's form, so a contract that must be proved cannot use it yet; at run time it is an ordinary boolean operator. The page will state the theory fact once the definition covers it.

## See also

[`implies`](implies.md), [`==`](equal.md), [`and`](and.md), [`or`](or.md), [`<=>`](equivalence-arrow.md), [implication and equivalence](../design.md#implication-and-equivalence)
