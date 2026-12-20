<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>in</code>, <code>..</code></h1>

*Keywords and statements.*

## Synopsis

```
value in low..high
```

## Description

`low..high` writes a range, from `low` up to but not including `high`. `value in low..high` is a `bool`: it holds when `value` is at least `low` and below `high`. The ends are numbers, or expressions in parentheses.

The test is how a range is learnt. After `if (i in 0..n)` the compiler knows, inside the `if`, that `i` is between `0` and `n`, so `i` can index an array of length `n` with no further check. The same `low..high` form names a [range type](../design.md#number-widths), `i64 in 0..100`, and a [`case`](case.md) that covers a span, `case 10..19`.

## Example

The test proves the index, so `a[i]` needs no run-time check.

```fahr
ngc panic i64 main() {
    i64 in 0..100[4] a = 0;
    a[0] = 10; a[1] = 20; a[2] = 30; a[3] = 40;
    panic i64 i = 2;
    if (i in 0..4) {
        ret a[i];
    }
    ret 0;
}
```

Result:

```text
exit 30
```

## In HOL4

The test is `In d e low high` in the `fahr` theory: `eval` works `e` out in destination `d`, and the result is `Bool` true when the number is at least `low` and below `high`. See the `fahr` theory in [hol/](../../hol).

## See also

[`case`](case.md), [`<` less than](less.md), [`for (T x in xs)`](for-each.md)
