<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>()</code> call and grouping</h1>

*Operators.*

## Synopsis

```
f(a, b)
(expr)
```

## Description

Parentheses do two things. After a function's name they are a call, `f(a, b)`, giving the function's result; a call is the one expression that is also allowed to stand alone as a statement. Around an expression they are grouping, `2 * (3 + 4)`, which changes nothing but the order of work: the inside is worked out first, overriding [precedence](../design.md#language). Grouping leaves no mark of its own in the tree; it only tells the reader where one expression ends.

A call is a call whether or not the function calls itself. Recursion is refused unless [`fahr.config`](../design.md#the-project-config) enables it, and is then bounded or `unbound`: see [recursion](../design.md#recursion).

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 twice(panic i64 n) { ret n * 2; }
ngc panic i64 main() {
    panic i64 r = twice(3) + 1;
    panic i64 g = 2 * (3 + 4);
    print(`${r} ${g}\n`);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
7 14
```

Without the grouping, `2 * 3 + 4` would be 10; the parentheses make it 14.

## In HOL4

A call is `Call dst f args`, which runs `f` on its arguments and, when `dst` names a local, puts the result there; grouping has no construct of its own, since it only guides how an expression is read: see the `fahr` theory in [hol/](../../hol).

## See also

[`+` addition](add.md), [`*` multiplication](multiply.md), [`ret`](ret.md)
