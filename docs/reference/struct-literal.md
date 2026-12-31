<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> Struct literals</h1>

*Types.*

## Synopsis

```
Point p = Point { x: 1, y: 2 };
Pair<panic i64, str> q = Pair<panic i64, str> { first: 1, second: "a" };
```

## Description

A struct literal makes a [`struct`](struct.md) value from its fields: the struct's name, then each field's name and value in braces. Every field is given, once, in any order, so a field added to the struct is an error at every literal that leaves it out, as a case added to an enum is at every `match`. A comma after the last field is allowed.

Each value follows its field's type, as any value follows where it goes: `Point { x: 1, y: 2 }` gives `1` the type of `x`. A field with a [range](range-type.md) is proved to hold its value, so a struct with such a field, which cannot start as `= 0`, can start as a literal. A generic struct's literal names its types, `Pair<panic i64, str> { ... }`, as the type does anywhere else.

A struct literal is a value, and goes wherever a struct does: a variable, an assignment, an argument, a field of another literal, or `ret`. The values are worked out in the order they are written.

The type's name is always written, so `{ x: 1, y: 2 }` with no name is not a struct: the name keeps a struct literal apart from a [map](map.md)'s `{ "a": 1 }`. In a [fallback](fallback.md), a type's name right after the `{` is the type of the fallback's value, so a struct literal there is in parentheses: `find(k){(Point { x: 0, y: 0 })}`.

## Example

```fahr
host void print(read str text) = 1;
struct Point { panic i64 x; panic i64 y; }
struct Line { Point from; Point to; }
struct Rank { str name; panic i64 in 1..10 level; }

ngc Point mid(read Line l) {
    ret Point { x: (l.from.x + l.to.x) / 2, y: (l.from.y + l.to.y) / 2 };
}

ngc panic i64 main() {
    Point p = Point { y: 2, x: 1 };
    Line l = Line { from: p, to: Point { x: 11, y: 22 }, };
    Point m = mid(l);
    Rank r = Rank { name: "ada", level: 7 };
    print(`${m.x} ${m.y} ${r.name} ${r.level}\n`);
    panic i64 sum = m.x + m.y;
    if (sum is Undefined) { ret 0; }
    ret sum;
}
```

Result:

```text
exit 18
stdout:
6 12 ada 7
```

A field left out is an error.

```fahr-refused
struct Point { panic i64 x; panic i64 y; }
ngc panic i64 main() {
    Point p = Point { x: 1 };
    ret p.x;
}
```

So is a field given twice, or one the struct does not have.

```fahr-refused
struct Point { panic i64 x; panic i64 y; }
ngc panic i64 main() {
    Point p = Point { x: 1, y: 2, x: 3 };
    ret p.x;
}
```

```fahr-refused
struct Point { panic i64 x; panic i64 y; }
ngc panic i64 main() {
    Point p = Point { x: 1, y: 2, z: 3 };
    ret p.x;
}
```

A value outside a field's range is refused, as it is anywhere that range is written.

```fahr-refused
struct Rank { panic i64 in 1..10 level; }
ngc panic i64 main() {
    Rank r = Rank { level: 12 };
    ret r.level;
}
```

## In HOL4

A struct value is `Rec ((string # value) list)` in the `fahr` theory, with its fields in the struct's order, and `has (Struct fs) v` holds when the fields match `fs` in name, kind and order. The definition has no expression that makes a `Rec` yet, so frc's HOL4 form does not take a struct literal: `frc prove` and `frc hol` refuse a program that has one. See the `fahr` theory in [hol/](../../hol).

## See also

[`struct`](struct.md), [Generics](generics.md), [Fallbacks](fallback.md), [`map<K,V>`](map.md), [Range types](range-type.md)
