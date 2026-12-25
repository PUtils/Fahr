<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>wait async</code> and <code>err async</code></h1>

*Threads.*

## Synopsis

```
wait async ngc throws(panic i64) panic i64 may(i64 in 0..100 x) { ... }
err async  ngc throws(panic i64) panic i64 may(i64 in 0..100 x) { ... }
```

## Description

An [`async`](async.md) function that can throw says where the throw comes out. With `wait async`, a throw is held with the [`future<T>`](future.md) and raised at the [`await`](await.md) that waits for it. With `err async`, the throw is brought out at the next `await` of anything, not only the await of that future. Either way a throw surfaces only at an `await`, never between calls, so the control flow stays visible.

The function still declares what it throws with `throws(E)`, and the throw is caught with `try` and `catch (E e)` around the `await`, as for any throw.

## Example

A `wait async` function holds its throw until its future is awaited, where `catch` takes it.

```fahr
wait async ngc throws(panic i64) panic i64 may(i64 in 0..100 x) {
    if (x > 5) { throw x * 10; }
    ret x + 1;
}

ngc panic i64 main() {
    try {
        panic i64 v = await may(7);
        if (v is Undefined) { ret 0; }
        ret v;
    } catch (panic i64 e) {
        if (e is Undefined) { ret 0; }
        ret e;
    }
}
```

Result:

```text
exit 70
```

## In HOL4

The `fahr` theory does not yet cover `wait async` and `err async`: when a held throw is raised is the runtime's scheduling, not part of the theory's `value` or `kind`. The page will state a theory fact once the definition reaches it.

## See also

[`async`](async.md), [`await`](await.md), [`future`](future.md), [`try`, `catch`](try-catch.md), [`throw`](throw.md)
