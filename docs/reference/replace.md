<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>replace()</code>, <code>replaceFirst()</code>, <code>replaceLast()</code>, <code>replaceIndex[n]()</code></h1>

*Built in.*

## Synopsis

```
s.replace(p, t)
s.replaceFirst(p, t)
s.replaceLast(p, t)
s.replaceIndex[n](p, t)
```

## Description

These give a copy of a [`str`](str.md) with the string `p` swapped for `t`. `replace(p, t)` changes every match, `replaceFirst(p, t)` only the first, `replaceLast(p, t)` only the last, and `replaceIndex[n](p, t)` only the `n`th, counting matches from 0. The matches are the ones [`indexOf`](index-of.md) would find, left to right and not overlapping.

`replaceIndex` is written with the match number in brackets before the arguments. A negative `n` is refused, and an `n` past the last match changes nothing.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    str s = "a.b.c.d";
    print(s.replace(".", "-") + "\n");
    print(s.replaceFirst(".", "-") + "|" + s.replaceLast(".", "-") + "\n");
    print(s.replaceIndex[1](".", "-") + "\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
a-b-c-d
a-b.c.d|a.b.c-d
a.b-c.d
```

## In HOL4

In the `fahrStr` theory `swap` walks the string, replacing a match when a predicate on its number holds: `replace_all` takes every match, `replace_first` match 0, `replace_last` the last, and `replace_index n` match `n`, which is `NONE` below zero: see the `fahrStr` theory in [hol/](../../hol).

## See also

[`str`](str.md), [`indexOf`](index-of.md), [`slice`, `at`](slice.md), [`upper`, `lower`](upper-lower.md)
