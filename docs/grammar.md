<h1><img src="logo/fahr-mark.svg" alt="" height="32"> The core's grammar</h1>

**Status: first version, 2026-12-02.** The shape of a program in Fahr's core. What a program means is for
[the definition in HOL4](design.md#order), which comes next. `python3 tests/check_grammar.py` reads the rules from this page and checks that
each example here and each program in [examples](../examples) has exactly one reading, and that each example marked as refused has none.

**The core is** [microFahr](https://github.com/PUtils/microFahr/blob/main/docs/reference/README.md), with what these decisions add:
[overflow modes](design.md#overflow-modes), [`over`](design.md#changing-a-mode-over),
[loops and contracts](design.md#loops-and-contracts), [recursion](design.md#recursion),
[names and returns](design.md#names-and-returns), [bit operations](design.md#bit-operations),
[implication](design.md#implication-and-equivalence), [conditional values and returns](design.md#conditional-values-and-returns),
[named loops](design.md#named-loops), `gc` and `ngc`, and the [syntax of generics](design.md#generics) and of
[threads](design.md#threads-and-async).

**Not in it yet:** `enum`, `match`, `switch`, errors, `str` and patterns, lists' and maps' literals, `for (T x in xs)`, methods, traits, `goto`,
modules, `async`, inline `lang` blocks, the number types microFahr does not have, `with`, a call's fallback, and the prover's `theorem`,
`spec` and `example`. Each is added to this page when it is.

## Reading the rules

| Written as | Means |
|---|---|
| `"if"` | These characters |
| `NAME`, in capitals | A token, from [the next section](#tokens) |
| `a \| b` | One or the other |
| `[ a ]` | `a`, or nothing |
| `{ a }` | `a` any number of times, or none |
| `( a )` | Grouping |

## Tokens

The longest token that fits is taken, so `a--b` starts with `a` and `--`, and `x |>> 1` is a rotate. Spaces, line ends, `// ...` to the line's
end and `/* ... */` separate tokens and mean nothing else.

| Token | What it is |
|---|---|
| `NAME` | A letter or `_`, then letters, digits and `_`. A `-` continues it if a letter or `_` comes right after, so `my-value` is one name and `x-1` is a subtraction. Not a keyword, and not a `TYPENAME` |
| `TYPENAME` | A name that is a type: a struct's, a protocol's, a type parameter's, a trait's, or one of `chan` and `thread`. One name means one thing, so a name is never both a type and a value |
| `INTTYPE` | `i8`, `i16`, `i32`, `i64`, `u8`, `u16`, `u32`, `u64` |
| `INT` | `12`, `0xFF`, `0b1000_0001`. `_` may stand between digits. A number cannot run into a name |
| `FLOAT` | Digits on both sides of a point, `1.5` |
| `CHAR` | One byte, `'a'`, or an escape: `\n \t \0 \\ \' \"` |
| `STRING` | Bytes in double quotes on one line, with the same escapes |

**`>>` in types.** Where a type's arguments end, `>>` closes two of them, so `chan<Pair<A, B>>` needs no space.

**Keywords:** `adr alloc and arena as assertive bool break clamp continue decreases edit else ensures exists f64 false for forall free gc global host if iff
implies in invariant is modulo ngc not or over panic protocol ptr read recursive requires ret return skip spawn struct true unbound
Undefined void wassertive while`, and the integer types. `free` is called like a function, and cannot be another name. `const` is not a keyword.

**Labels** are replaced before the grammar applies, as in microFahr: after `@WIDTH (320)`, at the start of a line, every later `WIDTH`
is `(320)`.

**`cbit`,** where [the config](design.md#the-project-config) turns it on, swaps `&` with `&&` and `|` with `||` in the rules below.

## A program

```ebnf
program = { item } ;
item = struct | global | host | protocol | function ;

struct = "struct" TYPENAME [ type-params ] "{" { type NAME ";" } "}" ;
global = "global" "{" { ( "gc" | "ngc" ) type NAME [ "=" expr ] ";" } "}" ;
host = "host" type NAME "(" [ params ] ")" "=" INT ";" ;

function = words type NAME [ type-params ] "(" ( [ params ] ")" | old-params ) { contract } block ;
old-params = NAME { "," NAME } ")" param ";" { param ";" } ;
words = word { word } ;
word = "recursive" | "unbound" | "gc" | "ngc" ;
params = param { "," param } ;
param = [ "read" | "edit" ] type NAME ;
contract = ( "requires" | "ensures" | "decreases" ) expr ;

type-params = "<" type-param { "," type-param } ">" ;
type-param = TYPENAME [ ":" TYPENAME { "+" TYPENAME } ] ;
```

**The words in front of a function** come in any order. Each is written at most once, with exactly one of `gc` and `ngc`.
`fahr.config` can [restrict the order](design.md#the-words-in-front-of-a-function). `unbound` is only for a recursive function.

```fahr
struct Pair<A, B> {
    A first;
    B second;
}

global {
    ngc modulo u64 seed = 5;
    ngc panic u8[8][16] board;
}

recursive ngc panic i64 fact(i64 in 0..21 n)
    decreases n
{
    ret if (n == 0) 1 else n * fact(n - 1);
}

ngc panic i64 half(panic i64 n)
    requires n >= 0
    ensures ret * 2 <= n
{
    return n / 2;
}

ngc unbound recursive void serve(panic i64 n) {
    serve(n);
}
```

**`old-params`** are K&R parameters: the names in the parentheses, and then each one's declaration.

```fahr
ngc panic i64 clampTo(value, limit)
    panic i64 value;
    panic i64 limit;
    requires limit >= 0
{
    ret if (value > limit) limit else value;
}

ngc f64 total<T : Shape + Named>(read T[] xs) {
    ret sum(xs);
}
```

```fahr-refused
ngc panic i64 noDeclarations(value, limit) {
    ret value;
}
```

```fahr-refused
void noMemoryWord() { }
```

```fahr-refused
gc ngc void bothMemoryWords() { }
```

```fahr-refused
global {
    panic i64 noMemoryWord;
}
```

## Types

```ebnf
type = base-type { "[" [ expr ] "]" } { "*" | "ptr" } ;
base-type = mode INTTYPE
          | [ mode ] INTTYPE "in" bound ".." bound
          | "f64" | "bool" | "void" | "arena"
          | "ptr" "<" type ">"
          | TYPENAME [ type-args ] ;
mode = "modulo" | "clamp" | "panic" | "assertive" | "wassertive" ;
bound = "-" bound | INT | CHAR | "(" expr ")" ;
type-args = "<" type { "," type } ">" ;

cast-type = [ mode ] INTTYPE | "f64" | TYPENAME ;
```

An integer type has its mode, unless it is a range. A range's ends are only numbers or in parentheses, so that `i8 in 0..100[64]` is a range and
then an array's length. An array's length is left out, `[]`, only in a `read` or `edit` parameter and behind a pointer.

A [pointer](design.md#memory) is `T *` or `ptr<T>`, and `T ptr` is `T *` in words. An address is `&p`, `adr p`, or `pointer_to(p)`, which is an
ordinary call. An `arena` is declared like any variable, given to `alloc` after the count, and emptied with `level.reset()`.

```fahr
struct Point {
    panic i64 x;
    ptr<Point> next;
}

global {
    ngc arena level;
    ngc Point origin;
}

ngc void pointers() {
    Point * a = &origin;
    ptr<Point> b = pointer_to(origin);
    ptr<ptr<Point>> c = pointer_to(b);
    ptr<Point[]> many = alloc<Point>(100, level) else { ret; };
    many[0].x = a.x + b.x + (*c).x;
    level.reset();
}
```

```fahr
ngc void types(read panic u8[] text, clamp i64 in 0..100 hp, i8 in -100..101[64] samples) {
    modulo u8[] * buffer = alloc<modulo u8>(1024) else { ret; };
    Pair<clamp i16, chan<Pair<f64, bool>>> p;
    thread<panic i64> t;
    free(buffer);
}

struct Pair<A, B> {
    A first;
    B second;
}
```

```fahr-refused
ngc void noMode() {
    i64 x = 1;
}
```

```fahr-refused
ngc i64 noModeOnReturn() {
    ret 1;
}
```

## Statements

```ebnf
block = "{" { statement } "}" ;
statement = block
          | if
          | [ NAME ":" ] loop
          | return
          | ( "break" | "continue" ) [ NAME ] ";"
          | "over" "(" target "," mode ")" ";"
          | declaration ";"
          | simple ";" ;

if = "if" "(" expr ")" block [ "else" ( if | block ) ] ;

loop = [ "unbound" ] ( while | for ) ;
while = "while" "(" expr ")" { clause } block ;
for = "for" "(" [ declaration | simple ] ";" [ expr ] ";" [ simple ] ")" { clause } block ;
clause = ( "invariant" | "decreases" ) expr ;

return = return-word [ expr ] ";"
       | return-word return-if "else" expr ";"
       | "unbound" return-word return-if ";" ;
return-if = "if" "(" expr ")" expr { "else" "if" "(" expr ")" expr } ;
return-word = "ret" | "return" ;

declaration = type NAME [ "=" expr [ handler ] ] ;
simple = target "=" expr [ handler ]
       | target ( "++" | "--" )
       | ( "++" | "--" ) target
       | call ;
handler = "else" block | "skip" ;

target = { "*" | "ptr" } place ;
place = ( NAME | "(" expr ")" ) { suffix } ;
call = [ path "." ] NAME call-args | "free" "(" expr ")" ;
path = NAME [ call-args ] { suffix } ;
```

A statement's value is used: only a call can stand on its own. `++` and `--` are statements, not part of an expression. A block's braces are always
written, as in microFahr, so an `else` belongs to one `if`.

```fahr
ngc void statements(edit clamp i16[8] xs, panic i64 n) {
    outer: for (panic i64 i = 0; i < n; i++) {
        for (panic i64 j = 0; j < n; ++j) {
            if (j == 3) { continue outer; } else if (j == 5) { break outer; }
        }
    }
    over(xs, modulo);
    xs[0] = xs[0] * 2;
    xs[1]#3 = true;
    while (n > 0)
        invariant n >= 0 ==> n < 100
        decreases n
    {
        n--;
    }
    unbound for (;;) { frame(); }
}

ngc panic i64 sign(panic i64 n) {
    unbound ret if (n is Undefined) 0;
    ret if (n > 0) 1 else if (n < 0) -1 else 0;
}
```

```fahr-refused
ngc void unusedValue(panic i64 a) {
    a + 1;
}
```

```fahr-refused
ngc panic i64 noElse(panic i64 a) {
    ret if (a > 0) 1;
}
```

```fahr-refused
ngc void wrongPlace() {
    while (true) unbound { }
}
```

## Expressions

Loosest first. Each rule holds the next, tighter one.

```ebnf
expr = ( "forall" | "exists" ) "(" NAME "in" bit-or ".." bit-or ")" expr
     | equivalence [ "?" expr ":" expr ] ;
equivalence = implication [ ( "iff" | "<==>" ) implication ] ;
implication = or [ ( "implies" | "==>" ) implication ] ;
or = and { ( "or" | "|" ) and } ;
and = not { ( "and" | "&" ) not } ;
not = "not" not | comparison ;
comparison = bit-or [ compare bit-or | "is" "Undefined" | "in" bit-or ".." bit-or ] ;
compare = "==" | "!=" | "<" | "<=" | ">" | ">=" ;
bit-or = bit-xor { "||" bit-xor } ;
bit-xor = bit-and { "^" bit-and } ;
bit-and = shift { "&&" shift } ;
shift = sum { ( "<<" | ">>" | "<<|" | "|>>" ) sum } ;
sum = product { ( "+" | "-" ) product } ;
product = cast { ( "*" | "/" | "%" ) cast } ;
cast = unary { "as" cast-type } ;
unary = ( "-" | "!" | "~" | "*" | "ptr" | "&" | "adr" ) unary
      | "(" ( [ mode ] INTTYPE | "f64" ) ")" unary
      | postfix ;
postfix = primary { suffix } ;
primary = INT | FLOAT | CHAR | STRING | "true" | "false" | "Undefined"
        | NAME [ call-args ]
        | "alloc" "<" type ">" "(" expr [ "," NAME ] ")"
        | "spawn" NAME call-args
        | "(" expr ")"
        | return-word ;

suffix = "[" expr "]"
       | "." NAME [ call-args ]
       | ( "#" | "##" ) bit-index ;
bit-index = INT | NAME | "(" expr ")" ;
call-args = [ type-args ] "(" [ expr { "," expr } ] ")" ;
```

- **`!` binds tightly and `not` loosely:** `!a == b` is `(!a) == b`, and `not a == b` is `not (a == b)`.
- **Comparisons do not chain,** as in microFahr: `a < b < c` is refused, and is written `a < b and b < c`.
- **`as` binds tighter than arithmetic:** `a as clamp u16 + b` casts only `a`.
- **`ret` as a value** is the function's result, and only in `ensures`.
- **`f<T>(x)` is never a comparison,** since `T` is a type's name and cannot be compared.
- **`forall` and `exists`** reach as far right as they can, and are only in [contracts](design.md#loops-and-contracts). After an operator they are in
  parentheses. `old(x)` is written as a call.
- **A bit index** is a number, a name, or in parentheses, so `x#i + 1` is `(x#i) + 1`.

```fahr
ngc bool expressions(modulo u8 x, modulo u8 y, bool a, bool b, panic i64 i) {
    modulo u8 r = x <<| 1 && 0b0000_1111 || y >> 2 ^ ~x;
    bool c = !a == b and not x as clamp i16 + 1 * 2 == 3;
    bool d = a implies b | c ==> x#3 & y##(i + 1);
    bool e = a <==> b;
    modulo u8 big = x > y ? x : x == y ? 0 : (modulo u8)i;
    ret i in 0..8 and (d iff e) and big != max<modulo u8>(x, y);
}

ngc T max<T>(T a, T b) {
    ret if (a > b) a else b;
}
```

```fahr
ngc void clear(edit panic i64[] xs, panic i64 n)
    requires 0 <= n and n <= xs.len
    ensures forall (i in 0..n) xs[i] == 0
    ensures n == 0 or (exists (i in 0..n) xs[i] == 0)
    ensures forall (i in n..xs.len) forall (j in i..i + 1) xs[j] == old(xs[j])
{
    for (panic i64 i = 0; i < n; i++) { xs[i] = 0; }
}
```

```fahr-refused
ngc bool chained(panic i64 a, panic i64 b, panic i64 c) {
    ret a < b < c;
}
```

```fahr-refused
ngc void increment(panic i64 a) {
    panic i64 b = a++;
}
```

## Threads

```ebnf
protocol = "protocol" TYPENAME "{" { step } "}" ;
step = ( "send" | "recv" ) type ";" | "repeat" ";" ;
```

Only `spawn` and `protocol` need rules of their own. `channel(16)`, `c.send(42)`, `c.recv()`, `c.other()` and `join(w)` are ordinary calls, and `chan<T>` and
`thread<T>` are ordinary types with arguments. `send`, `recv` and `repeat` are
words only inside a protocol. `join` gives a `result`, which is
read with `match`, not in the core yet.

```fahr
protocol Job {
    send panic i64;
    recv panic i64;
    repeat;
}

ngc panic i64 worker(chan<Job> jobs) {
    panic i64 n = jobs.recv() else { ret 1; };
    jobs.send(n * 2);
    ret 0;
}

ngc void start() {
    chan<Job> c = channel(16);
    thread<panic i64> w = spawn worker(c.other());
    c.send(42);
}
```

## Settled by writing this down

**Decided 2026-12-02.** A grammar has to answer these, and [the design](design.md) had not.

| Question | Decided | Why |
|---|---|---|
| **Where `implies` and `iff` sit** | Looser than `or`. `implies` groups to the right, `iff` does not chain | As in logic, and as the prover does |
| **Where `?:` sits,** and whether it chains | Loosest of all, and chains to the right | As in C |
| **Whether comparisons chain** | No | As in microFahr |
| **Where `as`, `is` and `in` sit** | `as` just under unary operators, `is` and `in` with the comparisons | As in microFahr |
| **How `\|>>` is told apart from `\|` and `>>`** | The longest token is taken | No expression starts with `>>`, so nothing is lost |
| **A loop's name and `unbound`** | The name first: `outer: unbound while (...)` | The name is for the whole loop |
| **Braces** | Always written, around a single statement too | As in microFahr |
| **Binary literals and `_`** | `0b1000_0001` | The design's examples use them |
| **Where a global says where it lives** | `gc` or `ngc` in front of its type | As in [fahr-memory.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/fahr-memory.md#globals) |
