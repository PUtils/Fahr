<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>print</code></h1>

*Host calls.*

## Synopsis

```
host void print(read str text) = 1;
print(text);
```

## Description

`print` is the built-in host call that writes bytes to the program's standard output. It is number `1`, the number every runner offers, and it keeps that number wherever the program runs. Its one parameter is taken by [`read`](access.md) borrow, so the bytes are copied out and the host never sees the program's memory; it returns [`void`](void.md), and the count the host reports is dropped.

A built-in host call keeps its small standard number, so `print` is declared `= 1` and has no block of its own. The parameter is written `read str` for its text, or `read panic u8[]` for raw bytes; either way only the bytes cross. A program may name it anything, since the number, not the name, picks the call.

## Example

A program that writes two lines to standard output.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    print("hello\n");
    print("world\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
hello
world
```

## In HOL4

`frc hol` renders the declaration as `Host [("text", Read, Array NONE (Int (ty Panic U8)))] 1 NONE`: the parameter it copies in, the number `1`, and no result. The `fahr` theory defines how such a `Host` call runs: `ask` sends the `read` parameter's bytes (`raw`) to the host at that number and takes back only what the host copies out, here nothing. See the `fahr` theory in [hol/](../../hol).

## See also

[`access`](access.md), [`str`](str.md), [arrays](array.md), [`void`](void.md), [`scan`](scan.md)
