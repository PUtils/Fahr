<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> a call's fallback</h1>

*Keywords and statements.*

## Synopsis

```
f(args){value}
f(args){Type value}
f(args){err value}
```

## Description

A fallback written right after a call. `v` in `f(args){v}` stands in for the result when the call gives back an [`Undefined`](undefined.md), an [`err`](result.md) or a [`none`](option.md): the call then yields `v` instead. It is one of the ways to handle a call that may not have an answer, beside [`is Undefined`](is-undefined.md), `else`, [`skip`](skip.md), [`match`](match.md) and [`?`](question.md).

The fallback's type may be left out, since the call's type is known, `f(args){-1}`, or written for clarity, `f(args){panic i64 -1}`. A fallback of the form `f(args){err v}` turns a call that gives an [`option`](option.md) into a [`result`](result.md), giving `err(v)` on a `none`, so a following [`?`](question.md) can pass it up.

Two calls cannot yet carry a fallback: a call to a function that may [`throw`](throw.md) (the throw is not caught by the fallback), and a call to a function that has contracts.

## Example

A fallback gives a stand-in number when a call returns `none`.

```fahr
ngc option<panic i64> lookup(panic i64 in 0..10 k) {
    if (k == 0) { ret none; }
    ret some(k * 3);
}
ngc panic i64 main() {
    panic i64 hit = lookup(4){panic i64 0};
    if (hit is Undefined) { ret 1; }
    ret hit;
}
```

Result:

```text
exit 12
```

The same on a call that gives a `result`: the fallback value replaces an `err`.

```fahr
host void print(read str text) = 1;
ngc result<panic i64, str> conv(panic i64 in 0..100 x) {
    if (x == 0) { ret err("zero"); }
    ret ok(x);
}
ngc panic i64 main() {
    panic i64 bad = conv(0){panic i64 -1};
    panic i64 good = conv(7){panic i64 -1};
    if (bad is Undefined) { ret 1; }
    if (good is Undefined) { ret 1; }
    print("bad=" + bad.toStr() + " good=" + good.toStr() + "\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
bad=-1 good=7
```

`{err v}` turns an `option` into a `result`, so a `?` can pass the error up.

```fahr
host void print(read str text) = 1;
ngc option<panic i64> find(panic i64 in 0..10 id) {
    if (id == 0) { ret none; }
    ret some(id * 10);
}
ngc result<panic i64, str> price(panic i64 in 0..10 id) {
    panic i64 p = find(id){err "no such item"}?;
    ret ok(p);
}
ngc panic i64 main() {
    match (price(0)) {
        ok v => { print("ok " + v.value.toStr() + "\n"); }
        err e => { print("err " + e.value + "\n"); }
    }
    match (price(3)) {
        ok v => { print("ok " + v.value.toStr() + "\n"); }
        err e => { print("err " + e.value + "\n"); }
    }
    ret 0;
}
```

Result:

```text
exit 0
stdout:
err no such item
ok 30
```

A fallback on a call to a function with contracts is not yet accepted.

```fahr-refused
ngc panic i64 half(panic i64 in 0..100 x) requires(x > 0) { ret x / 2; }
ngc panic i64 main() {
    panic i64 n = half(10){panic i64 -1};
    ret 0;
}
```

## In HOL4

The `fahr` theory does not yet define a call's fallback: it works on an [`err`](result.md) or a [`none`](option.md), which the theory's value and kind do not yet carry, so `frc hol` reports it as not yet expressed in the theory's form. The page will state the theory fact once the definition covers it.

## See also

[`option`](option.md), [`result`](result.md), [`?`](question.md), [`is Undefined`](is-undefined.md), [`skip`](skip.md), [`match`](match.md)
