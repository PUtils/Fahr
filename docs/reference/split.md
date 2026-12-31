<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>split()</code>, <code>join()</code></h1>

*Built in.*

## Synopsis

```
list<str> parts = s.split(sep);
str whole = xs.join(sep);
```

## Description

`s.split(sep)` gives a [`list<str>`](list.md) of the pieces of `s` between each `sep`, from the left. Every `sep` splits, so a `sep` at the start, at the end, or next to another gives an empty piece, and a string with no `sep` in it is one piece, itself: `"a,,b".split(",")` is `["a", "", "b"]`, and `"".split(",")` is `[""]`. After a match the search goes on past it, so `"aaa".split("aa")` is `["", "a"]`. With `sep` empty, each code point is a piece, and `"".split("")` is `[]`.

The list is new, and it goes into a variable: it is the value of a declaration, of `=`, or of `ret`, as a list that a function gives back is. Each piece is kept as a `str` in a list is, with room for as long as `s` can be.

`xs.join(sep)` gives one `str`: the elements of the array `xs`, in order, with `sep` between each two. Its elements are `str`: a number becomes one with [`toStr()`](to-str.md) first. The array's length is part of its type, which is how the room for the result is known: its elements' room times the length, and the separators.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    list<str> parts = "a,,b,".split(",");
    for (str p in parts) { print(`[${p}]`); }
    str[3] names = ["ada", "bob", "carol"];
    print(`\n${names.join(", ")}\n`);
    ret parts.len;
}
```

Result:

```text
exit 4
stdout:
[a][][b][]
ada, bob, carol
```

## Refused

What `split` gives is put in a variable, as with any list made for the program.

```fahr-refused
ngc panic i64 main() {
    str s = "a,b";
    ret s.split(",").len;
}
```

`join` takes an array of `str`.

```fahr-refused
host void print(read str text) = 1;
ngc panic i64 main() {
    panic i64[2] a = [1, 2];
    print(a.join(","));
    ret 0;
}
```

`join` on a `list<str>`, and on an array whose length the function does not know, such as a `read str[]` parameter, is not compiled yet: neither length is bounded where it is joined, so the room for the result is not known.

```fahr-refused
host void print(read str text) = 1;
ngc panic i64 main() {
    list<str> xs = ["a", "b"];
    print(xs.join(","));
    ret 0;
}
```

## In HOL4

The `fahrStr` theory has no `split` or `join` yet, so frc's HOL4 form does not take them: `frc prove` and `frc hol` refuse a program that has either. See the `fahrStr` theory in [hol/](../../hol).

## See also

[`str`](str.md), [`list`](list.md), [`+` join](string-join.md), [`toStr()`](to-str.md), [`replace`](replace.md)
