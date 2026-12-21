<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>sortBy()</code>, <code>sortedBy()</code></h1>

*Built in.*

## Synopsis

```
sortBy(xs, field);
T[N] b = sortedBy(xs, field);
```

## Description

`sortBy(xs, field)` orders an array or [`list<T>`](list.md) of structs in place by one of their fields, smallest first. `sortedBy` gives a sorted copy and leaves `xs` as it was. `sortBy` also takes a comparison function in place of a field name; that form is set out under [sort](../design.md#sort).

For the plain order of whole elements, use [`sort`](sort.md); for a stable order, [`sortStable`](sort-stable.md); largest first, [`sortDesc`](sort-desc.md).

## Example

Ordering records by a field, in place.

```fahr
struct Person { panic i64 age; }
ngc panic i64 main() {
    Person[3] ps = 0;
    ps[0].age = 3;
    ps[1].age = 1;
    ps[2].age = 2;
    sortBy(ps, age);
    panic i64 v = ps[0].age;
    if (v is Undefined) { ret 0; }
    ret v;
}
```

Result:

```text
exit 1
```

`sortedBy` gives a copy, leaving the input in its original order.

```fahr
struct Person { panic i64 age; }
ngc panic i64 main() {
    Person[3] ps = 0;
    ps[0].age = 3;
    ps[1].age = 1;
    ps[2].age = 2;
    Person[3] q = sortedBy(ps, age);
    panic i64 v = q[0].age;
    if (v is Undefined) { ret 0; }
    ret v;
}
```

Result:

```text
exit 1
```

## In HOL4

The `fahr` theory does not yet cover `sortBy`: it is a built-in the compiler lowers and the runtime carries out, not part of the theory's `value` or `kind`. The page will state a theory fact once the definition reaches it.

## See also

[`sort`](sort.md), [`sorted`](sorted.md), [`sortStable`](sort-stable.md), [`sortDesc`](sort-desc.md), [`struct`](struct.md), [sort](../design.md#sort)
