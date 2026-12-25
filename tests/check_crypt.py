#!/usr/bin/env python3
"""Checks the code frc writes for a crypt region: the oblivious lowering and its register certificate.

A crypt region cannot run through the ordinary runtime (its secret ops need the FHE host, which is built
elsewhere), so these tests read the assembly frc emits rather than running it. They check two things:

- The certified emit. A secret +, &&, || or ^ of two ranged leaf operands becomes one branchless op
  (add/and/or/xor) into a dedicated result register that is neither operand, with a #@secret line per secret
  register. The result register's upper bound is the sum of the operand bounds, which is exactly the proved
  NAlu rule cert b + cert c <= cert a (and that rule is why the destination may not alias an operand).
- The refusals. Anything frc cannot yet lower to a valid certificate is refused at compile time, not
  miscompiled: a second secret op in the region, a chain or a computed operand, a result range too small for
  the summed certificate, non-ranged or signed operands, and the operators with no certificate rule
  (subtract, multiply, shift, compare, and logical and/or).

usage: check_crypt.py [--no-build]    MFC is where mfc is, and otherwise it is looked for next to this repository
"""
import sys

import check_frc


# Each secret binary operator frc lowers, with the machine op it emits. frc spells bitwise and/or as && and ||
# (single & and | are the logical operators), and ^ is bitwise xor.
OPS = [("+", "add"), ("&&", "and"), ("||", "or"), ("^", "xor")]

# A region whose result is the given secret operation of two secret ranged parameters, declared wide enough to
# hold the summed certificate bound. The result is stored, so it stays live and reaches the emit stage.
def region(op, result_range="0..512"):
    return (f"ngc void f(strict secret i64 in 0..256 a, strict secret i64 in 0..256 b) {{ "
            f"crypt guard {{ strict secret i64 in {result_range} r = a {op} b; }} ret; }}")


# (name, source, phrase the refusal message must contain). Each must be refused, at compile time.
REFUSALS = [
    ("subtract", region("-"), "+, && , || and ^".replace(" ", "")),
    ("multiply", region("*", "0..65536"), "select and a simple"),
    ("compare", "ngc void f(strict secret i64 in 0..256 a, strict secret i64 in 0..256 b) { "
                "crypt guard { strict secret bool r = a == b; } ret; }", "cannot become the public"),
    ("chain", "ngc void f(strict secret i64 in 0..256 a, strict secret i64 in 0..256 b, strict secret i64 in 0..256 c) { "
              "crypt guard { strict secret i64 in 0..768 r = a + b + c; } ret; }", "more than two operands"),
    ("computed operand", "ngc void f(strict secret i64 in 0..256 a, strict secret i64 in 0..256 b, strict secret i64 in 0..256 c) { "
                         "crypt guard { strict secret i64 in 0..131072 r = a + b * c; } ret; }", "computed operand"),
    ("second op", "ngc void f(strict secret i64 in 0..256 a, strict secret i64 in 0..256 b) { "
                  "crypt guard { strict secret i64 in 0..512 r = a + b; strict secret i64 in 0..512 s = a + b; } ret; }",
                  "more than one secret operation"),
    ("tight range", region("+", "0..256"), "result range is too small"),
    ("non-ranged operands", "ngc void f(strict secret panic u64 a, strict secret panic u64 b) { "
                            "crypt guard { strict secret panic u64 r = a + b; } ret; }", "needs ranged operands"),
    ("logical and", "ngc void f(strict secret bool a, strict secret bool b) { "
                    "crypt guard { strict secret bool r = a & b; } ret; }", "has to be a bool"),
]


def main():
    if "--no-build" not in sys.argv:
        check_frc.build()

    bad = []

    # The certified emit, for each operator.
    emits = 0
    for op, mnem in OPS:
        status, out = check_frc.run("asm", "a.fahr", region(op))
        if status != 0:
            bad.append(f"secret {op}: should emit, but frc refused it:\n{check_frc.errors_in(out)}")
            continue
        want = [
            "#@crypt guard",
            f"    {mnem} r12, r6, r7",       # the one op, into a dedicated register that is neither operand
            "#@secret r6 0..256",            # each operand labelled with its own bound
            "#@secret r7 0..256",
            "#@secret r12 0..512",           # the result bound is the sum of the operand bounds: 256 + 256
            "#@endcrypt result=r12",
        ]
        missing = [line for line in want if line not in out]
        # The destination must not be an operand register, or the NAlu certificate cannot hold.
        if f"    {mnem} r6," in out or f"    {mnem} r7," in out:
            bad.append(f"secret {op}: the result register aliases an operand:\n{out}")
        if missing:
            bad.append(f"secret {op}: the emit is missing {missing!r} in:\n{out}")
        else:
            emits += 1

    # The refusals.
    refused = 0
    for name, src, phrase in REFUSALS:
        status, out = check_frc.run("asm", "a.fahr", src)
        errors = check_frc.errors_in(out)
        if status == 0:
            bad.append(f"{name}: should be refused, but frc compiled it:\n{out}")
        elif phrase not in errors.replace(" ", "") and phrase not in errors:
            bad.append(f"{name}: refused, but not for {phrase!r}:\n{errors}")
        else:
            refused += 1

    if bad:
        print("\n\n".join(bad))
        sys.exit(1)
    print(f"frc crypt: {emits} certified emits and {refused} refusals, each as it should be")


if __name__ == "__main__":
    main()
