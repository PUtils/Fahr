<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>sorted()</code></h1>

*Built in.*

## Synopsis

```
T[N] b = sorted(xs);
T[N] b = sorted(xs, method);
```

## Description

`sorted(xs)` gives a sorted copy and leaves `xs` as it was, where [`sort`](sort.md) would reorder `xs` in place. A copy has the length of what it copies, which the compiler checks. The optional second argument names the method, the same eight as [`sort`](sort.md). For a stable copy, [`sortedStable`](sort-stable.md); by a field, [`sortedBy`](sort-by.md).

## Example

The copy is sorted; the original is untouched.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    panic i64[3] a = [3, 1, 2];
    panic i64[3] b = sorted(a);
    print(`a0 ${a[0]} b0 ${b[0]}\n`);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
a0 3 b0 1
```

## In HOL4

The `fahr` theory does not yet cover `sorted`: it is a built-in the compiler lowers and the runtime carries out, not part of the theory's `value` or `kind`. The page will state a theory fact once the definition reaches it.

## See also

[`sort`](sort.md), [`sortStable`](sort-stable.md), [`sortBy`](sort-by.md), [`sortDesc`](sort-desc.md), [arrays](array.md), [sort](../design.md#sort)
