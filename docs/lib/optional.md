# API reference - optional.ifahr

Questions to ask an `option`, and ways to change what it holds without taking it apart. A `match`, a
call's fallback and `?` are the language's own ways to reach the value; these are for the cases they
make long, such as handing the answer on to a function that wants a `bool` or a `result`.

Capabilities: none.

## Functions

### isSome
Whether `o` holds a value.

```fahr
ngc bool isSome<T>(option<T> o)
```

### isNone
Whether `o` holds nothing.

```fahr
ngc bool isNone<T>(option<T> o)
```

### someOr
The value `o` holds, or `fallback` when it holds nothing.

```fahr
ngc T someOr<T>(option<T> o, T fallback)
```

### someOrErr
`ok` with the value `o` holds, or `err` with `e` when it holds nothing.

```fahr
ngc result<T, E> someOrErr<T, E>(option<T> o, E e)
```

### mapSome
`some` with what `f` makes of the value `o` holds, or `none` when it holds nothing.

```fahr
ngc option<U> mapSome<T, U>(option<T> o, U fn(T) f)
```

