"""The hashes hash(x, method) gives, in Python, for tests/check_code.py to check frc's code against: crc32 as zlib has it, the 64-bit FNV-1a,
SipHash-2-4 with a key of 0, and SHA-256 as hashlib has it, its digest read as a number with its first byte the highest. Each takes the bytes a value is fed
as."""
import hashlib
import struct
import zlib

WORD = (1 << 64) - 1


def crc32(data):
    return zlib.crc32(data)


def fnv1a(data):
    h = 0xcbf29ce484222325
    for b in data:
        h = ((h ^ b) * 0x100000001b3) & WORD
    return h


def _rotl(x, r):
    return ((x << r) | (x >> (64 - r))) & WORD


def siphash(data, key=bytes(16)):
    k0, k1 = struct.unpack("<QQ", key)
    v = [k0 ^ 0x736f6d6570736575, k1 ^ 0x646f72616e646f6d, k0 ^ 0x6c7967656e657261, k1 ^ 0x7465646279746573]

    def rounds(n):
        for _ in range(n):
            v[0] = (v[0] + v[1]) & WORD
            v[1] = _rotl(v[1], 13) ^ v[0]
            v[0] = _rotl(v[0], 32)
            v[2] = (v[2] + v[3]) & WORD
            v[3] = _rotl(v[3], 16) ^ v[2]
            v[0] = (v[0] + v[3]) & WORD
            v[3] = _rotl(v[3], 21) ^ v[0]
            v[2] = (v[2] + v[1]) & WORD
            v[1] = _rotl(v[1], 17) ^ v[2]
            v[2] = _rotl(v[2], 32)
    n = len(data)
    whole = n - n % 8
    for i in range(0, whole, 8):
        m = int.from_bytes(data[i:i + 8], "little")
        v[3] ^= m
        rounds(2)
        v[0] ^= m
    m = int.from_bytes(data[whole:], "little") | (n & 255) << 56
    v[3] ^= m
    rounds(2)
    v[0] ^= m
    v[2] ^= 0xff
    rounds(4)
    return v[0] ^ v[1] ^ v[2] ^ v[3]


# SipHash's own test vectors, with the key 0 to 15
assert siphash(b"", bytes(range(16))) == 0x726fdb47dd0e0e31
assert siphash(bytes(range(15)), bytes(range(16))) == 0xa129ca6149be45e5

def sha256(data):
    return int.from_bytes(hashlib.sha256(data).digest(), "big")


METHODS = {"crc32": crc32, "fnv1a": fnv1a, "siphash": siphash, "sha256": sha256}


def inner_str(s):
    """A str inside an array, a struct, a list or a case: its length in 8 bytes, then its bytes"""
    b = s.encode()
    return len(b).to_bytes(8, "little") + b
