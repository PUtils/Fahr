<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>toStr()</code></h1>

*Built in.*

## Synopsis

```
value.toStr()
```

## Description

`toStr()` makes a [`str`](str.md) out of a value. It is for integers, written in base ten with a leading `-` when negative, for a `bool`, which gives `"true"` or `"false"`, and for a `str`, which gives itself. It is how a value is put into a [join](string-join.md) or a [template](templates.md), since `+` joins only two `str`.

An `Undefined` value gives `"Undefined"`.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    panic i64 n = -42;
    modulo u8 b = 200;
    print(n.toStr() + " " + b.toStr() + "\n");
    print(true.toStr() + " " + false.toStr() + "\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
-42 200
true false
```

## In HOL4

In the `fahr` theory the expression is `ToStr c e`, and `to_text` turns the value into its code points, with `int_str` for an integer, `bool_str` for a `bool` and `undefined_str` for `Undefined`: see the `fahr` and `fahrStr` theories in [hol/](../../hol).

## See also

[`str`](str.md), [`+` join](string-join.md), [templates](templates.md), [`count()`](count.md)
