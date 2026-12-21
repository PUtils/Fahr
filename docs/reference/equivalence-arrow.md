<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>&lt;=&gt;</code> the equivalence arrow</h1>

*Operators.*

## Synopsis

```
a <=> b      // not a Fahr operator — write a iff b
```

## Description

`<=>` is not an operator in Fahr. Equivalence is written [`iff` or `<==>`](iff.md); `<=>` is left unused because it sits too close to [`<=`](at-most.md), just as `=>` is kept for the [`match` and `switch` arms](arrow.md) rather than for implication.

Written in an expression, `<=>` reads as `<=` followed by `>` — a chained comparison. Fahr does not chain comparisons: in `a <= b > c` the second comparison would compare a `bool` with `c`, which is almost never meant, so it is refused. A program that writes `<=>` is therefore a compile error, pointing at the chained comparison.

## Example

`<=>` is refused.

```fahr-refused
ngc void f() {
    bool b = true <=> false;
}
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

`<=>` is not a token the language accepts, so the `fahr` theory has nothing for it. For the theory status of equivalence itself, see [`iff`](iff.md).

## See also

[`iff`, `<==>`](iff.md), [`implies`, `==>`](implies.md), [`<=` at most](at-most.md), [the arm arrow `=>`](arrow.md), [implication and equivalence](../design.md#implication-and-equivalence)
