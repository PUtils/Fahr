# API reference - bits.ifahr

Counting, finding and moving the bits of a 64-bit word. A narrower integer is widened with `as modulo u64`
first; the answers count from bit 0, the low end. The bits of one value are read and set with `x#n`, which
is part of the language, and rotation with `<<<` and `>>>`.

Capabilities: none.

## Functions

### popCount
How many bits of `x` are 1.

```fahr
ngc i64 in 0..65 popCount(modulo u64 x)
```

### leadingZeros
How many 0 bits come before the highest 1, from bit 63 down; 64 for 0.

```fahr
ngc i64 in 0..65 leadingZeros(modulo u64 x)
```

### trailingZeros
How many 0 bits come before the lowest 1, from bit 0 up; 64 for 0.

```fahr
ngc i64 in 0..65 trailingZeros(modulo u64 x)
```

### bitLength
How many bits `x` needs: one more than the place of its highest 1, and 0 for 0.

```fahr
ngc i64 in 0..65 bitLength(modulo u64 x)
```

### isPowerOfTwo
Whether `x` has exactly one bit that is 1.

```fahr
ngc bool isPowerOfTwo(modulo u64 x)
```

### nextPowerOfTwo
The smallest power of two that is `x` or more, 1 for 0, and none past bit 63.

```fahr
ngc option<modulo u64> nextPowerOfTwo(modulo u64 x)
```

### lowBits
A word whose `n` lowest bits are 1 and the rest 0.

```fahr
ngc modulo u64 lowBits(i64 in 0..65 n)
```

### reverseBits
The bits of `x` in the other order: bit 0 goes to bit 63.

```fahr
ngc modulo u64 reverseBits(modulo u64 x)
```

### swapBytes
The eight bytes of `x` in the other order.

```fahr
ngc modulo u64 swapBytes(modulo u64 x)
```

