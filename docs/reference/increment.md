<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>++</code>, <code>--</code> increment and decrement</h1>

*Operators.*

## Synopsis

```
x++
++x
x--
--x
```

## Description

Add one to a variable, or take one away. They are statements, not part of an expression, so `panic i64 b = a++;` is a compile error: `++` and `--` carry no value, and the prefix and postfix forms do the same thing. The change follows the [overflow mode](../design.md#overflow-modes) of the variable, exactly as [`+`](add.md) and [`-`](subtract.md) do: on `modulo u8` the step from 255 wraps to 0, while on `panic u8` a step the compiler cannot prove stays in range is refused.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    panic i64 x = 5;
    x++;
    ++x;
    x--;
    print(`${x}\n`);
    modulo u8 m = 255;
    m++;
    print(`${m}\n`);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
6
0
```

Used as a value, `++` is refused.

```fahr-refused
ngc void f(panic i64 a) {
    panic i64 b = a++;
}
ngc panic i64 main() {
    ret 0;
}
```

A step that `panic` on an unsigned type cannot prove in range is refused.

```fahr-refused
ngc panic i64 main() {
    panic u8 m = 255;
    m++;
    ret 0;
}
```

## In HOL4

`x++` lowers to a store of `Bin Plus (Var x) (Const 1)` into `x`, and `x--` to a store of `Bin Minus (Var x) (Const 1)`, each fitted to `x` by its mode: see `Store` and `Bin` in the `fahr` theory in [hol/](../../hol).

## See also

[`+` addition](add.md), [`-` subtraction](subtract.md), [`=` assignment](assign.md), [overflow modes](modulo.md)
