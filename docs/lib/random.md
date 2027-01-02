# API reference - random.ifahr

Numbers that look random, from a generator whose whole state is a `Random`: xoshiro256**, seeded through
SplitMix64. A seed gives the same numbers on every machine, always, so a test or a simulation can be run again.
It is not for secrets: a generator's numbers can be worked out from enough of them. What has to be secret is read
from the system's entropy itself. Only `fromEntropy` reads it.

Capabilities: entropy (6).

## Structs

### Random
The state of a generator. Each number taken from it moves it on.

```fahr
struct Random {
    modulo u64 s0;
    modulo u64 s1;
    modulo u64 s2;
    modulo u64 s3;
}
```

## Enums

### RandomError
Why there is no generator.

```fahr
enum RandomError {
    noEntropy;
}
```

## Functions

### seeded
The generator that `seed` starts. The same seed gives the same numbers, forever.

```fahr
ngc Random seeded(modulo u64 seed)
```

### fromEntropy
A generator started from the system's entropy, so each run differs.

```fahr
ngc throws(RandomError) Random fromEntropy()
```

### nextU64
The next 64 bits.

```fahr
ngc modulo u64 nextU64(edit Random r)
```

### below
A number from 0 up to but not including `n`, each as likely as the others.

```fahr
ngc modulo u64 below(edit Random r, modulo u64 n) requires n > 0
```

### between
A number from `low` up to and including `high`, each as likely as the others.

```fahr
ngc modulo i64 between(edit Random r, modulo i64 low, modulo i64 high) requires low <= high
```

### nextF64
A float from 0 up to but not including 1, each of the 2 to the 53 steps of 2 to the -53 as likely as the others.

```fahr
ngc f64 nextF64(edit Random r)
```

