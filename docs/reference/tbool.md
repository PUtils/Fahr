<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>tbool</code></h1>

*Types.*

## Synopsis

```
tbool t = 0t-;
tbool[8] a = 0t10-0_0101;
```

## Description

A three-valued bit: known 0, known 1, or unknown. One `tbool` is one position, and `tbool[N]` is N of them. A literal starts with `0t`
and gives each position with `1`, `0` or `-` for unknown, the leftmost the highest position, so `a[0]` is the rightmost digit. `_` may
stand between digits. A one-digit literal is a `tbool`, and a longer one a `tbool[N]`. `true` and `false` go into a `tbool` as they are,
and `= 0` makes every position unknown.

The operators follow Kleene's logic: false and anything is false, true or anything is true, and otherwise unknown in gives unknown out.

| On | Not | And | Or | Xor | Implies | Iff |
|---|---|---|---|---|---|---|
| `tbool` | `!`, `not` | `&`, `and` | `\|`, `or` | `^` | `==>`, `implies` | `<==>`, `iff` |
| `tbool[N]`, position by position | `~` | `&&` | `\|\|` | `^` | `==>`, `implies` | `<==>`, `iff` |

Both sides of `&` and `|` on a `tbool` are worked out. Both arrays of an operator have the same length. `==` and `!=` give a `bool`: whether
every position is in the same state. A `tbool` is not a condition: `if (t)` is refused, and `t == 0t1` is one. There is no arithmetic,
order, shift or `#n` on `tbool`.

`${a}` writes the digits, the highest position first, with no `0t`. `a[i]` reads and writes one position, `for (tbool p in a)` walks
them, and `a.len` is N. `bitSize` of a `tbool[N]` is its two planes, 128 bits for each 64 positions or part of them, and of a `tbool` 2.

**Getting a binary value.**

- `t as bool`, and `a as uN` for a `tbool[N]` where N is an integer width, signed types too, with position `i` as bit `i`. frc allows the
  cast only where it proves every position known: a literal with no `-`, a `bool`, what `fill` gives, and what the operators make of
  those. A write that could bring in unknown, in a branch, a loop or a call that edits it, takes the proof away.
- `known(x)` gives an `option`: some with the value where every position is known, and none otherwise. The value is a `bool` for a
  `tbool`, a `uN` for a `tbool[N]` where N is an integer width, and a `bool[N]` for any other N.
- `fill(x)` gives every unknown position a random value, from the host's entropy, and keeps the known ones. `fill(x, seed)`, with a `u64`
  seed, gives the same result on every run: word `w` of the planes takes the first number SplitMix64 gives from the state `seed + w`, and
  an unknown position at bit `b` of that word takes the number's bit `b`. Either is proved known.

## Example

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    tbool[6] a = 0t10-0_01;
    tbool[6] b = 0t11-1-0;
    tbool t = 0t1;
    print(`${a && b} ${a || b} ${~a} ${t & a[3]} ${t | a[3]}\n`);
    tbool[8] c = 0t10-0_0101;
    modulo u8 x = fill(c, 7) as u8;
    panic i64 k = match (known(c)) { some v => v.value as panic i64, none => -1, };
    print(`${x} ${k}\n`);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
10-000 11-1-1 01-110 - 1
133 -1
```

A cast of what may have an unknown position is refused.

```fahr-refused
ngc panic i64 main() {
    tbool[8] a = 0t10100101;
    a[2] = 0t-;
    modulo u8 x = a as u8;
    ret 0;
}
```

So is a `tbool` as a condition.

```fahr-refused
ngc panic i64 main() {
    tbool t = 0t1;
    if (t) {
        ret 1;
    }
    ret 0;
}
```

## In HOL4

`hol/fahrTboolScript.sml` proves that each operation on the two planes gives Kleene's table at every position and never sets both bits,
and that the fill keeps every known position and leaves none unknown. `frc prove` does not take `tbool` yet.

## See also

[bool](bool.md), [as](as.md), [bitwise-not](bitwise-not.md), [implies](implies.md), [iff](iff.md)
