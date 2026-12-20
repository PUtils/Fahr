<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>switch</code></h1>

*Keywords and statements.*

## Synopsis

```
switch (value) { case ...: { } default: { } }
switch (value) { case ... => expr, else => expr }
```

## Description

Chooses among [cases](case.md) by a value. The value is worked out once, then the cases are tried in turn, and the first one that holds runs; if none holds and a [`default`](default.md) is written, it runs. The value is an integer of any width, a [`bool`](bool.md) or a [`str`](str.md); a structure goes a different way, and an [`enum`](enum.md) with cases is taken apart by [`match`](match.md), not here.

A case's body ends by itself: control leaves the switch at the end of a case, as in Rust and unlike C. To run on into the next case instead, a case ends with [`fallthrough`](fallthrough.md). A bare `break;` leaves the loop around the switch, and `break switch;` leaves only the switch.

A switch can also give a value, in an assignment or a return. Each arm is then one expression after `=>`, the arms are separated by commas, and the switch must cover every value, so a value-switch has a `default` or an `else`.

## Example

The cases are tried in turn, and the body of the first that holds runs.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    panic i64 op = 2;
    switch (op) {
        case 0: { print("zero\n"); }
        case 1, 2, 3: { print("small\n"); }
        default: { print("other\n"); }
    }
    ret 0;
}
```

Result:

```text
exit 0
stdout:
small
```

A switch used as a value gives one expression per arm, and covers every value with an `else`.

```fahr
ngc panic i64 main() {
    panic i64 op = 2;
    panic i64 r = switch (op) {
        case 0 => 10,
        case 1, 2, 3 => 20,
        else => 99,
    };
    ret r;
}
```

Result:

```text
exit 20
```

`break switch;` leaves the switch; a bare `break;` leaves the loop around it.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    for (panic i64 i = 0; i < 4; i++) {
        switch (i) {
            case 0: { print("start\n"); break switch; }
            case 2: { break; }
            default: { print("step\n"); }
        }
    }
    ret 0;
}
```

Result:

```text
exit 0
stdout:
start
step
```

A `switch` also chooses on a plain `enum`, one whose cases hold nothing, by its bare case names.

```fahr
host void print(read str text) = 1;
enum Color { red, green, blue }
ngc panic i64 main() {
    Color c = green;
    switch (c) {
        case red: { print("red\n"); }
        case green: { print("green\n"); }
        default: { print("other\n"); }
    }
    ret 0;
}
```

Result:

```text
exit 0
stdout:
green
```

An `enum` whose cases carry a payload is taken apart by [`match`](match.md), not `switch`.

```fahr-refused
enum Box { hold(modulo i64), empty }
ngc panic i64 main() {
    Box b = empty;
    switch (b) {
        case empty: { }
        default: { }
    }
    ret 0;
}
```

## In HOL4

The `fahr` theory does not yet define `switch`: it is a surface form, and `frc` does not yet lower it into the theory's statements. The page will state the theory fact once the definition covers it.

## See also

[`case`](case.md), [`default`, `else`](default.md), [`fallthrough`](fallthrough.md), [`match`](match.md), [`break`](break.md)
