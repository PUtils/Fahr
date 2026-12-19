<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>+</code> on <code>str</code></h1>

*Concepts.*

## Synopsis

```
a + b
```

## Description

`+` joins two [`str`](str.md), giving a new one with the second's code points after the first's. It joins only two `str`: `"a" + 1` is a compile error, not a silent coercion the way JavaScript does it. A value is made into a `str` first with [`toStr()`](to-str.md), so a number is joined as `"n = " + n.toStr()`.

The result is a fresh `str`, since a `str` is immutable. Its length is the sum of the two lengths, which the compiler works out, so a `str` joined to itself in an unbounded loop, whose length it cannot bound, is refused. For putting values into text in one step, a [template](templates.md) is shorter.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    str name = "Ada";
    panic i64 n = 7;
    print("hello, " + name + "\n");
    print("n = " + n.toStr() + "\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
hello, Ada
n = 7
```

Joining a `str` to a number without `toStr()` is a compile error.

```fahr-refused
ngc panic i64 main() {
    str s = "a" + 1;
    ret 0;
}
```

## In HOL4

In the `fahr` theory the expression is `Join a b`; it evaluates both sides, and when both are `Str`, gives `Str (x ++ y)`, and otherwise `Refuse`: see the `fahr` theory in [hol/](../../hol).

## See also

[`str`](str.md), [templates](templates.md), [`toStr()`](to-str.md), [`+` addition](add.md)
