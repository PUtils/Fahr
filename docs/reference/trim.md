<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>trim()</code>, <code>trimStart()</code>, <code>trimEnd()</code></h1>

*Built in.*

## Synopsis

```
s.trim()
s.trimStart()
s.trimEnd()
```

## Description

`trim()` gives a copy of a [`str`](str.md) with the whitespace removed from both ends, `trimStart()` from the start only, and `trimEnd()` from the end only. What counts as whitespace is Unicode's, taken from the same table the case methods use, so it is not only the ASCII space and tab. Whitespace in the middle is left as it is.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    str a = "  hi  ";
    print(a.trim() + "|" + a.trimStart() + "|" + a.trimEnd() + "|\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
hi|hi  |  hi|
```

## In HOL4

In the `fahrStr` theory `trim_start` drops the leading code points for which `white` holds, `trim_end` does the same from the end, and `trim` is the two together: see the `fahrStr` and `fahrUnicode` theories in [hol/](../../hol).

## See also

[`str`](str.md), [`upper`, `lower`](upper-lower.md), [`padStart`, `padEnd`](pad.md), [`slice`](slice.md)
