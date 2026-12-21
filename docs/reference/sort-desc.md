<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>sortDesc()</code></h1>

*Built in.*

## Synopsis

```
sortDesc(xs);
```

## Description

`sortDesc(xs)` orders an array or [`list<T>`](list.md) in place largest first, the reverse of [`sort`](sort.md). The method is the compiler's to pick, or named as a second argument, as for `sort`.

Descending is also one of the options the combined call form takes, alongside a field and stability, as `sort(xs, by: age, desc, stable);`, set out under [sort](../design.md#sort).

## Example

After a descending sort the largest is first.

```fahr
ngc panic i64 main() {
    panic i64[3] a = [3, 1, 2];
    sortDesc(a);
    panic i64 v = a[0];
    if (v is Undefined) { ret 0; }
    ret v;
}
```

Result:

```text
exit 3
```

## In HOL4

The `fahr` theory does not yet cover `sortDesc`: it is a built-in the compiler lowers and the runtime carries out, not part of the theory's `value` or `kind`. The page will state a theory fact once the definition reaches it.

## See also

[`sort`](sort.md), [`sorted`](sorted.md), [`sortStable`](sort-stable.md), [`sortBy`](sort-by.md), [sort](../design.md#sort)
