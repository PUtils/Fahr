<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>sort()</code></h1>

*Built in.*

## Synopsis

```
sort(xs);
sort(xs, method);
```

## Description

`sort(xs)` orders the elements of an array or a [`list<T>`](list.md) in place, smallest first. The method is chosen by the compiler from the type and the length; an optional second argument names it instead — one of eight, each with the keys it accepts, set out under [sort](../design.md#sort). It works under [`ngc`](gc-ngc.md), with no hidden collected memory.

To leave the input untouched and take a sorted copy, use [`sorted`](sorted.md). For a stable order, [`sortStable`](sort-stable.md); by a field, [`sortBy`](sort-by.md); largest first, [`sortDesc`](sort-desc.md).

## Example

Sorting an array in place; afterwards the smallest is first.

```fahr
ngc panic i64 main() {
    panic i64[3] a = [3, 1, 2];
    sort(a);
    panic i64 v = a[0];
    if (v is Undefined) { ret 0; }
    ret v;
}
```

Result:

```text
exit 1
```

A [`list<T>`](list.md) sorts in place too, by relinking it.

```fahr
ngc panic i64 main() {
    list<panic i64> xs = [3, 1, 2];
    sort(xs);
    panic i64 v = xs.get(0){panic i64 -1};
    if (v is Undefined) { ret 0; }
    ret v;
}
```

Result:

```text
exit 1
```

Naming the method sorts by it; after an ascending sort the largest is last.

```fahr
ngc panic i64 main() {
    panic i64[3] a = [3, 1, 2];
    sort(a, insert);
    panic i64 v = a[2];
    if (v is Undefined) { ret 0; }
    ret v;
}
```

Result:

```text
exit 3
```

## In HOL4

The `fahr` theory does not yet cover `sort`: it is a built-in the compiler lowers and the runtime carries out, not part of the theory's `value` or `kind`. The page will state a theory fact once the definition reaches it.

## See also

[`sorted`](sorted.md), [`sortStable`](sort-stable.md), [`sortBy`](sort-by.md), [`sortDesc`](sort-desc.md), [arrays](array.md), [`list<T>`](list.md), [sort](../design.md#sort)
