<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>assertive</code></h1>

*Overflow modes.*

## Synopsis

```
assertive i64 name = value;
```

## Description

One of the five [overflow modes](../design.md#overflow-modes), written in front of an integer type. Under `assertive`, a value that does not fit ends the program at once with exit code 126, saying nothing: no text goes anywhere, so it needs no host call. It is the mode for a result that must be right, where a wrong one should stop the program rather than wrap or clamp. Unlike `panic` on an unsigned type, it does not need a compile-time proof: the check is at runtime.

## Example

```fahr
ngc panic i64 main() {
    assertive u8 a = 200;
    a = a + 100;
    ret 0;
}
```

Result:

```text
exit 126
```

## In HOL4

The mode is `Assertive`, and `fit` gives `SOME Assertive => Stops`: a value that does not fit makes the run stop, which the core reports as the `Stop` outcome: see the `fahr` theory's `fahrInt` ancestor in [hol/](../../hol).

## See also

[`wassertive`](wassertive.md), [`panic`](panic.md), [`clamp`](clamp.md)
