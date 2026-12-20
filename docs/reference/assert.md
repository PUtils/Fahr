<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>assert</code></h1>

*Proofs.*

## Synopsis

```
assert condition;
```

## Description

A claim written in ordinary code, checked when the program runs. The condition is a [`bool`](bool.md). If it holds, the program goes on; if it does not, the run stops at once with exit code 126, the same way an [`assertive`](assertive.md) value that does not fit stops a run.

It is the runtime counterpart to a proof claim: where a contract or a `theorem` is checked before the program runs, `assert` is a guard kept in the running program, for a fact that is cheaper to check than to prove.

## Example

A claim that holds lets the program carry on.

```fahr
ngc panic i64 main() {
    panic i64 a = 5;
    panic i64 b = a * a;
    assert b == 25;
    ret b;
}
```

Result:

```text
exit 25
```

A claim that fails stops the run with exit code 126.

```fahr
ngc panic i64 main() {
    panic i64 a = 5;
    assert a == 6;
    ret 0;
}
```

Result:

```text
exit 126
```

## In HOL4

The `fahr` theory does not yet define `assert`: `frc hol` reports it as not yet expressed in the theory's form. The page will state the theory fact once the definition covers it.

## See also

[`assertive`](assertive.md), [`bool`](bool.md), [`is Undefined`](is-undefined.md)
