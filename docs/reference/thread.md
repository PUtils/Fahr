<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>thread</code></h1>

*Threads.*

## Synopsis

```
thread<panic i64> t = spawn work(41);
thread<void> w = spawn greet();
```

## Description

`thread<T>` is the handle of a running thread whose function returns `T`. It is made by [`spawn`](spawn.md) and consumed by [`join`](join.md), which waits for the thread and gives a [`result<T, i64>`](result.md): `ok` with what the function returned, or `err` with a code. A `thread<void>` holds a thread whose function returns nothing; its `join` gives an `ok` with no payload.

## Example

A `thread<void>` runs a function for its effect; `join` confirms it ended.

```fahr
host void print(read str text) = 1;

ngc void greet() { print(`hi\n`); }

ngc panic i64 main() {
    thread<void> w = spawn greet();
    match (join(w)) {
        ok    => { ret 0; }
        err e => { ret 1; }
    }
}
```

Result:

```text
exit 0
stdout:
hi
```

## In HOL4

The `fahr` theory does not yet cover `thread`: a thread handle and its lifetime belong to the runtime, not to the theory's `value` or `kind`. The page will state a theory fact once the definition reaches it.

## See also

[`spawn`](spawn.md), [`join`](join.md), [`chan`](chan.md), [`result`](result.md)
