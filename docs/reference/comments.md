<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Comments</h1>

*Concepts.*

## Synopsis

```
// to the end of the line
/* across lines */
```

## Description

Text the compiler ignores. A `//` comment runs to the end of its line; a `/* ... */` comment runs to its closing `*/` and may cross lines. Block comments do not nest.

## Example

```fahr
// A comment.
/* Another, across
   two lines. */
ngc panic i64 main() {
    ret 0; // done
}
```

Result:

```text
exit 0
```

## In HOL4

Comments carry no fact in the core's definition: they are dropped when the program is read, before the tree the `fahr` theory in [hol/](../../hol) works over.
