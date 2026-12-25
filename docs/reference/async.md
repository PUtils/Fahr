<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>async</code></h1>

*Threads.*

## Synopsis

```
ngc async panic i64 build(panic i64 x) { ret x + 100; }
future<panic i64> f = build(1);
```

## Description

An `async` function gives a [`future<T>`](future.md) instead of running to its result at the call. The work is held until the future is awaited with [`await`](await.md); `await all(...)` runs several and waits for them together. It carries `gc` or `ngc` like [every function](gc-ngc.md), and its working memory follows the same rules.

A plain `async` function, one that cannot throw, needs nothing more. One that can throw says [`wait async` or `err async`](wait-async.md), which fixes where the throw comes out. Awaiting is deterministic, so a program built from `async` and `await` gives the same result every run.

## Example

An `async` call returns a future; `await` yields its value.

```fahr
ngc async panic i64 build(panic i64 x) { ret x + 100; }

ngc panic i64 main() {
    future<panic i64> f = build(1);
    panic i64 v = await f;
    if (v is Undefined) { ret 0; }
    ret v;
}
```

Result:

```text
exit 101
```

## In HOL4

The `fahr` theory does not yet cover `async`: how a future is made and when its work runs is the compiler's and the runtime's doing, not part of the theory's `value` or `kind`. The page will state a theory fact once the definition reaches it.

## See also

[`await`](await.md), [`future`](future.md), [`wait async`, `err async`](wait-async.md), [`gc`, `ngc`](gc-ngc.md)
