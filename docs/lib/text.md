# API reference - text.ifahr

Text beyond the methods every `str` has: questions about a `str`, and what two have in common. Positions and
pieces are whole code points, as `slice` and `at` count them.

Capabilities: none.

## Functions

### isBlank
Whether `s` is empty, or only white space.

```fahr
ngc bool isBlank(read str s)
```

### commonPrefix
The longest start that `a` and `b` have in common, in whole code points: `""` when their first code points differ.

```fahr
ngc str commonPrefix(read str a, read str b)
```

### commonSuffix
The longest end that `a` and `b` have in common, in whole code points.

```fahr
ngc str commonSuffix(read str a, read str b)
```

