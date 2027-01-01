<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>str</code> text</h1>

*Types.*

## Synopsis

```
str name = "value";
```

## Description

A `str` is immutable text, written in double quotes, and is UTF-8 inside. It needs no [overflow mode](../design.md#overflow-modes), since it is not a number. Each `str` owns its own bytes, and is copied when it is handed on, unless a function borrows it to read with `read`.

`s.len` is its length in bytes, and [`s.count()`](count.md) is its length in code points; the two differ once a character takes more than one byte. A `str` is walked code point by code point with [`for (T c in s)`](for-each.md).

The methods on a `str`, such as [`upper`](upper-lower.md), [`slice`](slice.md) and [`replace`](replace.md), come from a library, and only the ones a program uses are compiled into it. Two strings are joined with [`+`](string-join.md), and compared with `==`, `<` and the rest, by code point. Case and whitespace come from one Unicode table, so `"Straße".upper()` is `"STRASSE"`.

Each `str` has a length bound the compiler works out over the whole program, so the room for it is known ahead of time. A `str` that could grow without end, such as one joined to itself in an unbounded loop, is a compile error. A local `str` is given a bound of its own with [`most`](most.md), which is how a loop builds text.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    str s = "héllo";
    print(s + "\n");
    print(s.len.toStr() + " " + s.count().toStr() + "\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
héllo
6 5
```

A `str` joined to itself in an unbounded loop has no length bound, and is refused.

```fahr-refused
ngc panic i64 main() {
    str s = "x";
    unbound while (true) { s = s + s; }
    ret 0;
}
```

## In HOL4

In the `fahr` theory a `str` value is `Str cs`, a list of code points, and a literal `Chars cs` evaluates to it. `bytes s` is `s.len`, `code_point c` says which numbers are code points, and `utf8 c` gives a code point's UTF-8 bytes: see the `fahr` and `fahrStr` theories in [hol/](../../hol).

## See also

[`+` join](string-join.md), [`most`](most.md), [`split`, `join`](split.md), [`decode`, `encode`](decode.md), [templates](templates.md), [`count()`](count.md), [`for` each](for-each.md), [escapes](escapes.md), [character literals](char-literal.md)
