<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>upper()</code>, <code>lower()</code></h1>

*Built in.*

## Synopsis

```
s.upper()
s.lower()
```

## Description

`upper()` gives a copy of a [`str`](str.md) with each letter in upper case, and `lower()` a copy in lower case. The mapping is Unicode's, kept in one table, so it reaches past ASCII: `"héllo"` lowers to itself and `"HÉLLO"` lowers to `"héllo"`.

A few letters map to more than one, and that is kept: German `ß` upper-cases to `SS`, so the result can be longer than the input. `lower()` also knows the final sigma, so a capital Σ at the end of a word becomes `ς` rather than `σ`.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    print("Straße".upper() + "\n");
    print("HÉLLO".lower() + "\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
STRASSE
héllo
```

## In HOL4

In the `fahrStr` theory `upper` and `lower` map each code point through `map_char`, which looks it up in the Unicode runs and the one-to-many table; `lower` uses `lower_from` to pick the final sigma: see the `fahrStr` and `fahrUnicode` theories in [hol/](../../hol).

## See also

[`str`](str.md), [`trim`](trim.md), [`replace`](replace.md), [`for` each](for-each.md)
