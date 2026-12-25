<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>chan</code></h1>

*Threads.*

## Synopsis

```
chan<panic i64> c = channel(16);
c.send(42);
panic i64 v = c.recv();
```

## Description

`chan<T>` is a channel that carries values of type `T` between threads. `channel(n)` makes one whose capacity `n` is reserved from the grant when it is made, so a channel never runs out of memory; `channel()` and `channel(0)` hold nothing, and a `send` then waits until the other side receives. `send` waits when the channel is full; `recv` blocks and returns a value. Today a channel carries a single value — a number or a `bool`.

**When every thread is waiting** — on a `recv`, a `send`, or a [`join`](join.md) — none can go on, and the program ends with exit code 124, its own code apart from running out of nodes (125) and an `assertive` stop (126).

## Example

One thread receives a value, adds to it, and sends it back.

```fahr
ngc void pong(chan<panic i64> in_, chan<panic i64> out) {
    panic i64 v = in_.recv();
    out.send(v + 1);
}

ngc panic i64 main() {
    chan<panic i64> there = channel(1);
    chan<panic i64> back = channel(1);
    spawn pong(there, back);
    there.send(41);
    panic i64 r = back.recv();
    if (r is Undefined) { ret 0; }
    ret r;
}
```

Result:

```text
exit 42
```

When every thread waits on an empty channel, the program ends with 124.

```fahr
ngc void waiter(chan<panic i64> c) { panic i64 v = c.recv(); }

ngc panic i64 main() {
    chan<panic i64> c = channel(0);
    spawn waiter(c);
    panic i64 v = c.recv();
    if (v is Undefined) { ret 0; }
    ret v;
}
```

Result:

```text
exit 124
```

## In HOL4

The `fahr` theory does not yet cover `chan`: a channel and its blocking are the runtime's work and the subject of the thread theorem, not part of the theory's `value` or `kind`. The page will state a theory fact once the definition reaches it.

## See also

[`spawn`](spawn.md), [`thread`](thread.md), [`join`](join.md)
