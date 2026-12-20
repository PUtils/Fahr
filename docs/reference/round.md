<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>round</code></h1>

*Built in.*

## Synopsis

```
round(x, way)
```

## Description

`round(x, way)` makes a float `x` whole. The first argument is a float, [`f32`](f32.md) or [`f64`](f64.md); the second is one of six ways, written as a bare word. The result is what it goes to, an integer such as `panic i64` or a float.

| Way | Gives |
|---|---|
| `ceiling` | The next whole number up |
| `floor` | The next whole number down |
| `banker` | The nearest, and a half goes to the even one: 2.5 gives 2 |
| `close` | The nearest, and a half goes away from 0, as learned in school: 2.5 gives 3 |
| `zero` | The next whole number towards 0 |
| `away` | The next whole number away from 0 |

The way is always named: `round(x)` is a compile error, since a float never becomes an integer without one. `round` is for a float only, not an integer, and the way is one of the six words, not a variable. A NaN rounded into a `panic` integer is `Undefined`.

## Example

```fahr
host void print(read str t) = 1;
ngc panic i64 main() {
    f64 x = 2.5;
    print(round(x, floor).toStr() + " " + round(x, ceiling).toStr() + " " + round(x, banker).toStr() + " " + round(x, close).toStr() + "\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
2 3 2 3
```

A `round` without a way is refused.

```fahr-refused
ngc panic i64 main() {
    f64 a = 2.7;
    ret round(a);
}
```

`round` is for a float, so an integer is refused.

```fahr-refused
ngc panic i64 main() {
    panic i64 a = 2;
    ret round(a, floor);
}
```

## In HOL4

The `fahr` theory does not yet cover floats, so `round` has no HOL4 fact yet. See the `fahr` theory in [hol/](../../hol).

## See also

[`f32`](f32.md), [`f64`](f64.md), [`as`, and casts](as.md)
