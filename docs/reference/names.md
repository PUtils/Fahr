<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Names</h1>

*Concepts.*

## Synopsis

```
panic i64 my-value = 5;     // a dash may continue a name
panic i64 const = 5;        // const is not reserved: it is an ordinary name
a - b                       // subtraction needs its spaces
```

## Description

A name identifies a variable, a function, a type, a field or a label. A name begins with a letter or an underscore, and continues with letters, digits and underscores. A dash `-` may also continue a name, so `my-value` is a single name. Because of this, subtraction needs its spaces: `a - b` subtracts, while `a-b` is one name. A dash cannot end a name, and a name cannot begin with a digit.

Names are case-sensitive, so `foo` and `Foo` are two different names.

- **A keyword is reserved** and cannot be a name. `over`, `ret`, `if` and the rest are the language's own words.
- **`const` is *not* reserved,** and is a perfectly good name. Fahr has no `const`; constants are named with labels instead, so the word is free for ordinary use (see [names and returns](../design.md#names-and-returns)). This is a deliberate difference from most C-family languages.
- **A name is declared once in a scope.** Re-declaring a name already in scope, even to shadow it in an inner block, is a compile error, `this name is already taken`. Fahr does not allow shadowing.

## Example

A dash continues a name, and `const` is just a name; here both hold values, and `const - my-value` subtracts with spaces.

```fahr
ngc panic i64 main() {
    panic i64 in 0..256 const = 200;
    panic i64 in 0..256 my-value = 42;
    ret const - my-value;
}
```

Result:

```text
exit 158
```

Case distinguishes names: `foo` and `Foo` are different.

```fahr
ngc panic i64 main() {
    panic i64 in 0..10 foo = 3;
    panic i64 in 0..10 Foo = 4;
    ret foo + Foo;
}
```

Result:

```text
exit 7
```

Re-declaring a name already in scope is refused, shadowing included.

```fahr-refused
ngc panic i64 main() {
    panic i64 x = 1;
    { panic i64 x = 2; }
    ret x;
}
```

The compiler reports `this name is already taken: x`.

A keyword cannot be used as a name. `over` is a keyword, so it is not available.

```fahr-refused
ngc panic i64 main() {
    panic i64 over = 5;
    ret over;
}
```

## Notes

Because a dash continues a name, write subtraction with spaces around the `-`; `total-tax` is one name, and `total - tax` is a subtraction. The symbol `!` and the word `not` are both negation, but they sit at different [precedence](precedence.md) levels: `!` binds tightly and `not` loosely.

## In HOL4

A name is not a construct with rules of its own in the `fahr` theory: it is carried as a plain string, as in `Var (Local "my-value")` or `Assign "x"`. What makes a string a legal name — the allowed characters, the dash rule, the reserved words — is the reader's lexical rule, settled before the theory sees the program, so there is no name-legality fact for the theory to state. This concept is not covered by the theory.

## See also

[operator precedence](precedence.md), [`ret`](ret.md), [initial values](initial-values.md), [overflow modes](overflow-modes.md)
