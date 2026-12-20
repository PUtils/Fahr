<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Operator precedence</h1>

*Concepts.*

## Synopsis

```
a + b * c       // b * c first: * binds tighter than +
x && 1 == 0     // (x && 1) == 0: a bit operation binds tighter than a comparison
```

## Description

When an expression has more than one operator and no parentheses say otherwise, precedence decides which operator groups first, and associativity decides the order among operators of the same level. The rule is Rust-like, not C-like, so a bit operation binds tighter than a comparison.

Highest precedence first:

| | Operators |
|---|---|
| 1 | `x#n`, `x##n`, postfix |
| 2 | Unary `!`, `~`, `-`, then `as` |
| 3 | `*`, `/`, `%` |
| 4 | `+`, `-` |
| 5 | `<<`, `>>`, `<<\|`, `\|>>` |
| 6 | `&&`, bitwise and |
| 7 | `^` |
| 8 | `\|\|`, bitwise or |
| 9 | `==`, `!=`, `<`, `<=`, `>`, `>=`, `is`, `in`, which do not chain; then `not` |
| 10 | `&`, logical and |
| 11 | `\|`, logical or |
| 12 | `implies`, then `iff` |
| 13 | `?:`, which chains to the right |
| 14 | `with`, whose value reaches to the end |

A few consequences worth keeping in mind:

- `&&` and `\|\|` are *bitwise* here, and `&` and `\|` are *logical*, the reverse of C. See [bit operations](../design.md#bit-operations).
- The word `not` (level 9) binds more loosely than the symbol `!` (level 2): `!a == b` is `(!a) == b`, while `not a == b` is `not (a == b)`. See [names and returns](../design.md#names-and-returns).
- The comparisons at level 9 do not chain, so `a < b < c` is a compile error, not `(a < b) < c`.

Parentheses override all of this: a parenthesized expression is worked out first.

## Example

Multiplication binds tighter than addition, so `2 + 3 * 4` is `2 + (3 * 4)`, which is 14.

```fahr
ngc panic i64 main() {
    ret 2 + 3 * 4;
}
```

Result:

```text
exit 14
```

Parentheses change the grouping: `(2 + 3) * 4` is 20.

```fahr
ngc panic i64 main() {
    ret (2 + 3) * 4;
}
```

Result:

```text
exit 20
```

A bit operation binds tighter than a comparison, so `x && 1 == 0` is `(x && 1) == 0`, where C would read it as `x && (1 == 0)`. With `x` of 3, `x && 1` is 1, and `1 == 0` is false, so the program returns 7.

```fahr
ngc panic i64 main() {
    modulo u8 x = 3;
    bool r = x && 1 == 0;
    ret if (r) 2 else 7;
}
```

Result:

```text
exit 7
```

## Notes

Precedence settles grouping only; the order in which the operands are *evaluated* is a separate rule. Operands are worked out left to right, and the second side of `&&`, `\|\|` and `?:` is worked out only when it is needed: see [the order things are worked out](../design.md#the-order-things-are-worked-out).

## In HOL4

Precedence is not a construct of the `fahr` theory. It is a rule of the reader, which turns the source into a tree of `Bin op exp exp`, `Compare cmp dest exp exp` and the other expression forms; by the time the `fahr` theory in [hol/](../../hol) works over that tree, the grouping is already fixed, and there is no precedence fact of its own to state. So this concept is not covered by the theory.

## See also

[bit operations](../design.md#bit-operations), [`in`, `..`](in.md), [`as`, and casts](as.md), [overflow modes](overflow-modes.md)
