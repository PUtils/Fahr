<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>keep()</code></h1>

*Built in.*

## Synopsis

```
keep(s)
```

## Description

Under `ngc`, every [`str`](str.md) made in a block lives in that block's arena, which is freed in one step when the block ends. `keep(s)` copies a string out of the current block's arena into the one around it, so it outlives the block it was made in. It is used when a string built inside a loop or an inner block must be read after that block has ended.

A function's `return` already keeps its result in the caller's arena, so `keep` is for storing a string somewhere that outlives the block, such as a variable declared outside a loop.

## Example

```fahr
host void print(read str text) = 1;
ngc str label(panic i64 n) {
    str r = "#" + n.toStr();
    ret r;
}
ngc panic i64 main() {
    str last = "";
    for (panic i64 i = 0; i < 3; i++) {
        last = keep(label(i));
    }
    print(last + "\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
#2
```

## In HOL4

`keep` is about where a string is stored, not what it is: it copies the same code points into an outer arena, so the value is unchanged and only its lifetime differs. See the memory model in [the design](../design.md#strings).

## See also

[`str`](str.md), [`+` join](string-join.md), [`for` each](for-each.md)
