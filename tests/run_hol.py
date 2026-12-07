"""Runs a program in the form frc prints it in for HOL4, as hol/fahrScript.sml defines it. It is a second reading of that definition, in Python, so that thousands of programs
can be run in the time HOL4 takes for one. tests/check_proofs.py compares it with microFahr's compiler, and hol/fahrProgramsScript.sml runs some of the same programs in HOL4."""
import re

TOKEN = re.compile(r'\s*(?:("(?:\\.|[^"\\])*")|(-?\d+)|([A-Za-z_]\w*)|([()\[\];,]))')
BITS = {"4": 4, "8": 8, "16": 16, "32": 32, "64": 64, "128": 128, "256": 256}


class Rejected(Exception):
    """The definition has no meaning for this: the compiler has to refuse the program."""


class Stopped(Exception):
    """An assertive stop."""


class TooLong(Exception):
    pass


def parse(text):
    """A term as nested tuples: a constructor with its arguments, a list, a tuple as ("pair", ...), a number or a string."""
    toks, pos = [], 0
    text = text.strip()
    while pos < len(text):
        m = TOKEN.match(text, pos)
        toks.append(m)
        pos = m.end()
    i = 0

    def atom():
        nonlocal i
        m = toks[i]
        i += 1
        if m[1]:
            return ("str", re.sub(r"\\(\d{3}|.)", lambda e: {"n": "\n", "t": "\t"}.get(e[1], chr(int(e[1])) if e[1].isdigit() else e[1]), m[1][1:-1]))
        if m[2]:
            return int(m[2])
        if m[3]:
            return (m[3],)
        close = {"(": ")", "[": "]"}[m[4]]
        items = []
        while toks[i][4] != close:
            items.append(term())
            if toks[i][4] in (",", ";"):
                i += 1
        i += 1
        return items if close == "]" else items[0] if len(items) == 1 else ("pair", *items)

    def term():
        nonlocal i
        head = atom()
        args = []
        while i < len(toks) and toks[i][4] not in (")", "]", ";", ","):
            args.append(atom())
        return (*head, *args) if args else head

    out = term()
    assert i == len(toks)
    return out


def read(text):
    """The program frc printed: its globals, functions and hosts."""
    structs = {m[1]: parse(m[2]) for m in re.finditer(r"Overload (struct_\d+)\[local\] = ``(.*?)``", text, re.S)}

    def put_structs(t):
        if isinstance(t, tuple):
            if len(t) == 1 and t[0] in structs:
                return put_structs(structs[t[0]])
            return tuple(put_structs(x) for x in t)
        return [put_structs(x) for x in t] if isinstance(t, list) else t

    decls = put_structs(parse(re.search(r"val globals = ``(\[.*?\]) : ", text, re.S)[1]))
    funcs = {m[1]: put_structs(parse(m[2])) for m in re.finditer(r'\("([^"]+)", ``((?:Fun|Host) .*?)``\)', text, re.S)}
    return decls, funcs


UNDEFINED = ("Undefined",)

# A str is a Python str: its characters are its code points. upper() and lower() are Python's, which is the Unicode data hol/unicode.py writes out.
WHITE = "\t\n\v\f\r \u00a0\ufeff\u2028\u2029\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a\u202f\u205f\u3000"


def clip(i, n):
    return max(n + i, 0) if i < 0 else min(i, n)


def scan(p, s):
    """Where p is found in s, each match after the one before: every place if p is empty."""
    if not p:
        return list(range(len(s) + 1))
    out, i = [], 0
    while i < len(s):
        if s.startswith(p, i):
            out.append(i)
            i += len(p)
        else:
            i += 1
    return out


def swap(p, t, s, keep):
    """Each match of p, by number, becomes t if keep says so."""
    out, i, k = [], 0, 0
    while True:
        if not p:
            out.append(t if keep(k) else "")
            k += 1
            if i == len(s):
                return "".join(out)
            out.append(s[i])
            i += 1
        elif i == len(s):
            return "".join(out)
        elif s.startswith(p, i):
            out.append(t if keep(k) else p)
            k += 1
            i += len(p)
        else:
            out.append(s[i])
            i += 1


def filler(n, p, s):
    if n <= len(s) or not p:
        return ""
    k = n - len(s)
    return (p * k)[:k]


def to_text(v):
    if v is UNDEFINED:
        return "Undefined"
    if type(v) is bool:
        return "true" if v else "false"
    if type(v) in (int, str):
        return str(v)
    raise Rejected("toStr of something else")


class Dest:
    memo = {}

    def __init__(self, t):
        if t[0] == "ty":
            self.mode, self.ity, self.range = t[1][0], t[2][0], None
        else:
            self.mode = None if t[1] == ("NONE",) else t[1][1][0]
            self.ity, self.range = t[2][0], (t[3], t[4])
        bits, self.signed = BITS[self.ity[1:]], self.ity[0] == "I"
        self.bits = bits
        low = -(1 << bits - 1) if self.signed else 0
        self.undefined = self.mode == "Panic" and self.signed and self.range is None
        self.low, self.high = self.range or (low + self.undefined, low + (1 << bits))

    @classmethod
    def of(cls, t):
        key = repr(t)
        if key not in cls.memo:
            cls.memo[key] = cls(t)
        return cls.memo[key]


class Machine:
    def __init__(self, decls, funcs, host, steps=2_000_000):
        self.funcs, self.host, self.left, self.warnings = funcs, host, steps, 0
        self.vars, self.globals, self.fixed = {}, {}, frozenset()
        first = {}
        for _, name, kind, init in decls:
            first[name[1]] = self.write(kind, init[1] if init[0] == "SOME" else ("Clear", kind))
        self.globals = first

    # Numbers

    def fit(self, d, i):
        if d.low <= i < d.high:
            return i
        if d.mode in ("Modulo", "Wassertive"):
            self.warnings += d.mode == "Wassertive"
            return d.low + (i - d.low) % (d.high - d.low)
        if d.mode == "Clamp":
            return d.low if i < d.low else d.high - 1
        if d.mode == "Assertive":
            raise Stopped
        if d.undefined:
            return UNDEFINED
        raise Rejected(f"{i} does not fit")

    def put(self, d, v):
        if v is UNDEFINED:
            if d.undefined:
                return v
            raise Rejected("Undefined has no place here")
        if type(v) is not int:
            raise Rejected("not a number")
        return self.fit(d, v)

    def inner(self, d):
        if d.mode in (None, "Panic") and d.range:
            return Dest.of(("ty", ("Panic",), (d.ity,)))
        return d

    def opr(self, d, f, a, b):
        """opr in the definition: bit operations on the bits of d's type, the rest as arith."""
        w, size = d.bits, 1 << d.bits
        u = a % size

        def back(x):
            return x - size if d.signed and x >= size >> 1 else x

        if f in ("BitAnd", "BitOr", "BitXor"):
            v = b % size
            return back(u & v if f == "BitAnd" else u | v if f == "BitOr" else u ^ v)
        if f in ("Shl", "Shr", "Rotl", "Rotr"):
            if not 0 <= b < w:
                return None
            if f == "Shl":
                return back(a * (1 << b) % size)
            if f == "Shr":
                return a >> b
            n = b if f == "Rotl" else (w - b) % w
            return back((u << n | u >> (w - n)) % size)
        return self.arith(f, a, b)

    def arith(self, f, a, b):
        if f in ("Divide", "Remainder"):
            if b == 0:
                raise Rejected("divides by 0")
            q = abs(a) // abs(b) * (1 if (a < 0) == (b < 0) else -1)
            return q if f == "Divide" else a - q * b
        return a + b if f == "Plus" else a - b if f == "Minus" else a * b

    # Expressions

    def lookup(self, n):
        where = self.vars if n[0] == "Local" else self.globals
        if n[1][1] not in where:
            raise Rejected(f"{n[1][1]} has no value here")
        return where[n[1][1]]

    def number(self, d, e):
        v = self.put(Dest.of(d), self.eval(d, e))
        if v is UNDEFINED:
            raise Rejected("Undefined is used")
        return v

    def text(self, e):
        v = self.eval(self.PLAIN, e)
        if type(v) is not str:
            raise Rejected("not a str")
        return v

    def truth(self, d, e):
        v = self.eval(d, e)
        if type(v) is not bool:
            raise Rejected("not a bool")
        return v

    def eval(self, d, e):
        self.left -= 1
        if self.left < 0:
            raise TooLong
        op = e[0]
        if op == "Const":
            return e[1]
        if op == "Var":
            return self.lookup(e[1])
        if op == "Bin":
            a, b = self.eval(d, e[2]), self.eval(d, e[3])
            f = e[1][0]
            t = Dest.of(d)
            if a is UNDEFINED and type(b) is int and f not in ("Divide", "Remainder"):
                if self.opr(t, f, 0, b) is None:
                    raise Rejected("a shift by the width or more")
            if a is UNDEFINED or b is UNDEFINED:
                if f in ("Divide", "Remainder") and (b is UNDEFINED or b == 0):
                    raise Rejected("an Undefined divisor, or 0")
                return self.put(self.inner(t), UNDEFINED)
            if type(a) is not int or type(b) is not int:
                raise Rejected("not numbers")
            r = self.opr(t, f, a, b)
            if r is None:
                raise Rejected("a shift by the width or more")
            return self.put(self.inner(t), r)
        if op == "Flip":
            a, t = self.eval(d, e[1]), Dest.of(d)
            if a is UNDEFINED:
                return self.put(self.inner(t), a)
            if type(a) is not int:
                raise Rejected("not a number")
            size = 1 << t.bits
            r = size - 1 - a % size
            return self.put(self.inner(t), r - size if t.signed and r >= size >> 1 else r)
        if op in ("Bit", "WithBit"):
            wrap, c = e[1] == ("T",), Dest.of(e[2])
            v = self.put(c, self.eval(e[2], e[3]))
            k = self.eval(e[2], e[4])
            t = self.truth(e[2], e[5]) if op == "WithBit" else None
            if type(k) is not int or not (type(v) is int or op == "WithBit" and v is UNDEFINED):
                raise Rejected("a bit of something that is not a number")
            if wrap:
                k %= c.bits
            elif not 0 <= k < c.bits:
                raise Rejected("a bit past the width")
            if v is UNDEFINED:
                return self.put(c, v)
            size = 1 << c.bits
            u = v % size
            if op == "Bit":
                return bool(u >> k & 1)
            u = u | 1 << k if t else u & ~(1 << k)
            return self.put(c, u - size if c.signed and u >= size >> 1 else u)
        if op == "Implies":
            return not self.truth(d, e[1]) or self.truth(d, e[2])
        if op == "Iff":
            a = self.truth(d, e[1])
            return a == self.truth(d, e[2])
        if op == "Cast":
            return self.put(Dest.of(e[1]), self.put(Dest.of(e[2]), self.eval(e[2], e[3])))
        if op == "Index":
            a, i = self.eval(d, e[1]), self.number(e[2], e[3])
            if type(a) is not list or not 0 <= i < len(a):
                raise Rejected(f"index {i} is outside")
            return a[i]
        if op == "Field":
            return dict(self.eval(d, e[1])[1])[e[2][1]]
        if op == "Length":
            v = self.eval(d, e[1])
            return len(v.encode()) if type(v) is str else len(v)
        if op == "BoolConst":
            return e[1] == ("T",)
        if op == "Compare":
            a, b = self.number(e[2], e[3]), self.number(e[2], e[4])
            return a == b if e[1] == ("Equal",) else a < b if e[1] == ("Less",) else a <= b
        if op == "In":
            return e[3] <= self.number(e[1], e[2]) < e[4]
        if op == "IsUndefined":
            return self.put(Dest.of(e[1]), self.eval(e[1], e[2])) is UNDEFINED
        if op == "Not":
            return not self.truth(d, e[1])
        if op == "And":
            return self.truth(d, e[1]) and self.truth(d, e[2])
        if op == "Or":
            return self.truth(d, e[1]) or self.truth(d, e[2])
        if op == "Choose":
            return self.eval(d, e[2] if self.truth(d, e[1]) else e[3])
        if op == "Text":
            return [ord(c) for c in e[1][1]]
        if op == "Chars":
            return "".join(map(chr, e[1]))
        if op == "Join":
            return self.text(e[1]) + self.text(e[2])
        if op == "Order":
            a, b = self.text(e[2]), self.text(e[3])
            return a == b if e[1] == ("Equal",) else a < b if e[1] == ("Less",) else a <= b
        if op == "ToStr":
            if e[1] == ("NONE",):
                return to_text(self.eval(self.PLAIN, e[2]))
            return to_text(self.put(Dest.of(e[1][1]), self.eval(e[1][1], e[2])))
        if op == "SOne":
            a, f = self.text(e[2]), e[1][0]
            return {"Upper": a.upper, "Lower": a.lower, "Trim": lambda: a.strip(WHITE), "TrimStart": lambda: a.lstrip(WHITE),
                    "TrimEnd": lambda: a.rstrip(WHITE), "Count": lambda: len(a)}[f]()
        if op == "SText":
            a, p, f = self.text(e[2]), self.text(e[3]), e[1][0]
            return {"IndexOf": lambda: a.find(p), "LastIndexOf": lambda: a.rfind(p), "Includes": lambda: p in a,
                    "StartsWith": lambda: a.startswith(p), "EndsWith": lambda: a.endswith(p)}[f]()
        if op == "SNum":
            a, i, f = self.text(e[2]), self.number(self.PLAIN, e[3]), e[1][0]
            if f == "At":
                j = len(a) + i if i < 0 else i
                if not 0 <= j < len(a):
                    raise Rejected("at() past the end")
                return a[j]
            if f == "SliceFrom":
                return a[clip(i, len(a)):]
            if i < 0:
                raise Rejected("repeat() below 0")
            return a * i
        if op == "Slice":
            a = self.text(e[1])
            x, y = clip(self.number(self.PLAIN, e[2]), len(a)), clip(self.number(self.PLAIN, e[3]), len(a))
            return a[x:y] if x < y else ""
        if op == "Pad":
            a, n, p = self.text(e[2]), self.number(self.PLAIN, e[3]), self.text(e[4])
            return filler(n, p, a) + a if e[1] == ("T",) else a + filler(n, p, a)
        if op == "Swap":
            a, p, t, f = self.text(e[2]), self.text(e[3]), self.text(e[4]), e[1][0]
            last = len(scan(p, a)) - 1
            return swap(p, t, a, {"Replace": lambda k: True, "ReplaceFirst": lambda k: k == 0, "ReplaceLast": lambda k: k == last}[f])
        if op == "SwapAt":
            a, n, p, t = self.text(e[1]), self.number(self.PLAIN, e[2]), self.text(e[3]), self.text(e[4])
            if n < 0:
                raise Rejected("replaceIndex below 0")
            return swap(p, t, a, lambda k: k == n)
        if op == "Clear":
            return self.zero(e[1])
        raise AssertionError(op)

    PLAIN = ("ty", ("Panic",), ("I64",))

    def zero(self, k):
        if k[0] == "Int":
            d = Dest.of(k[1])
            if not d.low <= 0 < d.high:
                raise Rejected("no 0 to clear to")
            return 0
        if k[0] == "Truth":
            return False
        if k[0] == "Array":
            return [self.zero(k[2]) for _ in range(k[1][1])]
        if k[0] == "Utf8":
            return ""
        return ("rec", [(f[1][1], self.zero(f[2])) for f in k[1]])

    def has(self, k, v):
        if k[0] == "Int":
            d = Dest.of(k[1])
            return d.undefined if v is UNDEFINED else type(v) is int and d.low <= v < d.high
        if k[0] == "Truth":
            return type(v) is bool
        if k[0] == "Utf8":
            return type(v) is str
        if k[0] == "Array":
            return type(v) is list and (k[1] == ("NONE",) or len(v) == k[1][1]) and all(self.has(k[2], x) for x in v)
        return type(v) is tuple and v[0] == "rec" and len(v[1]) == len(k[1]) and all(n == f[1][1] and self.has(f[2], x) for (n, x), f in zip(v[1], k[1]))

    def write(self, k, e):
        if k[0] == "Int":
            return self.put(Dest.of(k[1]), self.eval(k[1], e))
        v = self.eval(self.PLAIN, e)
        if not self.has(k, v):
            raise Rejected("a value of another type")
        return v

    # Places

    def locate(self, steps):
        return [("at", self.number(s[1], s[2])) if s[0] == "At" else ("dot", s[1][1]) for s in steps]

    def inside(self, v, path):
        for how, x in path:
            if how == "at":
                if type(v) is not list or not 0 <= x < len(v):
                    raise Rejected(f"index {x} is outside")
                v = v[x]
            else:
                v = dict(v[1])[x]
        return v

    def replace(self, v, path, new):
        if not path:
            return new
        (how, x), rest = path[0], path[1:]
        if how == "at":
            if type(v) is not list or not 0 <= x < len(v):
                raise Rejected(f"index {x} is outside")
            return v[:x] + [self.replace(v[x], rest, new)] + v[x + 1:]
        return ("rec", [(n, self.replace(y, rest, new) if n == x else y) for n, y in v[1]])

    def assign(self, n, v):
        if (n[0], n[1][1]) in self.fixed:
            raise Rejected("only lent to read")
        (self.vars if n[0] == "Local" else self.globals)[n[1][1]] = v

    # Statements. Each gives None to go on, or how it ended.

    def run(self, s):
        self.left -= 1
        if self.left < 0:
            raise TooLong
        op = s[0]
        if op == "block":
            for x in s[1]:
                out = self.run(x)
                if out is not None:
                    return out
            return None
        if op == "Skip":
            return None
        if op == "Assign":
            self.assign(("Local", s[1]), self.write(s[2], s[3]))
            return None
        if op == "Store":
            path = self.locate(s[2])
            v = self.write(s[3], s[4])
            self.assign(s[1], self.replace(self.lookup(s[1]), path, v))
            return None
        if op == "If":
            return self.run(s[2] if self.truth(self.PLAIN, s[1]) else s[3])
        if op == "Loop":
            name = None if s[1] == ("NONE",) else s[1][1][1]
            while self.truth(self.PLAIN, s[2]):
                out = self.run(s[4])
                if out is not None:
                    mine = out[0] in ("break", "continue") and out[1] in (None, name)
                    if not mine:
                        return out
                    if out[0] == "break":
                        return None
                if self.run(s[3]) is not None:
                    raise Rejected("a step that leaves")
            return None
        if op == "Each":
            name = None if s[1] == ("NONE",) else s[1][1][1]
            for c in self.text(s[4]):
                self.assign(("Local", s[2][1]), self.put(Dest.of(s[3]), ord(c)))
                out = self.run(s[5])
                if out is not None:
                    mine = out[0] in ("break", "continue") and out[1] in (None, name)
                    if not mine:
                        return out
                    if out[0] == "break":
                        return None
            return None
        if op in ("Break", "Continue"):
            return op.lower(), None if s[1] == ("NONE",) else s[1][1][1]
        if op == "Return":
            return "return", self.write(s[1], s[2])
        if op == "ReturnVoid":
            return "return", None
        return self.call(s)

    def call(self, s):
        _, dst, (_, name), args = s
        f = self.funcs[name]
        params, lent = f[1], []
        local, outer = {}, self.vars
        for (_, p, how, k), a in zip(params, args):
            if a[0] == "Value":
                if how == ("Edit",):
                    raise Rejected("a value for edit")
                local[p[1]] = self.write(k, a[1])
                continue
            root = (a[1][0], a[1][1][1])
            if how == ("Copy",) or how == ("Edit",) and root in self.fixed:
                raise Rejected("cannot be lent")
            path = self.locate(a[2])
            v = self.inside(self.lookup(a[1]), path)
            if not self.has(k, v):
                raise Rejected("lent as another type")
            local[p[1]] = v
            lent.append((p[1], how == ("Edit",), a[1], root, path))
        if len(params) != len(args):
            raise Rejected("another number of arguments")
        for i, x in enumerate(lent):
            for y in lent[i + 1:]:
                if x[3] == y[3] and (x[1] or y[1]):
                    raise Rejected("lent twice")
        if f[0] == "Host":
            if any(v is UNDEFINED for v in local.values()):
                raise Rejected("Undefined to a host")
            if any(how == ("Edit",) and k == ("Utf8",) for _, _, how, k in params):
                raise Rejected("a str lent to a host to edit")
            local = {x: list(v.encode()) if type(v) is str else v for x, v in local.items()}
            result = self.host(f[2], [local[p[1]] for _, p, _, _ in params])
            if f[3] != ("NONE",):
                result = self.put(Dest.of(("ty", ("Modulo",), f[3][1][1][2])), result)
                d = Dest.of(f[3][1][1])
                if d.undefined and result == d.low - 1:
                    result = UNDEFINED
        else:
            before, fixed = dict(self.globals), self.fixed
            for _, edit, _, root, _ in lent:
                if edit and root[0] == "Global":
                    del self.globals[root[1]]
            self.fixed = frozenset([("Local", p[1]) for _, p, how, _ in params if how == ("Read",)] + [r for _, e, _, r, _ in lent if not e and r[0] == "Global"] +
                                   [r for r in fixed if r[0] == "Global"])
            self.vars = local
            try:
                out = self.run(f[2])
            except RecursionError:
                raise TooLong from None
            if out is not None and out[0] != "return":
                raise Rejected("leaves a loop that is not there")
            result = out[1] if out else None
            after, self.vars, self.fixed = self.vars, outer, fixed
            for p, edit, n, root, path in lent:
                if edit:
                    where = self.vars if root[0] == "Local" else self.globals
                    where[root[1]] = self.replace(outer[root[1]] if root[0] == "Local" else before[root[1]], path, after[p])
        if dst == ("NONE",):
            return None
        _, x, k = dst[1]
        if result is None:
            raise Rejected("nothing was given back")
        if k[0] == "Int":
            result = self.put(Dest.of(k[1]), result)
        elif not self.has(k, result):
            raise Rejected("another type was given back")
        self.assign(("Local", x), result)
        return None


def run(text, host=None, steps=2_000_000):
    """Runs main. Gives its result, and what was printed."""
    decls, funcs = read(text)
    printed = []

    def default(cap, args):
        printed.extend(args[0])
        return 0
    m = Machine(decls, funcs, host or default, steps)
    m.call(("Call", ("SOME", ("pair", ("str", ""), ("Int", Machine.PLAIN))), ("str", "main"), []))
    return m.vars[""], bytes(printed)
