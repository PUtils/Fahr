<h1><img src="logo/fahr-mark.svg" alt="" height="32"> Fahr's grammar</h1>

**Status: 2026-12-03.** The shape of a program, of an `.ifahr` file and of `fahr.config`. What a program means is for [the design](design.md), and for
[the definition in HOL4](../hol/README.md), which covers the core so far. `python3 tests/check_grammar.py` reads the rules from this page and checks that
each example here and each program in [examples](../examples) has exactly one reading, and that each example marked as refused has none.

A rule says only how something is written. Which types fit, whether a name exists and whether a loop ends are for the compiler.

**Not in it:** the text inside `lang` and `parse` blocks, which each have a form of their own.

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

The longest token that fits is taken, so `a--b` starts with `a` and `--`, `x |>> 1` is a rotate, and `0..3` has `..` in it, not a float. Spaces, line
ends, `// ...` to the line's end and `/* ... */` separate tokens and mean nothing else.

| Token | What it is |
|---|---|
| `NAME` | A letter or `_`, then letters, digits and `_`. A `-` continues it if a letter or `_` comes right after, so `my-value` is one name and `x-1` is a subtraction. Not a keyword, and not a `TYPENAME` |
| `TYPENAME` | A name that is a type: a struct's, an enum's, a protocol's, a type parameter's, a trait's, or one of `list`, `map`, `option`, `result`, `chan`, `thread` and `future`. One name means one thing, so a name is never both a type and a value. Only `file`, `request` and `response` are types where a type can stand, and names elsewhere |
| `INTTYPE` | `i4`, `i8`, `i16`, `i32`, `i64`, `i128`, `i256`, and the same with `u` |
| `FLOATTYPE` | `f8p`, `f8r`, `f16`, `f32`, `f64`, `f128`, `f256` |
| `BIGTYPE` | `infi`, `inff`, and `inff` with its digits, as `inff20` |
| `INT` | `12`, `0xFF`, `0b1000_0001`. `_` may stand between digits. A number cannot run into a name |
| `FLOAT` | Digits on both sides of a point, `1.5` |
| `TBITS` | [Three-valued bits](design.md#three-valued-bits-tbool) after `0t`: `1`, `0`, and `-` for unknown, the leftmost the highest position, `0t10-01`. `_` may stand between digits. It cannot run into a name |
| `CHAR` | One character, `'a'`, or an escape: `\n \t \0 \\ \' \" \u{1F600}` |
| `STRING` | Characters in double quotes on one line, with the same escapes |
| `CSTRING` | The same with `c` in front, `c"hello"` |
| `TEMPLATE` | Characters in backticks, with values in `${ }` |
| `TRY` | A `?` with one of these after it: `;` `)` `,` `]` `.`, or an operator that cannot start a value. Any other `?` is that of `? :` |
| `RAW` | Text in braces, up to the one that closes it, after `lang` and `parse` |

**`>>` in types.** Where a type's arguments end, `>>` closes two of them, so `chan<Pair<A, B>>` needs no space.

**Keywords:** `adr alloc and any arena as assert assertive async await bool break case catch clamp continue crypt decreases default edit else ensures enum
exists fallthrough false fn for forall free gc global goto host if iff impl implies import in invariant is lang lazy match modulo ngc not or over
panic parse protocol ptr read recursive requires ret return reverse secret self skip spawn str strict struct switch tbool throw throws trait true try unbound Undefined
void wassertive while with`, and the number types. `free` is called like a function, and cannot be another name. `const` is not a keyword.

**Words in one place.** These have a meaning only where a rule names them, and are ordinary names elsewhere: `bits by csv err example fahrgpu have hot index
json many most nano nondet ordered pattern recv repeat send slow spec theorem wait write xml`. So are the words of `fahr.config` that are not keywords above.

**Labels** are replaced before the grammar applies, as in microFahr: after `@WIDTH (320)`, at the start of a line, every later `WIDTH`
is `(320)`. A label from another module is brought in as `@WIDTH`, and used as `WIDTH` or `geometry.WIDTH`.

**`cbit`,** where [the config](design.md#the-project-config) turns it on, swaps `&` with `&&` and `|` with `||` in the rules below.

## A program

```ebnf
program = { import } { item } ;
import = "import" module [ "as" NAME | "{" imported { "," imported } "}" ] ";" ;
module = NAME { "." NAME } ;
imported = NAME | TYPENAME | "@" NAME ;

item = struct | enum | trait | impl | global | host | protocol | function | spec | theorem | example | pattern | kernels ;

struct = [ "lazy" | "ordered" ] "struct" TYPENAME [ type-params ] "{" { type NAME ";" } "}" ;
global = "global" "{" { ( "gc" | "ngc" ) type NAME [ "=" expr ] ";" } "}" ;
host = "host" type NAME "(" [ params ] ")" "=" ( INT | STRING ) ";" ;

enum = "enum" TYPENAME [ type-params ] [ ":" INTTYPE ] "{" case { "," case } [ "," ] "}" ;
case = NAME [ "(" type [ NAME ] { "," type [ NAME ] } ")" | "=" [ "-" ] INT ] ;

trait = "trait" TYPENAME [ type-params ] "{" { header ";" } "}" ;
impl = "impl" named-type [ "for" type ] "{" { function } "}" ;

header = words type NAME [ type-params ] "(" [ params ] ")" { contract } ;
function = header block
         | words type NAME [ type-params ] "(" old-params { contract } block ;
old-params = NAME { "," NAME } ")" param ";" { param ";" } ;
words = word { word } ;
word = "recursive" | "unbound" | "gc" | "ngc" | "hot" | "nondet"
     | [ "wait" | "err" ] "async"
     | "throws" "(" thrown { "," thrown } ")" ;
thrown = type | "Undefined" ;
params = param { "," param } ;
param = [ "many" ] [ "read" | "edit" ] type NAME
      | [ "read" | "edit" ] "self" ;
contract = ( "requires" | "ensures" | "decreases" ) expr ;

type-params = "<" type-param { "," type-param } ">" ;
type-param = TYPENAME [ ":" TYPENAME { "+" TYPENAME } ] ;
```

**The words in front of a function** come in any order. Each is written at most once, with exactly one of `gc` and `ngc`.
`fahr.config` can [restrict the order](design.md#the-words-in-front-of-a-function). `unbound` is only for a recursive function. `self` is only in an `impl` and a
`trait`. An `async` function that can throw says `wait` or `err` in front of `async`.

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

```fahr
import geometry;
import geometry.solid { Cube, volume, @MAX_SIDES };
import net.http as http;

enum Shape {
    circle(f64 r),
    rect(f64 w, f64 h),
    empty,
}

enum Http : u16 { ok = 200, not_found = 404 }

enum Maybe<T> { one(T), none }

lazy struct Node { modulo u8 a; panic i64 b; }
ordered struct Header { modulo u8 kind; modulo u32 size; }

trait Area {
    ngc f64 area(read self);
}

impl Node {
    ngc panic i64 sum(read self) { ret self.b; }
}

impl Area for Shape {
    ngc f64 area(read self) { ret 0.0; }
}

host void print(read panic u8[] text) = 1;
host result<panic i64, str> query(read str sql, edit panic u8[] out) = "acme.db.query";

hot gc wait async throws(str, Http) nondet void serve(many read Shape shapes, many any rest) { }
```

```fahr-refused
enum NoCases { }
```

```fahr-refused
import geometry.*;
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
type = [ ( "strict" | "lazy" ) "secret" ] base-type { "[" [ expr | ".." expr ] "]" } { "*" | "ptr" | "fn" "(" [ type { "," type } ] ")" } ;
base-type = mode INTTYPE
          | [ mode ] INTTYPE "in" bound ".." bound
          | [ mode ] FLOATTYPE | BIGTYPE
          | "bool" | "tbool" | "void" | "str" | "any" | "arena"
          | "ptr" "<" type ">"
          | "index" "<" NAME { "." NAME } ">"
          | named-type ;
named-type = [ NAME "." ] TYPENAME [ type-args ] ;
mode = "modulo" | "clamp" | "panic" | "assertive" | "wassertive" ;
bound = "-" bound | INT | CHAR | "(" expr ")" ;
type-args = "<" type { "," type } ">" ;

cast-type = [ mode ] INTTYPE | [ mode ] FLOATTYPE | BIGTYPE | TYPENAME
          | "bits" ( [ mode ] INTTYPE | FLOATTYPE | TYPENAME ) { "[" expr "]" } ;
```

An integer type has its mode, unless it is a range. Of the float types, only `f8p` can have one. A range's ends are only numbers or in parentheses, so that `i8 in 0..100[64]` is a range and
then an array's length. An array's length is left out, `[]`, only in a `read` or `edit` parameter and behind a pointer.

A [secret](design.md#encrypted-regions-crypt-and-secret) type is `strict secret` or `lazy secret`, with the word before `secret`; a bare `secret` is a compile error, as a type
without an overflow mode is. Which of the two decides what the type keeps secret: a strict secret hides the whole value, its shape included, and a lazy one
hides only the elements and fields. For a number or a `bool` the two are the same. A strict secret whose length is not in the type gives the length a public
maximum, `[..N]`, and the storage is padded to it.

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
    tbool[6] bits = 0t10-0_01;
    free(buffer);
}

struct Pair<A, B> {
    A first;
    B second;
}
```

```fahr
ngc void moreTypes(panic i64 fn(panic i64, str) f, geometry.Shape s, read index<nodes> at) {
    modulo u256 big = 340282366920938463463374607431768211456;
    clamp f8p small = 1.5;
    inff20 third = 0.5;
    infi n = 5;
    list<map<str, option<clamp i16>>> deep = [];
    i4 in -8..8[10] packed = 0;
    file log = open("log.txt", append, create)?;
    modulo u64 b = 1.5 as bits u64;
    modulo u8[8] bytes = b as bits u8[8];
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
          | NAME ":"
          | if
          | loop
          | return
          | match
          | switch
          | try
          | parse
          | nano
          | crypt
          | reverse
          | pattern
          | "break" [ NAME | "switch" ] ";"
          | "continue" [ NAME ] ";"
          | "fallthrough" ";"
          | [ "unbound" ] "goto" NAME [ "decreases" expr ] ";"
          | "throw" expr ";"
          | "assert" expr ";"
          | "over" "(" target "," mode ")" ";"
          | declaration ";"
          | simple ";" ;

if = "if" "(" expr ")" block [ "else" ( if | block ) ] ;

loop = [ "slow" [ "unbound" ] | "unbound" [ "slow" ] ] ( while | for | for-each ) ;
while = "while" "(" expr ")" { clause } block ;
for = "for" "(" [ declaration | simple ] ";" [ expr ] ";" [ simple ] ")" { clause } block ;
for-each = "for" "(" [ "edit" ] type NAME [ "," type NAME ] "in" expr ")" { clause } block ;
clause = ( "invariant" | "decreases" ) expr ;

return = return-word [ expr ] ";"
       | return-word return-if "else" expr ";"
       | "unbound" return-word return-if ";" ;
return-if = "if" "(" expr ")" expr { "else" "if" "(" expr ")" expr } ;
return-word = "ret" | "return" ;

try = "try" block catch { catch } ;
catch = "catch" "(" ( type NAME | "Undefined" ) ")" block ;

crypt = "crypt" NAME block ;
reverse = "reverse" "(" expr ")" block ;

declaration = type NAME [ "=" expr [ "most" INT ] [ handler ] ] ;
simple = target "=" expr [ handler ]
       | target ( "++" | "--" )
       | ( "++" | "--" ) target
       | call [ TRY ]
       | "await" unary
       | spawn ;
handler = "else" block | "skip" ;

target = { "*" | "ptr" } place ;
place = ( NAME | "self" | "(" expr ")" ) { suffix } ;
call = [ path "." ] NAME call-args
     | path "[" expr "]" call-args
     | "free" "(" expr ")" ;
path = ( NAME [ call-args ] | "self" ) { suffix } ;
```

`most INT` after a declaration's value is a `str`'s own bound in bytes: see [most](reference/most.md). A statement's value is used: only a call can stand on its own. `++` and `--` are statements, not part of an expression. A block's braces are always
written, as in microFahr, so an `else` belongs to one `if`. A name in front of a loop, `outer:`, is the loop's.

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

A `crypt` block names a region whose secret data runs encrypted, and `strict secret` or `lazy secret` marks a type whose values are secret
(see [the design](design.md) and nanoFahr's homomorphic-execution design):

```fahr
ngc panic i64 protect(strict secret panic u64 key, panic u64 in 0..16 idx) {
    strict secret panic u64 acc = 0;
    crypt guard {
        strict secret panic u64 t = key;
        acc = t;
    }
    ret 0;
}
```

**`reverse(key) { }`** ships the code inside it encrypted, and the VM decrypts one instruction at a time as it runs it, then clears it. It is for
hiding code from being read off the disk, not for hiding data: that is `crypt`. What is in the parentheses is where the key comes from at run time,
not the key: a key of 64 hex digits in quotes, `env("NAME")`, `file("path")`, `prompt()`, `server("address")`, `from(value)` or `token("name")`. A number is refused. A wrong or
missing key throws `Undefined`. The code may be anything, with the same meaning as outside, and a `reverse` may nest inside another with its own key.
The whole design is in [reverse(){}](reverse.md).

```fahr
ngc throws(Undefined) void level_two() {
    reverse(file("keys/level2.key")) {
        run_level();
    }
}

ngc void run_level() { }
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

```fahr
ngc throws(str, IoError) void more(read list<Point> ps, edit map<str, panic i64> ages) {
    for (Point p in ps) { use(p); }
    for (edit Point p in ps) { p.x = 0; }
    for (str name, panic i64 age in ages) { show(name, age); }
    slow unbound for (;;) { break; }
    again: step();
    unbound goto again;
    goto again decreases n;
    try {
        load("a.txt")?;
        f.write("started\n")?;
    } catch (str e) {
        print(e);
    } catch (IoError e) {
        throw e;
    }
    assert ps.len > 0;
    callbacks[2](5);
    panic i64 n = toInt(text){-1};
    panic i64 m = find(id){err "no such item"}?;
    panic i64 k = risky(){panic i64 -1} + toInt(a)? + 1;
}

struct Point { panic i64 x; }
struct IoError { panic i64 code; }
```

```fahr-refused
ngc void tryAlone() {
    try { load(); }
}
```

```fahr-refused
ngc void twoNames(read list<panic i64> xs) {
    for (panic i64 x in xs; x < 3; x++) { }
}
```

### Match and switch

```ebnf
match = "match" "(" expr ")" "{" { arm-head "=>" block } "}" ;
match-value = "match" "(" expr ")" "{" arm-head "=>" expr { "," arm-head "=>" expr } [ "," ] "}" ;
arm-head = "else" | arm [ "if" "(" expr ")" ] ;
arm = [ TYPENAME "." ] NAME [ NAME | "(" arm ")" ]
    | type NAME ;

switch = "switch" "(" expr ")" "{" { switch-case } [ "default" case-body | "else" ( block | case-body ) ] "}" ;
switch-case = "case" case-values case-body ;
case-body = ":" block | "=>" ( block | simple ";" ) ;
switch-value = "switch" "(" expr ")" "{" value-case { "," value-case } [ "," ] "}" ;
value-case = ( "case" case-values | otherwise ) "=>" expr ;
case-values = case-value { "," case-value } ;
case-value = bit-or [ ".." bit-or ] ;
otherwise = "default" | "else" ;
```

A match or a switch is a statement if its arms are blocks, and a value if they are expressions. `else { }` with no `:` also stands for `default: { }`. An `else` arm in a
match is only for a match on a type.

```fahr
enum Shape { circle(f64 r), rect(f64 w, f64 h), empty }

ngc f64 area(read Shape s, panic i64 op, many any xs) {
    match (s) {
        circle c if (c.r > 10.0) => { big(); }
        circle c => { small(); }
        Shape.rect q => { }
        empty => { }
    }
    match (find(id)) {
        some(circle c) => { draw(c.r); }
        none => { missing(); }
    }
    match (xs[0]) {
        panic i64 v => { use(v); }
        str t => { print(t); }
        else => { }
    }
    switch (op) {
        case 0: { prepare(); fallthrough; }
        case 1, 2, 10..19: { run(); break switch; }
        case 'a' => run();
        default: { other(); }
    }
    switch (op) { case -1: { shared: run(); } else { other(); } }
    str name = switch (op) { case 200 => "ok", case 404, 405 => "not found", else => "other" };
    ret match (s) {
        circle c => 3.14 * c.r * c.r,
        rect q => q.w * q.h,
        empty => 0.0,
    };
}
```

```fahr-refused
ngc void mixedArms(panic i64 s) {
    panic i64 x = match (s) { one a => { f(); }, two b => 2 };
}
```

```fahr-refused
ngc void twoDefaults(panic i64 s) {
    switch (s) { default: { } else { } }
}
```

### Text and inline code

```ebnf
pattern = "pattern" NAME "=" pieces ";" ;
pieces = piece { "+" piece } ;
piece = ( STRING | ( NAME | "any" ) [ "(" piece-arg ")" ] ) [ NAME ] ;
piece-arg = INT [ ".." [ INT ] ] | pieces { "or" pieces } ;

parse = ( "lazy" | "strict" ) "parse" [ "json" | "xml" | "csv" ] "(" expr ")" RAW [ TRY | handler ] ";" ;
nano = "lang" "nano" [ "(" ( "read" | "write" ) NAME { "," ( "read" | "write" ) NAME } ")" ] RAW ;
kernels = "lang" "fahrgpu" RAW ;
```

A name after a piece of a pattern captures it. Inside a `parse` block's text, `${panic i64 age}` captures a value, and `repeat(n, sep) { }` repeats a part.

```fahr
pattern num = digits(1..3);
pattern ip = num + "." + num;
pattern date = digits(4) y + "-" + digits(2) m;
pattern email = some(letter or digit or "._-") + "@" + some(letter or ".") + maybe(spaces) + any;

lang fahrgpu {
    kernel blur { loop 64 { add r1, r2 } }
}

ngc void text(read str body) {
    lazy parse json (body) {
        { "name": ${str name}, "age": ${panic i64 age} }
    }?;
    strict parse (body) { ${panic i64 x} and ${panic i64 y} } else { ret; };
    lang nano (read a, write b) {
        add r1, r2, r3
    }
}
```

```fahr-refused
ngc void noKind(read str body) {
    parse (body) { ${panic i64 x} }?;
}
```

## Expressions

Loosest first. Each rule holds the next, tighter one.

```ebnf
expr = "(" [ params ] ")" "=>" ( expr | block )
     | ( "forall" | "exists" ) "(" NAME "in" bit-or ".." bit-or ")" expr
     | choice [ "with" ( "#" | "##" ) bit-index "=" expr ] ;
choice = equivalence [ "?" expr ":" choice ] ;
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
unary = ( "-" | "!" | "~" | "*" | "ptr" | "&" | "adr" | "await" ) unary
      | "(" ( [ mode ] INTTYPE | [ mode ] FLOATTYPE | BIGTYPE ) ")" unary
      | postfix ;
postfix = primary { suffix } ;
primary = INT | FLOAT | TBITS | CHAR | STRING | CSTRING | TEMPLATE | "true" | "false" | "Undefined" | "self"
        | NAME [ call-args ]
        | [ NAME "." ] TYPENAME "." NAME [ call-args ]
        | "alloc" "<" type ">" "(" expr [ "," NAME ] ")"
        | spawn
        | "[" [ expr { "," expr } [ "," ] ] "]"
        | "{" expr ":" expr { "," expr ":" expr } [ "," ] "}"
        | named-type "{" [ NAME ":" expr { "," NAME ":" expr } [ "," ] ] "}"
        | match-value | switch-value
        | "(" expr ")"
        | return-word ;

suffix = "[" expr "]" [ call-args ]
       | "." NAME [ call-args ]
       | ( "#" | "##" ) bit-index
       | TRY ;
spawn = "spawn" ( NAME call-args | "(" ")" "=>" block ) ;
bit-index = INT | NAME | "(" expr ")" ;
call-args = [ type-args ] "(" [ arg { "," arg } ] ")" [ fallback ] ;
arg = [ NAME ":" ] expr [ "..." ] | "read" ;
fallback = "{" [ cast-type | "str" | "bool" ] expr "}"
         | "{" "err" ( STRING | TEMPLATE | NAME { suffix } ) "}" ;
```

- **`!` binds tightly and `not` loosely:** `!a == b` is `(!a) == b`, and `not a == b` is `not (a == b)`.
- **Comparisons do not chain,** as in microFahr: `a < b < c` is refused, and is written `a < b and b < c`.
- **`as` binds tighter than arithmetic:** `a as clamp u16 + b` casts only `a`.
- **`ret` as a value** is the function's result, and only in `ensures`.
- **`f<T>(x)` is never a comparison,** since `T` is a type's name and cannot be compared.
- **`forall` and `exists`** reach as far right as they can, and are only in [contracts](design.md#loops-and-contracts). After an operator they are in
  parentheses. `old(x)` is written as a call.
- **A closure's body** reaches as far right as it can, and so does the value after `with`. `spawn` takes a closure with a block.
- **A fallback that is an error** is text or a name, `find(id){err "none"}`, since `{err -1}` would be a subtraction.
- **An empty map** is written `= 0`, as anything cleared is. `[]` is an empty list or array.
- **A struct literal** names its type and each field, `Point { x: 1, y: 2 }`. In a fallback, a type's name right after the `{` is the type of
  the fallback's value, so a struct literal there is in parentheses: `f(){(Point { x: 0, y: 0 })}`.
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

```fahr
ngc void values(panic i64 n, panic i64[] numbers) {
    panic i64 fn(panic i64) add = (panic i64 x) => x + n;
    panic i64 fn() one = () => { ret 1; };
    spawn () => { work(n); };
    thread<void> w = spawn () => { work(n); };
    modulo u8 y = x with #3 = a | b;
    modulo u8 z = a ? x : y with ##(n + 1) = false;
    list<panic i64> xs = [3, 1, 2];
    map<str, panic i64> m = { "a": 1, "b": 2 };
    str t = `${name} is ${age} years old` + "\u{1F600}";
    sort(xs, by: age, desc, stable);
    panic i64 s = sum(numbers...) + total();
    str[] r = await all(x, y);
    panic i64 c = -toInt(a)? + 1;
    panic i64 d = toInt(a)? == 3 ? -1 : 2;
    Shape q = Shape.circle(2.0);
    panic i64 e = round(2.5, banker);
    str u = s.replaceIndex[2]("a", "b");
    file f = open("a", read)?;
    Point p = Point { y: 2, x: 1 };
    Pair<panic i64, str> w = Pair<panic i64, str> { a: 1, b: "x", };
}

enum Shape { circle(f64 r) }
struct Point { panic i64 x; panic i64 y; }
struct Pair<A, B> { A a; B b; }
```

Lines that could be mistaken for something else, each with one reading:

```fahr
ngc void careful() {
    x = (toInt(t)?) - 1;                            // without the parentheses, the ? starts a ? :
    x = a ? b : c with #3 = true;                   // with applies to the whole choice
    x = a with #1 = b with #2 = c;                  // the second with is in the first one's value
    g = (panic i64 x) => { a: f(); };               // a block with a label
    g = () => { "a": 1 };                           // a map
    g = (panic i64 x) => (panic i64 y) => x + y;
    f(a ? b : c, by: d);
    if (f()) { g(); }                               // a block, not a fallback
    if (f(){1}) { g(); }
    x = a as bits u8[4];
    y = await f()? + 1;
    a: b: f();
    match (x) { str s => { } some(str t) => { } }
    ret {a: {b: c}};
    p = f(){(Point { x: 0 })};                      // a struct literal in a fallback is in parentheses
    p = f(){Point {x: 0}};                          // a map given as a Point
}

struct Point { panic i64 x; }
```

```fahr-refused
ngc void minusAfterTry() { x = toInt(t)? - 1; }
```

```fahr-refused
ngc void callAClosure() { g = ((panic i64 x) => x)(2); }
```

```fahr-refused
ngc void quantifierAfterOr() { x = p or forall (i in 0..n) q; }
```

```fahr-refused
ngc void emptyMap() {
    map<str, str> m = {};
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
`thread<T>` are ordinary types with arguments.

```fahr
protocol Job {
    send panic i64;
    recv panic i64;
    repeat;
}

ngc panic i64 worker(chan<Job> jobs) {
    panic i64 n = jobs.recv();
    jobs.send(n * 2);
    ret 0;
}

ngc void start() {
    chan<Job> c = channel(16);
    thread<panic i64> w = spawn worker(c.other());
    c.send(42);
}
```

## Proofs

```ebnf
spec = "spec" type NAME [ type-params ] "(" [ params ] ")" { contract } block ;
theorem = "theorem" NAME [ type-params ] "(" [ params ] ")" { contract } "{" { have } "}" ;
have = "have" expr "by" reason { "," [ "with" ] reason } ";" ;
reason = NAME [ "(" NAME { "," NAME } ")" ] ;
example = "example" "{" { statement } "}" ;
```

```fahr
recursive ngc panic i64 unrelated(panic i64 n) decreases n { ret n; }

spec panic i64 tri(panic i64 n)
    requires n >= 0
    decreases n
{
    ret if (n == 0) 0 else n + tri(n - 1);
}

theorem triUp(panic i64 n)
    requires n >= 0
    ensures tri(n) >= n
{
    have tri(0) == 0 by tri;
    have tri(n) >= n by simplify(tri, add_zero), with n;
}

example {
    assert tri(3) == 6;
}
```

```fahr-refused
theorem noReason(panic i64 n) ensures n == n {
    have n == n;
}
```

## An `.ifahr` file

What a module makes public. A function is written with no body.

```ebnf
interface = { import } { struct | enum | trait | host | protocol | spec | pattern | header ";" } ;
```

```ifahr
// geometry.ifahr
@MAX_SIDES (64)
enum Shape { circle(f64 r), empty }
ngc f64 area(read Shape s) ensures ret >= 0.0;
host void print(read panic u8[] text) = 1;
```

## `fahr.config`

Statements in any order, and [each option once](design.md#the-project-config). Files are named in quotes, relative to the config. In `order`, `gc` stands for `gc` or
`ngc`.

```ebnf
config = { option } ;
option = "cbit" ( scope | "exclude" files )
       | "recursion" ( "disable" ";" | "enable" ( "all" ( "all" | "function" ) ";" | "file" ( "all" | "function" ) list ) )
       | "order" word-order { word-order } scope
       | "express" ( "each" ";" | "end" scope )
       | "default" ( "channel" "(" INT ")" | "array" "[" [ "-" ] INT "]" | "infi" "(" INT ")" | "round" "(" NAME ")" ) scope
       | "memory" ( "gc" | "ngc" ) ( "strict" | "lazy" ) scope
       | "endian" ( "machine" | "little" | "big" ) scope
       | ( "pedantic" | "hot" ) scope
       | "proof" ( "auto" | "manual" ) ";"
       | "fileerror" ( "obstruct" | "reveal" | "both" ) ";"
       | "report" ( "long" | "short" ) [ STRING STRING ] ";"
       | "web" ( "worker" | "jspi" | "c" ) ";"
       | "seed" ( "random" | INT ) "all" ";"
       | "entry" "(" STRING "," NAME ")" ";"
       | "underentry" ( "error" | "print" INT ) ";"
       | "fetch" ( "delete" | "cache" | "vendor" STRING ) ";"
       | "compatible" "lib" ( "all" ";" | "{" { NAME ";" } "}" )
       | "libs" "{" { library } "}"
       | "publish" ( "sources" ";" | "file" list )
       | "package" "{" { ( "name" | "version" ) STRING ";" } "}"
       | "access" "{" { access } "}"
       | "reverse" "{" { reverse-entry } "}" ;
word-order = "(" ordered-word { ordered-word } ")" ;
ordered-word = "recursive" | "unbound" | "gc" | "hot" | "nondet" | "async" | "throws" ;
scope = "all" ";" | files ;
files = "file" list ;
list = "{" { STRING ";" } "}" ;
library = NAME [ "version" STRING | ( "latest" | "first" ) ( "lock" | "build" ) ] [ ( "git" | "folder" ) STRING ] ";" ;
access = ( "files" STRING right { right }
         | "net" ( STRING | "listen" INT )
         | "limit" ( "files" | "net" ) INT ) ";" ;
right = "read" | "write" | "create" | "remove" ;
reverse-entry = ( STRING | "key" key-source ) key-source ";" ;
key-source = STRING | NAME "(" [ STRING ] ")" ;
```

```fahr-config
// Comments work here too.
cbit exclude file { "src/old.fahr"; }
recursion enable all function;
order (recursive unbound gc) (gc recursive unbound) all;
express end file { "src/sums.fahr"; "src/money.fahr"; }
default channel(1) all;
default array[-1] file { "src/grid.fahr"; }
default round(banker) all;
memory ngc strict all;
endian machine all;
pedantic all;
hot file { "src/draw.fahr"; }
proof manual;
report short "logs" "frc.log";
web jspi;
seed 42 all;
entry("tools/my, app.fahr", start);
underentry print 70;
fetch vendor "lib";
compatible lib { http; }
libs {
    geometry version "1.4.2" git "https://example.com/geometry";
    nightly latest build;
    mine folder "../mine";
}
package {
    name "geometry";
    version "1.4.2";
}
publish file { "src/draw.fahr"; }
fileerror obstruct;
access {
    files "./data" read;
    files "./out" write create;
    net "api.example.com:443";
    net listen 8080;
    limit files 64;
    limit net 8;
}
reverse {
    "src/level2.fahr" file("keys/level2.key");
    "src/boss.fahr" env("BOSS_KEY");
    "src/intro.fahr" "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff";
    key env("BOSS_KEY") "keys/boss.key";
}
```

```fahr-config
recursion enable file all { "src/tree.fahr"; }
recursion enable file function { "src/parse.fahr"; "src/walk.fahr"; }
```

```fahr-config-refused
memory ngc all;
```

**`reverse { }`** encrypts whole files with no change to their code, as [`reverse(key) { }`](reverse.md) does a block: each entry is a file, in
quotes, and where its key comes from at run time, as in the statement but for `from`, which needs a value of the program. An entry that starts
with `key` is for the build: a provider that gives the key only at run time, and the file the build reads that key from to encrypt, so a build
is a function of its source and its key files. A `file("path")` provider needs none, since the build reads the same file.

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
