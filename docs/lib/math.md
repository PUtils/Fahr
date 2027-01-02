# API reference - math.ifahr

Functions of floats, correctly rounded: each gives the `f64` nearest the exact answer, with ties to even, so
every machine gives the same bits. They are worked out in Fahr from the IEEE 754 bits of the value. A whole
number from a float is `round(x, way)`, which is built in.

Capabilities: none.

## Functions

### abs
`x` without its sign: `-0.0` gives `0.0`, and a NaN stays a NaN.

```fahr
ngc f64 abs(f64 x)
```

### copySign
`x` with the sign of `sign`, a NaN's included.

```fahr
ngc f64 copySign(f64 x, f64 sign)
```

### isNaN
Whether `x` is a NaN.

```fahr
ngc bool isNaN(f64 x)
```

### isInfinite
Whether `x` is an infinity, of either sign.

```fahr
ngc bool isInfinite(f64 x)
```

### isFinite
Whether `x` is neither a NaN nor an infinity.

```fahr
ngc bool isFinite(f64 x)
```

### nextUp
The smallest `f64` greater than `x`. An infinity above and a NaN stay as they are, and both zeros give the smallest
positive number.

```fahr
ngc f64 nextUp(f64 x)
```

### nextDown
The largest `f64` less than `x`, as `nextUp` is above.

```fahr
ngc f64 nextDown(f64 x)
```

### sqrt
The square root of `x`, correctly rounded. `-0.0` gives `-0.0`, a number below 0 gives a NaN, and an infinity
above gives itself.

```fahr
ngc f64 sqrt(f64 x)
```

