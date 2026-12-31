<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>.ifahr</code> files</h1>

*Keywords and statements.*

## Synopsis

```
// counter.ifahr — the interface: the names the module makes public
ngc panic i64 step(panic i64 n);
```

## Description

An `.ifahr` is a module's interface: the names it makes public, each as a declaration with no body. A name is public **exactly when the `.ifahr` declares it**; there is no `pub` in the `.fahr`. A program that [imports](import.md) the module sees those names and no others.

The `.ifahr` is written by hand, and the compiler checks that the module's `.fahr` matches it. What a declaration carries is everything separate compilation needs: a function's signature with its range types and contracts, a struct's layout, `gc` or `ngc`, `throws`, whether it can free, and its stack depth. One `.ifahr` can cover several `.fahr` files, and nothing is included as text.

A function's proof depends only on the signatures it calls, so the `.ifahr` is the unit of separate compilation and of proof.

## Examples

A name the `.ifahr` declares is public, and a program may import it. The module's `.fahr` here also defines `helper`, which the `.ifahr` does not declare.

```fahr file=counter.ifahr
ngc panic i64 step(panic i64 n);
```

```fahr file=counter.fahr
ngc panic i64 step(panic i64 n) { ret n + 1; }
ngc panic i64 helper(panic i64 n) { ret n + 100; }
```

```fahr
import counter { step };

ngc panic i64 main() {
    panic i64 r = step(41);
    if (r is Undefined) { ret 0; }
    ret r;
}
```

Result:

```text
exit 42
```

A name the `.ifahr` does not declare is private, even when the `.fahr` defines it, so importing it is refused.

```fahr file=counter.ifahr
ngc panic i64 step(panic i64 n);
```

```fahr file=counter.fahr
ngc panic i64 step(panic i64 n) { ret n + 1; }
ngc panic i64 helper(panic i64 n) { ret n + 100; }
```

```fahr-refused
import counter { helper };

ngc panic i64 main() { ret 0; }
```

## In HOL4

An `.ifahr` is the unit of separate compilation: a function's proof depends only on the signatures of what it calls, so the `fahr` theory reasons about a module against its interface, not the whole program at once.

## See also

[`import`](import.md), [`host`](host.md), [Labels, `@`](label.md)
