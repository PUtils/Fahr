# API reference - outcome.ifahr

Questions to ask a `result`, and ways to change what it holds without taking it apart. A `match` and `?`
are the language's own ways to reach the value or pass the error on; these are for the cases they make
long, such as keeping only the value, or giving an error a type of the caller's.

Capabilities: none.

## Functions

### isOk
Whether `r` is `ok`.

```fahr
ngc bool isOk<T, E>(result<T, E> r)
```

### isErr
Whether `r` is `err`.

```fahr
ngc bool isErr<T, E>(result<T, E> r)
```

### okOr
The value `r` holds when it is `ok`, or `fallback` when it is `err`.

```fahr
ngc T okOr<T, E>(result<T, E> r, T fallback)
```

### okValue
`some` with the value of an `ok`, and `none` for an `err`.

```fahr
ngc option<T> okValue<T, E>(result<T, E> r)
```

### errValue
`some` with the error of an `err`, and `none` for an `ok`.

```fahr
ngc option<E> errValue<T, E>(result<T, E> r)
```

### mapOk
`ok` with what `f` makes of the value of an `ok`; an `err` is given on as it is.

```fahr
ngc result<U, E> mapOk<T, U, E>(result<T, E> r, U fn(T) f)
```

### mapErr
`err` with what `f` makes of the error of an `err`; an `ok` is given on as it is.

```fahr
ngc result<T, F> mapErr<T, E, F>(result<T, E> r, F fn(E) f)
```

