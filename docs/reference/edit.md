<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>edit</code></h1>

*Keywords and statements.*

## Synopsis

```
return-type name(edit Type p) { }
```

## Description

`edit` in front of a parameter lends the argument to the function for the length of the call, to read and to write. It is a writable [borrow](read.md): changes the function makes are seen by the caller when the call returns, with no copy.

**A borrow never outlives its call.** Like a [`read`](read.md) borrow, an `edit` borrow cannot be stored, returned or captured, and nothing frees the value while it is lent.

## Example

```fahr
struct Counter { i64 in 0..1000 n; }
ngc void setTo99(edit Counter c) {
    c.n = 99;
}
ngc panic i64 main() {
    Counter c = 0;
    c.n = 41;
    setTo99(c);
    ret c.n;
}
```

Result:

```text
exit 99
```

## In HOL4

An `edit` parameter is `Edit` in the `fahr` theory's `pass` type, and the argument is a lent place, `Lend name steps`. When the call ends, `return` writes each `Edit` parameter back into the place the caller lent, so the caller sees the change. See the `fahr` theory in [hol/](../../hol).

## See also

[`read`](read.md), [`gc`, `ngc`](gc-ngc.md)
