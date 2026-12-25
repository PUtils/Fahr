<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>join</code></h1>

*Threads.*

## Synopsis

```
match (join(t)) {
    ok v  => { ... v.value ... }
    err e => { ... e.value ... }
}
```

## Description

`join(t)` waits for a [`thread<T>`](thread.md) to end and gives a [`result<T, i64>`](result.md): `ok` carries what the thread's function returned, and `err` carries a code — `-1` for an undefined failure, `2` and up for the documented ones. For a `thread<void>` the `ok` case has no payload. Reading the result with a `match` makes both outcomes explicit.

## Example

`join` waits for the thread and the `ok` case carries its value.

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

The `fahr` theory does not yet cover `join`: waiting for a thread to end is the runtime's work, not part of the theory's `value` or `kind`. The page will state a theory fact once the definition reaches it.

## See also

[`spawn`](spawn.md), [`thread`](thread.md), [`chan`](chan.md), [`result`](result.md)
