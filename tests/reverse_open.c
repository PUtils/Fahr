/* For tests/check_reverse.py: opens a version-2 nanoFahr file the way the decrypting runner will, with nanoFahr's own ChaCha20 and
   Poly1305 (tools/nf_crypto.c). For each region it takes the key its slot names from the data section (a literal key), checks the region's
   tag over its ciphertext, and decrypts it: nonce the region's index, block counter i / 8 and offset (i % 8) * 8 for instruction i.
   It writes the code section with every region decrypted, and ends with 3 when a tag does not verify.

   usage: reverse_open FILE.nfb OUT.code */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "nf_crypto.h"

static uint64_t le64(const uint8_t *p)
{
    uint64_t v = 0;
    for (int i = 7; i >= 0; i--) {
        v = v << 8 | p[i];
    }
    return v;
}

int main(int argc, char **argv)
{
    if (argc != 3) {
        fprintf(stderr, "usage: reverse_open FILE.nfb OUT.code\n");
        return 2;
    }
    FILE *f = fopen(argv[1], "rb");
    if (f == NULL) {
        return 2;
    }
    static uint8_t b[1 << 24];
    size_t len = fread(b, 1, sizeof b, f);
    fclose(f);
    if (len < 72 || le64(b + 4) % (1ULL << 32) != 2) {
        fprintf(stderr, "reverse_open: not a version-2 file\n");
        return 2;
    }
    uint64_t n = le64(b + 8), caps = le64(b + 32), data_len = le64(b + 40), rc = le64(b + 56), kc = le64(b + 64);
    uint64_t roff = 72 + 4 * caps, koff = roff + 48 * rc, coff = koff + 24 * kc, doff = coff + 8 * n;
    if (doff + data_len != len) {
        fprintf(stderr, "reverse_open: the sections do not fill the file\n");
        return 2;
    }
    int bad = 0;
    for (uint64_t r = 0; r < rc; r++) {
        const uint8_t *e = b + roff + 48 * r;
        uint64_t start = le64(e), end = le64(e + 8), slot = le64(e + 16);
        const uint8_t *k = b + koff + 24 * slot;
        uint64_t provider = le64(k), arg = le64(k + 8), arg_len = le64(k + 16);
        if (slot >= kc || provider != 0 || arg_len != 32 || arg + 32 > data_len || end > n || start >= end) {
            fprintf(stderr, "reverse_open: region %llu is not one this test opens\n", (unsigned long long)r);
            return 2;
        }
        const uint8_t *key = b + doff + arg;
        uint8_t nonce[12] = {0}, block[64], tag[16];
        for (int i = 0; i < 4; i++) {
            nonce[i] = (uint8_t)(r >> (8 * i));
        }
        nf_chacha20_block(key, 0xFFFFFFFFu, nonce, block);
        nf_poly1305(block, b + coff + 8 * start, 8 * (end - start), tag);
        if (memcmp(tag, e + 24, 16) != 0) {
            printf("region %llu: the tag does not verify\n", (unsigned long long)r);
            bad = 1;
            continue;
        }
        for (uint64_t i = 0; i < end - start; i++) {
            nf_chacha20_block(key, (uint32_t)(i / 8), nonce, block);
            for (int j = 0; j < 8; j++) {
                b[coff + 8 * (start + i) + j] ^= block[(i % 8) * 8 + j];
            }
        }
        printf("region %llu: instructions %llu to %llu, slot %llu\n", (unsigned long long)r, (unsigned long long)start,
               (unsigned long long)end, (unsigned long long)slot);
    }
    FILE *o = fopen(argv[2], "wb");
    if (o == NULL || fwrite(b + coff, 1, 8 * n, o) != 8 * n || fclose(o) != 0) {
        return 2;
    }
    return bad ? 3 : 0;
}
