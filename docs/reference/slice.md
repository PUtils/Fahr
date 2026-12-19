<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>slice()</code>, <code>at()</code></h1>

*Built in.*

## Synopsis

```
s.slice(a, b)
s.slice(a)
s.at(i)
```

## Description

`slice(a, b)` gives the part of a [`str`](str.md) from code point `a` up to, but not including, code point `b`; `slice(a)` goes from `a` to the end. `at(i)` gives the one code point at `i`, as a one-character `str`. Positions count code points, not bytes.

A negative position counts from the end, so `slice(-2)` is the last two code points. `slice` keeps its positions inside the string, so a range that runs off an end is cut to fit and never fails. `at`, like an array index, must be proved to be inside the string: a bare `at(i)` is refused, and `i` is first tested, as in `if (i in 0..s.count())`.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    str s = "héllo";
    print(s.slice(0, 2) + "|" + s.slice(-2) + "|" + s.slice(2) + "\n");
    panic i64 i = 1;
    if (i in 0..s.count()) { print(s.at(i) + "\n"); }
    ret 0;
}
```

Result:

```text
exit 0
stdout:
hé|lo|llo
é
```

An `at` whose position is not proved inside the string is refused.

```fahr-refused
ngc panic i64 main() {
    str s = "hi";
    panic i64 i = 5;
    str c = s.at(i);
    ret 0;
}
```

## In HOL4

In the `fahrStr` theory `clip` fixes a position, counting from the end when below zero and keeping it inside the string; `slice` takes the code points between two clipped positions, and `at i s` is `SOME` of the one code point when `i` is inside and `NONE` otherwise: see the `fahrStr` theory in [hol/](../../hol).

## See also

[`str`](str.md), [`count()`](count.md), [`indexOf`](index-of.md), [`replace`](replace.md)
