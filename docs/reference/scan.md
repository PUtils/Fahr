<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>scan</code></h1>

*Host calls.*

## Synopsis

```
host panic u64 scan(edit panic u8[] buf) = 2;
panic u64 n = scan(buf);
```

## Description

`scan` is the built-in host call that reads bytes from the program's standard input. It is number `2`, and like every built-in it keeps that number wherever the program runs. Its one parameter is taken by [`edit`](access.md) borrow: the host fills the buffer with the bytes it read, up to the buffer's length, and never sees the rest of the program's memory. The call returns how many bytes it read, which is at most the buffer's length and `0` at end of input.

Only copied bytes cross, into the buffer and no further; the program chooses how big a buffer to offer and so how much it reads at once. A program may name the call anything, since the number, not the name, picks it.

## Example

A program that reads from standard input into a 64-byte buffer. The reference runs it with no input, so the read ends at once and returns `0`; given input, the buffer would hold the bytes read and `n` their count.

```fahr
host panic u64 scan(edit panic u8[] buf) = 2;
host void print(read str text) = 1;
ngc panic i64 main() {
    panic u8[64] buf = 0;
    panic u64 n = scan(buf);
    if (n == 0) {
        print("no input\n");
    }
    ret 0;
}
```

Result:

```text
exit 0
stdout:
no input
```

## In HOL4

`frc hol` renders the declaration as `Host [("buf", Edit, Array NONE (Int (ty Panic U8)))] 2 (SOME (Int (ty Panic U64)))`: the `edit` buffer, the number `2`, and a result. The `fahr` theory defines how such a `Host` call runs: `ask` tells the host the `room` in each `edit` parameter, and `fill` writes the numbers the host sends back over the buffer's bytes, a host that writes past the room ending the program. The theory gives this general shape for an `edit`-filling call rather than a named `scan`. See the `fahr` theory in [hol/](../../hol).

## See also

[`print`](print.md), [`access`](access.md), [arrays](array.md), [`u64`](u64.md)
