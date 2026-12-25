<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>await</code></h1>

*Threads.*

## Synopsis

```
panic i64 v = await f;
panic i64[2] vs = await all(a, b);
```

## Description

`await` waits for a [`future<T>`](future.md) and gives its value. `await all(...)` waits for several futures and gives an array of their values, in the order written; it is deterministic, so the result does not depend on which finished first. A throw held by a [`wait async`](wait-async.md) future comes out at the `await` that waits for it.

## Example

Awaiting one future for its value.

```fahr
ngc async panic i64 build(panic i64 x) { ret x + 100; }

ngc panic i64 main() {
    future<panic i64> f = build(2);
    panic i64 v = await f;
    if (v is Undefined) { ret 0; }
    ret v;
}
```

Result:

```text
exit 102
```

`await all` waits for several and gives their values together.

```fahr
ngc async panic i64 build(panic i64 x) { ret x + 100; }

ngc panic i64 main() {
    panic i64[2] h = await all(build(1), build(2));
    panic i64 a = h[0];
    panic i64 b = h[1];
    if (a is Undefined) { ret 0; }
    if (b is Undefined) { ret 0; }
    panic i64 s = a + b;
    if (s is Undefined) { ret 0; }
    ret s;
}
```

Result:

```text
exit 203
```

## In HOL4

The `fahr` theory does not yet cover `await`: when a future's value becomes ready is the runtime's work, not part of the theory's `value` or `kind`. The page will state a theory fact once the definition reaches it.

## See also

[`async`](async.md), [`future`](future.md), [`wait async`, `err async`](wait-async.md)
