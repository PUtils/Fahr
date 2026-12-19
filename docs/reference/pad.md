<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>padStart()</code>, <code>padEnd()</code></h1>

*Built in.*

## Synopsis

```
s.padStart(n, p)
s.padEnd(n, p)
```

## Description

`padStart(n, p)` gives a copy of a [`str`](str.md) grown to `n` code points by putting the filler `p` in front of it, and `padEnd(n, p)` by putting it after. The filler `p` is repeated and then cut so the result is exactly `n` code points long, counting code points, not bytes. If the string is already `n` or longer, or `p` is empty, it is given back unchanged.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    print("7".padStart(3, "0") + "|" + "7".padEnd(4, "xy") + "\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
007|7xyx
```

## In HOL4

In the `fahrStr` theory `filler` builds the padding, `p` repeated and cut to the missing length, and `pad_start` puts it before the string while `pad_end` puts it after: see the `fahrStr` theory in [hol/](../../hol).

## See also

[`str`](str.md), [`trim`](trim.md), [`repeat`](repeat.md), [`slice`](slice.md)
