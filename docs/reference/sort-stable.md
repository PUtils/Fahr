<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>sortStable()</code>, <code>sortedStable()</code></h1>

*Built in.*

## Synopsis

```
sortStable(xs);
T[N] b = sortedStable(xs);
```

## Description

A stable sort keeps equal elements in the order they already had. `sortStable(xs)` orders `xs` in place, `sortedStable(xs)` gives a sorted copy and leaves `xs` as it was — the stable forms of [`sort`](sort.md) and [`sorted`](sorted.md).

Every one of the eight methods has a stable version, so naming a method never makes a stable sort refuse. A stable [`quick`](sort.md) or [`select`](sort.md) costs extra memory or time, which each method's entry notes.

## Example

A stable sort in place.

```fahr
ngc panic i64 main() {
    panic i64[3] a = [3, 1, 2];
    sortStable(a);
    panic i64 v = a[0];
    if (v is Undefined) { ret 0; }
    ret v;
}
```

Result:

```text
exit 1
```

A stable sorted copy, leaving the input as it was.

```fahr
ngc panic i64 main() {
    panic i64[3] a = [3, 1, 2];
    panic i64[3] b = sortedStable(a);
    panic i64 v = b[0];
    if (v is Undefined) { ret 0; }
    ret v;
}
```

Result:

```text
exit 1
```

## In HOL4

The `fahr` theory does not yet cover the stable sorts: they are built-ins the compiler lowers and the runtime carries out, not part of the theory's `value` or `kind`. The page will state a theory fact once the definition reaches it.

## See also

[`sort`](sort.md), [`sorted`](sorted.md), [`sortBy`](sort-by.md), [`sortDesc`](sort-desc.md), [sort](../design.md#sort)
