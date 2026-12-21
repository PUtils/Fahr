<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>map&lt;K,V&gt;</code></h1>

*Types.*

## Synopsis

```
map<K, V> m = { k: v };
m.set(k, v);  m.get(k);  m.has(k);  m.len
```

## Description

A built-in hash map from keys of one type to values of another. Each type carries a mode where it is a number, as `map<str, panic i64>`. A literal `{ "a": 1, "b": 2 }` gives a map its pairs; an empty map is `{ }` with its types known from the variable. A [`for (K k, V v in m)`](for-each.md) loop visits the pairs.

| Method | What it does |
|---|---|
| `m.set(k, v)` | add the pair, or replace the value at `k` |
| `m.get(k)` | the value at `k`, as an [`option`](option.md) |
| `m.has(k)` | whether `k` is present, a [`bool`](bool.md) |
| `m.remove(k)` | remove the pair at `k` |
| `m.len` | how many pairs it holds (a value, not a call) |

`get` gives an [`option`](option.md), `none` when the key is absent; a [call's fallback](fallback.md), `m.get(k){V d}`, reads the value or uses `d`.

**A map keeps its keys in insertion order, and a loop visits them in that order,** so what a program prints never depends on the hash seed. The seed keys a SipHash-1-3 that decides the internal layout only; it comes from the `entropy` host call at start, or from a seed stated in [`fahr.config`](fahr-config.md), and never changes the order a loop sees. When a map needs a table and there is no memory left for it, the program ends with exit code 125 and no message, as an [`assert`](assert.md) that fails does.

## Example

A map from a literal, a `set`, and `.len`, which is the number of pairs.

```fahr
ngc panic i64 main() {
    map<str, panic i64> m = { "a": 1, "b": 2 };
    m.set("c", 3);
    ret m.len;
}
```

Result:

```text
exit 3
```

A loop visits the pairs in the order they were inserted, the same on every run.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    map<str, panic i64> m = { "x": 1, "y": 2, "z": 3 };
    for (str k, panic i64 v in m) {
        print(`${k}=${v}\n`);
    }
    ret 0;
}
```

Result:

```text
exit 0
stdout:
x=1
y=2
z=3
```

`get` gives an `option`, read here through a fallback; `has` answers whether a key is present.

```fahr
ngc panic i64 main() {
    map<str, panic i64> m = { "a": 1, "b": 2 };
    panic i64 v = m.get("b"){panic i64 -1};
    if (v is Undefined) { ret 0; }
    ret v;
}
```

Result:

```text
exit 2
```

A value must match the map's value type, so a map of numbers given text is refused.

```fahr-refused
ngc panic i64 main() {
    map<str, panic i64> m = { "a": "b" };
    ret 0;
}
```

## In HOL4

The `fahr` theory does not yet cover `map`: it is a built-in compiler-and-runtime type, not part of the theory's `value` or `kind`, which carry numbers, truth values, arrays and structs. The page will state a theory fact once the definition reaches it.

## See also

[`list<T>`](list.md), [`option`](option.md), [`bool`](bool.md), [`for (T x in xs)`](for-each.md), [a call's fallback](fallback.md), [lists and maps](../design.md#lists-and-maps)
