<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>unbound</code></h1>

*Keywords and statements.*

## Synopsis

```
unbound while (condition) { }
unbound for (...) { }
unbound recursive return-type name(...) { }
```

## Description

Every loop and every recursive function must be proved to end, or it is a compile error. `unbound` in front says a loop or a recursive function is meant to run forever, and then it needs no such proof.

On a loop it replaces the [`decreases`](while.md) clause: an `unbound while` or `unbound for` may loop with nothing getting smaller. On a function it may only be written together with [`recursive`](../design.md#recursion), where recursion is [enabled in `fahr.config`](../design.md#recursion); an `unbound recursive` function whose only call back is the last thing it does is a jump that takes no stack, so it can go on for ever. `unbound` on a function that is not recursive is a compile error.

## Example

A loop that has nothing to show it ends, marked `unbound`.

```fahr
ngc panic i64 main() {
    modulo i64 i = 0;
    unbound while (true) {
        i = i + 1;
        if (i == 5) { break; }
    }
    ret 0;
}
```

Result:

```text
exit 0
```

An `unbound recursive` function, with recursion enabled in the config: its call back is the last thing it does, a jump that takes no stack, so it needs no proof that it ends.

```fahr-config
recursion enable all function;
```

```fahr
unbound recursive ngc void down(modulo i64 n) {
    if (n == 0) { ret; }
    down(n - 1);
}
ngc panic i64 main() {
    down(3);
    ret 0;
}
```

Result:

```text
exit 0
```

`unbound` on a function that is not `recursive` is refused.

```fahr-refused
ngc unbound void f() { }
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

A loop is `Loop name c step body` in the `fahr` theory, the same statement whether it is `unbound` or not; `run` carries a fuel so that a run always terminates in the logic. Whether a loop ends on its own is shown by the compiler and the prover, outside the definition, and `unbound` is how the program says that proof is not required. See the `fahr` theory in [hol/](../../hol).

## See also

[`while`](while.md), [`for`](for.md), [`break`](break.md)
