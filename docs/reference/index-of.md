<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>indexOf()</code>, <code>lastIndexOf()</code>, <code>includes()</code>, <code>startsWith()</code>, <code>endsWith()</code></h1>

*Built in.*

## Synopsis

```
s.indexOf(p)
s.lastIndexOf(p)
s.includes(p)
s.startsWith(p)
s.endsWith(p)
```

## Description

These search a [`str`](str.md) `s` for another string `p`. `indexOf(p)` gives the code-point position of the first place `p` is found, and `lastIndexOf(p)` the last; both give `-1` when `p` is not there. `includes(p)` gives a [`bool`](bool.md), whether `p` is found at all, `startsWith(p)` whether `s` begins with `p`, and `endsWith(p)` whether `s` ends with it. Positions count code points, not bytes.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    str s = "banana";
    print(s.indexOf("a").toStr() + " " + s.lastIndexOf("a").toStr() + "\n");
    print(s.includes("nan").toStr() + " " + s.startsWith("ban").toStr() + " " + s.endsWith("na").toStr() + "\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
1 5
true true true
```

## In HOL4

In the `fahrStr` theory `matches` lists every place `p` is found; `index_of` is the first or `-1`, `last_index` the last, `includes` whether there is one, and `starts_with` and `ends_with` test a prefix of the string or of its reverse: see the `fahrStr` theory in [hol/](../../hol).

## See also

[`str`](str.md), [`slice`, `at`](slice.md), [`replace`](replace.md), [`count()`](count.md)
