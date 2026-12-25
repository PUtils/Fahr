<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>sort</code> methods</h1>

*Built in.*

## Synopsis

```
sort(xs, bubble);   sort(xs, quick);    sort(xs, merge);
sort(xs, select);   sort(xs, insert);   sort(xs, bucket);
sort(xs, radix);    sort(xs, count);
```

## Description

The method is the optional second argument to [`sort`](sort.md), [`sorted`](sorted.md), [`sortStable`](sort-stable.md), [`sortBy`](sort-by.md) and [`sortDesc`](sort-desc.md). There are eight, and each accepts only the keys it can order.

| Method | Sort | Keys |
|---|---|---|
| `bubble` | Bubble sort | Any order |
| `quick` | Quicksort | Any order |
| `merge` | Merge sort | Any order |
| `select` | Selection sort | Any order |
| `insert` | Insertion sort | Any order |
| `bucket` | Bucket sort | Numbers |
| `radix` | Radix sort | Integers |
| `count` | Counting sort | Integers in a bounded range, from a range type |

**Keys that do not fit the method are a compile error.** `bucket` orders numbers, `radix` orders integers, and `count` orders integers whose range is bounded, which a [range type](range-type.md) such as `i64 in 0..1000` states. A `f64[]` with `radix`, or a plain `i64[]` with `count`, is refused, because a float is not an integer and a plain integer's range is not bounded.

**Every method has a stable version** through [`sortStable`](sort-stable.md), so naming a method never costs the stable order. The stable version of `quick` or `select` costs memory or time, and [`sortStable`](sort-stable.md) says what.

**They work under [`ngc`](gc-ngc.md),** with no hidden collected memory; `merge`, `radix` and `count` take their working memory from an arena or from [`alloc`](alloc.md).

## Example

A comparison method orders any keys; after an ascending sort the smallest is first.

```fahr
ngc panic i64 main() {
    panic i64[5] a = [5, 3, 1, 4, 2];
    sort(a, quick);
    panic i64 v = a[0];
    if (v is Undefined) { ret 0; }
    ret v;
}
```

Result:

```text
exit 1
```

`count` needs a bounded range, which the element's [range type](range-type.md) gives; the largest is last.

```fahr
ngc panic i64 main() {
    panic i64 in 0..10[5] a = [5, 3, 1, 4, 2];
    sort(a, count);
    panic i64 v = a[4];
    if (v is Undefined) { ret 0; }
    ret v;
}
```

Result:

```text
exit 5
```

A plain `i64[]` has no bounded range, so `count` refuses it.

```fahr-refused
ngc panic i64 main() {
    panic i64[5] a = [5, 3, 1, 4, 2];
    sort(a, count);
    ret 0;
}
```

`radix` orders integers, so a `f64[]` is refused.

```fahr-refused
ngc panic i64 main() {
    f64[3] a = [3.0, 1.0, 2.0];
    sort(a, radix);
    ret 0;
}
```

## In HOL4

The `fahr` theory does not yet cover the sort methods: each is a built-in the compiler lowers and the runtime carries out, not part of the theory's `value` or `kind`. The page will state a theory fact once the definition reaches it.

## See also

[`sort`](sort.md), [`sorted`](sorted.md), [`sortStable`](sort-stable.md), [`sortBy`](sort-by.md), [`sortDesc`](sort-desc.md), [arrays](array.md), [`list<T>`](list.md), [sort](../design.md#sort)
