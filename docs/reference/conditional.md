<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>?:</code> conditional value</h1>

*Operators.*

## Synopsis

```
c ? a : b
```

## Description

Gives `a` when the condition `c` is `true`, and `b` otherwise, as in C. The condition is a [`bool`](bool.md), and `a` and `b` are the same type, the type of the whole expression. Only the side chosen is worked out: the other is not touched. It chains to the right, so `x > y ? x : x == y ? 0 : z` reads as `x > y ? x : (x == y ? 0 : z)`.

For a conditional that returns from a function, with its own rules about leaving out the `else`, see `ret if` in [conditional values and returns](../design.md#conditional-values-and-returns).

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    panic i64 a = 3;
    panic i64 b = 7;
    panic i64 big = a > b ? a : b;
    print(`${big}\n`);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
7
```

## In HOL4

The expression is `Choose c a b`, worked out as `bind (truth (eval c)) (\t. if t then eval a else eval b)`, so only the chosen side is evaluated: see the `fahr` theory in [hol/](../../hol).

## See also

[`and`](and.md), [`or`](or.md), [if, else](if.md), [bool](bool.md)
