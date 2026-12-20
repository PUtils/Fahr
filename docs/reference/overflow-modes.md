<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Overflow modes</h1>

*Concepts.*

## Synopsis

```
panic i64 a = 0;        // proved not to overflow
clamp i16 b = 0;        // stays at the ends
modulo u8 c = 0;        // wraps
assertive i32 d = 0;    // overflow stops the program
wassertive i32 e = 0;   // overflow wraps, silently
```

## Description

Every integer type carries an overflow mode, written in front of it. There is no default, and an integer type without a mode is a compile error. The mode is part of the type, so it is written everywhere a type is: on variables, fields, parameters, return types and type arguments.

There are exactly five modes:

| Mode | A result that does not fit |
|---|---|
| `panic` | Is proved not to happen on an unsigned type, or is a compile error; on a signed type it gives [`Undefined`](is-undefined.md) |
| `clamp` | Stops at the nearest end of the range |
| `modulo` | Wraps around the range |
| `assertive` | Ends the program, exit code 126, saying nothing |
| `wassertive` | Wraps, like `modulo`, saying nothing |

Two rules govern how an expression picks its mode:

- **The destination decides.** An expression follows the mode of where it is written, whatever its operands' modes are. So `a + b` written into a `clamp` clamps.
- **With no destination, the operands must agree.** In a place with no declared mode — a comparison, an index, a shift amount, a host-call argument — the operands must share a mode, or it is a compile error.

**A range type's mode is optional.** Without one, every write is *proved* to be in range (see [range types](range-type.md)); with one, the mode handles a value that falls outside, at the range's ends.

**When the mode applies** is `express each` by default: each `+`, `-`, `*`, `/` and `%` fits its own result. [`fahr.config`](../design.md#overflow-modes) can switch to `express end`, which fits once, at the whole expression's exact value.

## Example

By default each operation fits its own result. With `clamp i16`, whose top is 32767, `a + a - a` with `a` of 30000 first clamps `a + a` to 32767, then subtracts 30000, giving 2767.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    clamp i16 a = 30000;
    clamp i16 r = a + a - a;
    print(r.toStr() + "\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
2767
```

On a range type, `clamp` holds a value at the range's end: `50 + 80` in `0..100` becomes 99, the last value in the range. `modulo` wraps instead: `19 + 1` in `10..20` becomes 10.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    clamp i64 in 0..100 hp = 50;
    hp = hp + 80;
    modulo i64 in 10..20 k = 19;
    k = k + 1;
    print(`${hp} ${k}\n`);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
99 10
```

`assertive` ends the program when a value does not fit. Here the sum leaves the range `0..100`, so the run stops with exit code 126.

```fahr
ngc panic i64 main() {
    panic i64 bump = 200;
    assertive i64 in 0..100 n = 50;
    n = n + (bump as assertive i64);
    ret n;
}
```

Result:

```text
exit 126
```

Where there is no destination, as in a comparison, operands of different modes are refused: there is nothing to say which mode the arithmetic should follow.

```fahr-refused
ngc panic i64 main() {
    clamp i16 a = 1;
    modulo i16 b = 2;
    if (a + b > 0) { ret 1; }
    ret 0;
}
```

The compiler reports `these have different overflow modes, and nothing says which one to use: cast one with as`.

## Notes

A single variable's mode can be changed for the rest of a scope with the `over` statement, `over(x, modulo);`, which this page is distinct from: this page is the mode system itself, while the [`over`](../design.md#changing-a-mode-over) keyword is one way to apply a different mode locally. (The dedicated `over` reference page is still to be written; it is linked from the index once it exists.)

`f64` and the other floats, `bool`, `infi` and `inff` have no overflow mode: a float result past its range is an infinity, not a wrapped or clamped value. The mode a `panic` signed type reserves for `Undefined` is its lowest value.

## In HOL4

Overflow modes are a construct of the `fahrInt` theory in [hol/](../../hol): the datatype `mode = Modulo | Clamp | Panic | Assertive | Wassertive` names the five, and the function `fit` defines what each does to a value against a destination, giving `Fits`, `Warns`, `Undef`, `Stops` or `Refused`. A destination `dest` carries its `mode` together with the integer width and the optional range, so a typed value in the `fahr` theory, `Int (ty Clamp I16)` or `Int (rg (SOME Modulo) I64 10 20)`, carries its mode with it.

## See also

[`panic`](panic.md), [`clamp`](clamp.md), [`modulo`](modulo.md), [`assertive`](assertive.md), [`wassertive`](wassertive.md), [range types](range-type.md), [`is Undefined`](is-undefined.md), [`as`, and casts](as.md)
