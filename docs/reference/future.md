<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>future</code></h1>

*Threads.*

## Synopsis

```
future<panic i64> f = build(1);
```

## Description

`future<T>` is what an [`async`](async.md) call gives: a value of type `T` that is not ready yet. [`await`](await.md) turns a future into its value, and `await all(...)` awaits several at once. A future is produced by calling an `async` function and is consumed by an `await`.

## Example

A future holds the result of an `async` call until it is awaited.

```fahr
ngc async panic i64 build(panic i64 x) { ret x + 100; }

ngc panic i64 main() {
    future<panic i64> f = build(5);
    panic i64 v = await f;
    if (v is Undefined) { ret 0; }
    ret v;
}
```

Result:

```text
exit 105
```

## In HOL4

The `fahr` theory does not yet cover `future`: it is part of how `async` work is scheduled and run, not part of the theory's `value` or `kind`. The page will state a theory fact once the definition reaches it.

## See also

[`async`](async.md), [`await`](await.md), [`wait async`, `err async`](wait-async.md)
