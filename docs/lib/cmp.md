# API reference - cmp.ifahr

Comparing two values of any type that has `<` and `==`: integers of every width and mode, floats and `str`.
An `Undefined` comes before every number, and the smaller or larger of two values is `Undefined` when either
is. A float that is not a number is not before, after or the same as anything, so it is `greater` than all.

Capabilities: none.

## Enums

### Order
Where one value is against another.

```fahr
enum Order {
    less, equal, greater;
}
```

## Functions

### compare
Where `a` is against `b`.

```fahr
ngc Order compare<T>(T a, T b)
```

### min
The smaller of `a` and `b`, and `a` when they are the same.

```fahr
ngc T min<T>(T a, T b)
```

### max
The larger of `a` and `b`, and `a` when they are the same.

```fahr
ngc T max<T>(T a, T b)
```

### limit
`x`, kept from `lo` up to `hi`: `lo` when it is below, `hi` when it is above. `lo` should not be above `hi`.

```fahr
ngc T limit<T>(T x, T lo, T hi)
```

### between
Whether `x` is from `lo` up to `hi`, both of them included.

```fahr
ngc bool between<T>(T x, T lo, T hi)
```

