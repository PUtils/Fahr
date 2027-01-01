<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>most</code>: a str's own bound</h1>

*Types.*

## Synopsis

```
str out = "" most 4096;
out = keep(out + piece) else { ... };
```

## Description

A [`str`](str.md) has a bound the compiler works out over the whole program, and one that could grow without end, such as one joined to itself in a loop, is refused. `most N` after a local `str`'s value gives it a bound of its own instead: it holds at most `N` bytes, counted as [`s.len`](str.md) counts them, and `N` is a whole number from 1 up to 16777216. It is how a loop builds text.

Every value put in it is held to `N`, the first value, and each one after with `=`, a join or a [template](templates.md) alike. Where the compiler can show that a value always fits, because its own bound is at most `N`, it is put there as any value is. Where the value could be longer, the write needs an `else` block after the value, or [`skip`](skip.md), as a value that could be [`Undefined`](undefined.md) does. If it does not fit, the variable keeps what it had, and the `else` runs. An `else` on a first value that does not fit finds the variable empty. An `else` on a value that always fits does nothing, and is refused.

The bound is the variable's room: a function that gives it back gives its callers a `str` with that bound. `most` has this meaning only here, and is an ordinary name elsewhere. Only a local `str` with a value takes a `most`: a parameter, a field, a global or a function's type does not. A `str` with a `most` cannot have its address taken, and is lent to `edit` only to a function that writes no more than `N` bytes in it.

A value made in a loop's turn is freed when the turn ends, so one kept in a variable from before the loop is copied out with [`keep()`](keep.md).

## Example

A loop adds a star a turn, up to eight of them. The ninth does not fit, and the `else` gives back what there is.

```fahr
ngc str stars(i64 in 0..100 n) {
    str out = "" most 8;
    for (i64 in 0..100 i = 0; i < n; i++) {
        out = keep(out + "*") else { ret out; };
    }
    ret out;
}

ngc panic i64 main() {
    str few = stars(3);
    str many = stars(20);
    panic i64 r = few.len + many.len * 10;
    if (r is Undefined) { ret 0; }
    ret r;
}
```

Result:

```text
exit 83
```

## Refused

A value that could be longer than the `most`, with no `else`.

```fahr-refused
ngc panic i64 main() {
    str out = "" most 4;
    str p = "abc";
    out = out + p;
    ret out.len;
}
```

An `else` on a value that always fits.

```fahr-refused
ngc panic i64 main() {
    str out = "ab" most 4 else { ret 1; };
    ret out.len;
}
```

A `most` on anything but a `str`.

```fahr-refused
ngc panic i64 main() {
    panic i64 x = 1 most 3;
    ret x;
}
```

## In HOL4

The `fahrStr` theory has no bound on a `str`, so frc's HOL4 form does not take an `else` on one: `frc prove` and `frc hol` refuse a program that has one. A `most` whose values always fit is a `str` as any other. See the `fahrStr` theory in [hol/](../../hol).

## See also

[`str`](str.md), [`keep()`](keep.md), [`+` join](string-join.md), [templates](templates.md), [`Undefined`](undefined.md), [`skip`](skip.md)
