<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>host</code></h1>

*Keywords and statements.*

## Synopsis

```
host return-type name(params) = N;
host return-type name(params) = "dotted.name";
```

## Description

Declares a host call: a function the program does not define, provided by the embedder that runs it. The body is the `= N` or `= "dotted.name"` after the signature, and there is no block. The call reaches outside the machine only where the project's [`access`](access.md) grants it, and the machine's isolation holds whatever the host does: a program reaches only what it was granted, and the host never sees its memory. Only copied values cross a host call: numbers, [`bool`](bool.md), [`str`](str.md), arrays and plain structs and enums, never a pointer.

An integer, an [`f64`](f64.md) or a `bool` comes back as the one word the host answers with. A [`str`](str.md), a fixed array, a plain struct or enum, an [`option`](option.md) or a [`result`](result.md) comes back encoded, as [the bindings](../design/bindings.md#14-the-encoding) encode it, in an area the call lends the host for its output, so such a host takes no `edit` parameter of its own. Each length, each `str`'s UTF-8, each number's type and range and each case are checked as it comes in, and an answer that is wrong halts the program with a code of its own: it is the host's fault, not something the program catches.

A built-in host call keeps its small standard number, written `= N`. `print`, which writes bytes to the program's output, is number `1`:

```
host void print(read str text) = 1;
```

A custom host call has a dotted name of its own, `= "acme.db.query"`, and may be native (C, trusted) or sandboxed (Fahr, inside the proofs). These are declared in an `.ifahr` and imported like any module, and `frc` [does not compile them yet](../design.md#modules-and-host-calls).

## Example

A program that calls the built-in `print`.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    print("hello\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
hello
```

A host call with a dotted name of its own is not compiled yet.

```fahr-refused
host void query(read str sql) = "acme.db.query";
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

A host call is `Host params n r` in the `fahr` theory: the parameters it copies in, its number `n`, and its result `r`; `print` is `Host [("text", Read, Utf8)] 1 NONE`. A `Call` to it runs the host for that number, with the copied-in values, and takes back only a copied-out result. See the `fahr` theory in [hol/](../../hol).

## See also

[`access`](access.md), [`str`](str.md), [`gc`, `ngc`](gc-ngc.md)
