<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>free()</code></h1>

*Built in.*

## Synopsis

```
free(p);
```

## Description

`free(p)` releases memory that [`alloc`](alloc.md) returned, a `T[] *`. It is only in [`ngc`](gc-ngc.md) code: a [`gc`](gc-ngc.md) function leaves its memory to the collector and never frees by hand. The pointer is `Undefined` when the allocation failed, so it is tested before it is freed.

## Example

Reserve memory, use it, then free it once done. The read happens before the `free`.

```fahr
ngc panic i64 main() {
    panic i64[] * p = alloc<panic i64>(4);
    if (p is Undefined) { ret 0; }
    p[2] = 9;
    panic i64 v = p[2];
    free(p);
    if (v is Undefined) { ret 0; }
    ret v;
}
```

Result:

```text
exit 9
```

## In HOL4

The `fahr` theory does not yet cover `free`: releasing memory is the runtime's work, not part of the theory's `value` or `kind`. The page will state a theory fact once the definition reaches it.

## See also

[`alloc`](alloc.md), [`gc`, `ngc`](gc-ngc.md), [memory](../design.md#memory)
