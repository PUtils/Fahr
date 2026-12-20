<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>const</code></h1>

*Keywords and statements.*

## Description

There is no `const` in Fahr. A compile-time constant is a [label](label.md), `@NAME (value)`; a `const` qualifier on a declaration is not a part of the language. `const` is also not a reserved word, so it is an ordinary name, free to use for a variable or a function.

See [names and returns](../design.md#names-and-returns).

## Example

`const` is an ordinary name: this program uses it for a variable.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    modulo i64 const = 40;
    const = const + 2;
    print(`${const}\n`);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
42
```

Written as a qualifier on a declaration, `const` is refused: it is read as a name, and the type that follows has no place.

```fahr-refused
ngc panic i64 main() {
    const i64 x = 5;
    ret 0;
}
```

## In HOL4

The `fahr` theory has no `const`: there is no such qualifier to define. A label's value is substituted before the theory's form, so it too is not a construct there. See the `fahr` theory in [hol/](../../hol).

## See also

[Labels, `@`](label.md), [`@NAME`](label.md), [`modulo`](modulo.md)
