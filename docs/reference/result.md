<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>result</code></h1>

*Types.*

## Synopsis

```
result<T, E>
ok(value)
err(error)
```

## Description

A value that is either a success or an error. `result<T, E>` is a standard [`enum`](enum.md) with two cases: `ok(T)`, which carries the value, and `err(E)`, which carries the error. The error type `E` is any copyable type, often a `str` or an [`enum`](enum.md) of named failures.

An `ok` is written `ok(x)` and an error `err(e)`. A `result` is taken apart by [`match`](match.md): each arm binds its payload, read through its field `.value`, as a case with an unnamed payload field is. The [`?`](question.md) operator passes an `err` up unchanged, and a [call's fallback](fallback.md) gives a stand-in value on `err`.

A host call never throws; where it can fail it gives a `result`.

## Example

A `match` names both cases, and an error that is itself an enum is taken apart in turn.

```fahr
host void print(read str text) = 1;
enum FileError { notFound, denied, busy }
ngc result<panic i64, FileError> openf(panic i64 in 0..10 id) {
    if (id == 0) { ret err(FileError.notFound); }
    ret ok(id * 2);
}
ngc void report(result<panic i64, FileError> r) {
    match (r) {
        ok v => { print("ok " + v.value.toStr() + "\n"); }
        err e => {
            match (e.value) {
                notFound => { print("not found\n"); }
                denied => { print("denied\n"); }
                busy => { print("busy\n"); }
            }
        }
    }
}
ngc panic i64 main() {
    report(openf(4));
    report(openf(0));
    ret 0;
}
```

Result:

```text
exit 0
stdout:
ok 8
not found
```

The success value is read from the `ok` arm.

```fahr
ngc result<panic i64, str> conv(panic i64 in 0..100 x) {
    if (x == 0) { ret err("zero"); }
    ret ok(x + 1);
}
ngc panic i64 main() {
    result<panic i64, str> r = conv(9);
    panic i64 n = match (r) { ok v => v.value, err e => 0 - 1, };
    if (n is Undefined) { ret 1; }
    ret n;
}
```

Result:

```text
exit 10
```

A [`?`](question.md) on a `result` in a function that returns an `option` is refused: `?` gives the `err` back, so the function must itself return a `result`.

```fahr-refused
ngc option<panic i64> f(result<panic i64, str> r) {
    panic i64 v = r?;
    ret some(v);
}
ngc panic i64 main() { ret 0; }
```

## In HOL4

The `fahr` theory does not yet define `result`: it is a standard [`enum`](enum.md), and the theory's value and kind do not yet carry a sum type, so `frc hol` reports it as not yet expressed in the theory's form. The page will state the theory fact once the definition covers it.

## See also

[`option`](option.md), [`enum`](enum.md), [`match`](match.md), [`?`](question.md), [`throws`](throws.md), [a call's fallback](fallback.md)
