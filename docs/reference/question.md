<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>?</code> passing an error up</h1>

*Operators.*

## Synopsis

```
call()?
value?
```

## Description

A postfix `?` on an [`option`](option.md) or a [`result`](result.md). On a `none` or an `err` it leaves the current function at once: a function returning an `option` gives its own `none`, and one returning a `result` gives an `err` carrying the same error. Otherwise `?` yields the `some` or `ok` payload, so the rest of the expression works on the value.

A function that uses `?` must itself return the matching type: an `option` for a `?` on an `option`, and a `result` with the same error type for a `?` on a `result`. A `?` on a `result` in an `option`-returning function, or the other way round, is a compile error; to carry an `option` into a `result`, give the error first with a [call's fallback](fallback.md), as `find(id){err "..."}?`.

Inside a [`try`](try-catch.md), a `?` on an `err` does not return; it unwinds to the matching `catch`.

`?` is read as the pass-up when it is followed by `;`, `)`, `,`, `]`, or an operator that cannot begin a value, such as `+` or `==`. Before anything that could begin a value, such as `-`, it is read as the `?` of the [`?:` conditional](conditional.md), so `(toInt(a)?) - 1` needs its parentheses.

## Example

`?` yields the `some` payload, and returns the function's own `none` on a `none`.

```fahr
host void print(read str text) = 1;
ngc option<panic i64> nextTwo(option<panic i64> o) {
    panic i64 v = o?;
    ret some(v + 2);
}
ngc void show(option<panic i64> o) {
    match (nextTwo(o)) {
        some s => { print("some " + s.value.toStr() + "\n"); }
        none => { print("none\n"); }
    }
}
ngc panic i64 main() {
    show(some(5));
    show(none);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
some 7
none
```

Inside a `try`, a `?` on an `err` unwinds to the `catch`.

```fahr
host void print(read str text) = 1;
ngc result<panic i64, str> addOne(result<panic i64, str> r) {
    panic i64 v = r?;
    ret ok(v + 1);
}
ngc panic i64 main() {
    result<panic i64, str> bad = err("nope");
    try {
        panic i64 v = addOne(bad)?;
        print("got " + v.toStr() + "\n");
    } catch (str e) {
        print("caught " + e + "\n");
    }
    ret 0;
}
```

Result:

```text
exit 0
stdout:
caught nope
```

A `?` in a function that does not return an `option` (or a `result`) is refused.

```fahr-refused
ngc panic i64 f(option<panic i64> o) {
    panic i64 v = o?;
    ret v;
}
ngc panic i64 main() { ret 0; }
```

Before a `-`, the `?` is read as a conditional and needs parentheses, so this is refused.

```fahr-refused
ngc option<panic i64> f(option<panic i64> o) {
    panic i64 v = o? - 1;
    ret some(v);
}
ngc panic i64 main() { ret 0; }
```

## In HOL4

The `fahr` theory does not yet define `?`: it works on an [`option`](option.md) or a [`result`](result.md), which are enums the theory's value and kind do not yet carry, so `frc hol` reports it as not yet expressed in the theory's form. The page will state the theory fact once the definition covers it.

## See also

[`option`](option.md), [`result`](result.md), [`try`, `catch`](try-catch.md), [a call's fallback](fallback.md), [`?:` conditional](conditional.md)
