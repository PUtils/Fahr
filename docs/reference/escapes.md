<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Escapes</h1>

*Concepts.*

## Synopsis

```
"\n  \t  \"  \\  \u{1F600}"
```

## Description

Inside a [`str`](str.md) a backslash begins an escape, a short way of writing a character that is awkward to type as itself:

| Escape | Is |
|---|---|
| `\n` | A newline |
| `\t` | A tab |
| `\"` | A double quote, which would otherwise end the string |
| `\\` | A backslash |
| `\u{...}` | The code point whose number is the hexadecimal in the braces, as `\u{1F600}` for 😀 |

The reader turns each escape into its code points while it reads the string, so the resulting `str` holds those code points like any other.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    print("a\tb\n");
    print("\"q\"\\\n");
    print("\u{1F600}\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
a	b
"q"\
😀
```

## In HOL4

An escape is resolved to its code points before the theory sees the string, so the literal is a plain `Chars` of those code points in the `fahr` theory, with no escape-specific fact of its own: see the `fahr` theory in [hol/](../../hol).

## See also

[`str`](str.md), [templates](templates.md), [character literals](char-literal.md)
