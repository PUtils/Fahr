<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>for</code> each</h1>

*Keywords and statements.*

## Synopsis

```
for (T x in e) { }
for (edit T x in e) { }
```

## Description

A for-each loop walks the elements of an array or the code points of a [`str`](str.md), one at a time, binding each to `x`. The element type `T` is written in front of the name, with its [overflow mode](../design.md#overflow-modes) where it is a number. Over a `str`, `x` is each code point as an integer, so a `u32` holds any of them.

Written `for (T x in e)`, `x` is a copy, and changing it does not touch what is in `e`. Written `for (edit T x in e)`, `x` stands for the element itself, and assigning to it writes back in place; this form is for an array, not a `str`, which is immutable. A for-each loop always ends, since it runs once per element.

It also walks a [`list<T>`](list.md), front to back, and a [`map<K,V>`](map.md), whose pairs come in insertion order and bind two names at once, `for (K k, V v in m)`. A list or map cannot change size inside the loop either, so the loop still always ends.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    modulo i64[3] a = 0;
    for (panic i64 i = 0; i < 3; i++) { a[i] = (i + 1) as modulo i64; }
    for (edit modulo i64 v in a) { v = v * 10; }
    modulo i64 sum = 0;
    for (modulo i64 v in a) { sum = sum + v; }
    print(sum.toStr() + "\n");
    for (modulo u32 c in "hé") { print(c.toStr() + " "); }
    print("\n");
    ret 0;
}
```

Result:

```text
exit 0
stdout:
60
104 233 
```

Over a `list`, and over a `map` two names at a time, in insertion order.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    list<panic i64> xs = [3, 1, 2];
    panic i64 sum = 0;
    for (panic i64 x in xs) { sum = sum + x; }
    print(`sum ${sum}\n`);
    map<str, panic i64> m = { "x": 1, "y": 2 };
    for (str k, panic i64 v in m) { print(`${k}=${v}\n`); }
    ret 0;
}
```

Result:

```text
exit 0
stdout:
sum 6
x=1
y=2
```

## In HOL4

In the `fahr` theory, a for-each over a `str` is `Each name x d e body`, which takes each code point of `e` in `x` in turn, and `Walk` records how far it has got: see the `fahr` theory in [hol/](../../hol).

## See also

[`for`](for.md), [`while`](while.md), [`str`](str.md), [`break`](break.md), [`continue`](continue.md)
