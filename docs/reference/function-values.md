<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Function values</h1>

*Types.*

## Synopsis

```
panic i64 fn(panic i64) f = twice;
panic i64 r = f(21);
```

## Description

A function's name stands as a value. Its type is written `RET fn(PARAMS)`, the return type, then `fn`, then the parameter types in parentheses: `panic i64 fn(panic i64)` is the type of a function from `panic i64` to `panic i64`. A value of that type is bound to a variable, passed to a function, returned from one, and called like any function.

Only a named function is a value this way. A lambda written in place, and a closure that captures a surrounding variable, are not compiled yet.

A function value can take and give back a `str`. A `str` given through a value of a function type, or given back through one, is held to one bound for that type: the longest any function it can hold is given or gives back. A `str` that goes round through a value without a bound, as `c = t(c)` in a loop, is refused, as one joined to itself is. A function value that gives back a struct, an array or a wide number is not compiled yet.

## Example

A function passed to another function and called there.

```fahr
ngc panic i64 twice(panic i64 x) { ret x * 2; }

ngc panic i64 apply(panic i64 fn(panic i64) f, panic i64 n) { ret f(n); }

ngc panic i64 main() {
    panic i64 fn(panic i64) g = twice;
    panic i64 r = apply(g, 21);
    if (r is Undefined) { ret 0; }
    ret r;
}
```

Result:

```text
exit 42
```

A function returned from a function, chosen at run time, then called.

```fahr
ngc panic i64 twice(panic i64 x) { ret x * 2; }

ngc panic i64 inc(panic i64 x) { ret x + 1; }

ngc panic i64 fn(panic i64) pick(bool hi) {
    if (hi) { ret twice; }
    ret inc;
}

ngc panic i64 main() {
    panic i64 fn(panic i64) h = pick(false);
    panic i64 r = h(20);
    if (r is Undefined) { ret 0; }
    ret r;
}
```

Result:

```text
exit 21
```

A function value that takes a `str` and gives one back.

```fahr
ngc str twice(str s) { ret s + s; }

ngc str name(panic i64 n) {
    if (n is Undefined or n > 2) { ret "many"; }
    ret "few";
}

ngc panic i64 main() {
    str fn(panic i64) say = name;
    str fn(str) t = twice;
    str c = t(say(1));
    if (c != "fewfew") { ret 1; }
    ret c.len;
}
```

Result:

```text
exit 6
```

## In HOL4

The `fahr` theory does not yet cover function values: how a function's name becomes a value and how a call through one runs is the compiler's work, not part of the theory's `value` or `kind`. The page will state a theory fact once the definition reaches it.

## See also

[`gc`, `ngc`](gc-ngc.md), [`ret`](ret.md), [methods and traits](../design.md#methods-and-traits)
