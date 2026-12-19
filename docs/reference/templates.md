<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> String templates</h1>

*Concepts.*

## Synopsis

```
`text ${a} more ${b} text`
```

## Description

A template is text in backticks with values put in by `${}`. Each `${e}` is any expression, turned into text with [`toStr()`](to-str.md) and joined into the surrounding text. The whole template is a [`str`](str.md).

A template is only shorter notation: `` `${a} and ${b}` `` means `("" + (a).toStr() + " and " + (b).toStr() + "")`, a chain of [joins](string-join.md). So a template holds a value the same way a join does, and follows the same rule about a bounded length.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    str name = "Ada";
    panic i64 age = 36;
    print(`${name} is ${age}`);
    print("\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
Ada is 36
```

## In HOL4

A template is its desugaring: the `Join` and `ToStr` expressions of the `fahr` theory, one `ToStr` around each inserted value: see the `fahr` theory in [hol/](../../hol).

## See also

[`str`](str.md), [`+` join](string-join.md), [`toStr()`](to-str.md), [escapes](escapes.md)
