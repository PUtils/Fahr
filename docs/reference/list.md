<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>list&lt;T&gt;</code></h1>

*Types.*

## Synopsis

```
list<T> xs = [a, b, c];
xs.push(x);  xs.pop();  xs.get(i);  xs.len
```

## Description

A built-in linked list of elements of one type. The element type carries a mode, as a variable does — `list<panic i64>`, not `list<i64>`. A literal `[3, 1, 2]` gives a list its elements in order, and a [`for (T x in xs)`](for-each.md) loop visits them front to back.

A list is reached through its methods, not with `[]`:

| Method | What it does |
|---|---|
| `xs.push(x)` | add `x` at the back |
| `xs.pop()` | remove the back and give it, as an [`option`](option.md) |
| `xs.pushFront(x)` | add `x` at the front |
| `xs.popFront()` | remove the front and give it, as an `option` |
| `xs.insert(i, x)` | put `x` at index `i` |
| `xs.remove(i)` | remove the element at index `i` |
| `xs.get(i)` | the element at index `i`, as an `option` |
| `xs.clear()` | empty the list |
| `xs.len` | how many elements it holds (a value, not a call) |

`get` gives an [`option`](option.md): `none` when the index is past the end, so a stray index is a value to handle, not a crash. `pop` and `popFront` give an `option` too, `none` on an empty list. A [call's fallback](fallback.md), `xs.get(i){T d}`, turns the `option` back into a plain value, using `d` for `none`.

When a list needs a node and there is no memory left for it, the program ends with exit code 125 and no message, as an [`assert`](assert.md) that fails does.

## Example

A list from a literal, a `push`, and `.len`, which is the count.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    list<panic i64> xs = [3, 1, 2];
    xs.push(4);
    print(`len ${xs.len}\n`);
    ret xs.len;
}
```

Result:

```text
exit 4
stdout:
len 4
```

A `for` loop visits the elements front to back.

```fahr
ngc panic i64 main() {
    list<panic i64> xs = [3, 1, 2];
    panic i64 sum = 0;
    for (panic i64 x in xs) {
        sum = sum + x;
    }
    if (sum is Undefined) { ret 0; }
    ret sum;
}
```

Result:

```text
exit 6
```

`get` gives an `option`; a fallback reads the value, or `-1` here when the index is past the end.

```fahr
ngc panic i64 main() {
    list<panic i64> xs = [3, 1, 2];
    panic i64 v = xs.get(1){panic i64 -1};
    if (v is Undefined) { ret 0; }
    ret v;
}
```

Result:

```text
exit 1
```

Elements must match the list's type, so a list of numbers given text is refused.

```fahr-refused
ngc panic i64 main() {
    list<panic i64> xs = ["a", "b"];
    ret 0;
}
```

## In HOL4

The `fahr` theory does not yet cover `list`: it is a built-in compiler-and-runtime type, not part of the theory's `value` or `kind`, which carry numbers, truth values, arrays and structs. The page will state a theory fact once the definition reaches it.

## See also

[`map<K,V>`](map.md), [`option`](option.md), [arrays](array.md), [`for (T x in xs)`](for-each.md), [a call's fallback](fallback.md), [lists and maps](../design.md#lists-and-maps)
