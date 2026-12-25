<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>spawn</code></h1>

*Threads.*

## Synopsis

```
thread<panic i64> t = spawn work(41);
```

## Description

`spawn` starts a named function as its own thread, a separate [nanoFahr](https://github.com/PUtils/nanoFahr) instance, and gives a [`thread<T>`](thread.md) handle for it. Everything the thread works with is passed in the call, so nothing is shared except through a [`chan<T>`](chan.md). The function must be named; it carries `gc` or `ngc` like [every function](gc-ngc.md). Wait for the thread and read its result with [`join`](join.md).

## Example

A thread runs a function and `join` collects its return value.

```fahr
ngc panic i64 work(panic i64 x) { ret x + 1; }

ngc panic i64 main() {
    thread<panic i64> t = spawn work(41);
    panic i64 r = 0;
    match (join(t)) {
        ok v  => { r = v.value; }
        err e => { r = 1; }
    }
    if (r is Undefined) { ret 0; }
    ret r;
}
```

Result:

```text
exit 42
```

## In HOL4

The `fahr` theory does not yet cover `spawn`: starting a thread and running it on its own machine is the runtime's work, not part of the theory's `value` or `kind`. The page will state a theory fact once the definition reaches it.

## See also

[`thread`](thread.md), [`chan`](chan.md), [`join`](join.md), [`gc`, `ngc`](gc-ngc.md)
