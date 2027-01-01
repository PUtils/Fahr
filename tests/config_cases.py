"""fahr.config: what frc makes of each, and what that changes. tests/check_frc.py runs these."""

# A config, the file it is asked about, and what frc options prints, or a part of the error.
OPTIONS = [
    ("", "a.fahr", ""), ("recursion disable;", "a.fahr", ""), ("recursion enable all all;", "a.fahr", "r1"), ("recursion enable all function;", "a.fahr", "r2"),
    ('recursion enable file function { "a.fahr"; "b.fahr"; }', "b.fahr", "r2"), ('recursion enable file function { "a.fahr"; "b.fahr"; }', "c.fahr", ""),
    ('recursion enable file function { "a.fahr"; } recursion enable file all { "b.fahr"; }', "b.fahr", "r1"),
    ('recursion enable file function { "a.fahr"; } recursion enable file all { "b.fahr"; "a.fahr"; }', "b.fahr", "1:84: error: this file is already listed above"),
    ("recursion disable; recursion enable all all;", "a.fahr", "1:20: error: this option is already stated above"), ("pedantic all; pedantic all;", "a.fahr", "already stated"),
    ("default array[0] all; default channel(1) all;", "a.fahr", ""), ("default array[0] all; default array[1] all;", "a.fahr", "already stated"),
    ("cbit all;", "a.fahr", "b"), ('cbit file { "x.fahr"; }', "a.fahr", ""), ('cbit exclude file { "x.fahr"; }', "a.fahr", "b"), ('cbit exclude file { "x.fahr"; }', "x.fahr", ""),
    ("memory ngc strict all; pedantic all;", "a.fahr", "gp"), ("memory gc lazy all;", "a.fahr", "n"), ("underentry print 70;", "a.fahr", "u70"), ("underentry print 256;", "a.fahr", "an exit code is from 0 to 255"),
    ('entry("tools/my, app.fahr", start);', "tools/my, app.fahr", "m(start)"), ('entry("a\\"b.fahr", start);', 'a"b.fahr', "m(start)"), ('entry("b.fahr", start);', "a.fahr", ""),
    ("order (recursive unbound gc) (gc recursive unbound) all; // two", "a.fahr", "o(rug)o(gru)"), ("express end all;", "a.fahr", "E"), ("default array[-1] all;", "a.fahr", "A"),
    ("express each; proof manual; seed 42 all; endian little all; hot all; fetch cache;", "a.fahr", "s42\n\nfetch\tcache\t-"),
    ("seed random all;", "a.fahr", ""), ("seed 42 all;", "a.fahr", "s42"), ("seed 0 all;", "a.fahr", "s0"),
    ("seed 42 all; seed 7 all;", "a.fahr", "already stated"),
    ("report long;", "a.fahr", "\nlong"), ('report short "logs" "frc.log";', "a.fahr", "\nshort\tlogs\tfrc.log"), ('recursion enable all all; report long "a\\"b" "c";', "a.fahr", "r1\nlong\ta\"b\tc"),
    ("report long; report short;", "a.fahr", "this option is already stated above"), ('report short "logs";', "a.fahr", "expected"),
    ("web worker;", "a.fahr", ""), ("web jspi;", "a.fahr", "J"), ("web c; pedantic all;", "a.fahr", "Cp"), ("web jspi; web c;", "a.fahr", "already stated"),
    ("web wasm;", "a.fahr", "error"),
    # The sandbox policy, after the compiler codes and the report line. Each line begins with access and a tab; when there is no report, its
    # line is left empty so an access line is never taken for it. Rights come out in the order r w c x, however the config writes them.
    ('fileerror reveal; access { files "./data" read; files "./out" write create remove; net "api.example.com:443"; net listen 8080; limit files 64; limit net 8; }', "a.fahr",
     "\n\naccess\terror\treveal\naccess\tfiles\tr\t./data\naccess\tfiles\twcx\t./out\naccess\tnet\tapi.example.com:443\naccess\tlisten\t8080\naccess\tlimit\tfiles\t64\naccess\tlimit\tnet\t8"),
    ('report short "logs" "frc.log"; access { files "./data" read; }', "a.fahr", "\nshort\tlogs\tfrc.log\naccess\tfiles\tr\t./data"),
    ('pedantic all; access { files "./x" read write; }', "a.fahr", "p\n\naccess\tfiles\trw\t./x"),
    ("fileerror both;", "a.fahr", "\n\naccess\terror\tboth"),
    ("access { }", "a.fahr", ""),
    # Packages. After the compiler codes and the report line, the launcher is given the dependency table: a lib line each, with
    # version (or latest/first, or * when none is named), lock/build or -, the source (registry/git/folder) and its argument or -,
    # then fetch and compatible. An empty libs block, like an empty access block, says nothing.
    ('libs { geometry version "1.4.2" git "https://example.com/g"; nightly latest build; mine folder "../mine"; bare; }', "a.fahr",
     "\n\nlib\tgeometry\t1.4.2\t-\tgit\thttps://example.com/g\nlib\tnightly\tlatest\tbuild\tregistry\t-\nlib\tmine\t*\t-\tfolder\t../mine\nlib\tbare\t*\t-\tregistry\t-"),
    ('libs { http version "^1.2"; }', "a.fahr", "\n\nlib\thttp\t^1.2\t-\tregistry\t-"),
    ("libs { }", "a.fahr", ""),
    ('fetch vendor "lib";', "a.fahr", "\n\nfetch\tvendor\tlib"),
    ("compatible lib all;", "a.fahr", "\n\ncompatible\tall"),
    ('libs { http version "1.0.0"; geometry version "2.0.0"; } compatible lib { http; geometry; }', "a.fahr",
     "\n\nlib\thttp\t1.0.0\t-\tregistry\t-\nlib\tgeometry\t2.0.0\t-\tregistry\t-\ncompatible\tlib\thttp\tgeometry"),
    ('report short "logs" "frc.log"; libs { http version "1.0.0"; }', "a.fahr", "\nshort\tlogs\tfrc.log\nlib\thttp\t1.0.0\t-\tregistry\t-"),
    ('access { files "./d" read; } libs { http version "1.0.0"; }', "a.fahr", "\n\naccess\tfiles\tr\t./d\nlib\thttp\t1.0.0\t-\tregistry\t-"),
    # A malformed manifest is an error, located: a version that is not a number or a ^range, a name used twice, or a compatible
    # list that names a library that is not in libs.
    ('libs { x version "1.2"; }', "a.fahr", "a version is a number like 1.4.2"),
    ('libs { x version "bad"; }', "a.fahr", "a version is a number"),
    ('libs { http version "1.0.0"; http version "2.0.0"; }', "a.fahr", "this library is already listed above"),
    ('libs { http version "1.0.0"; } compatible lib { geometry; }', "a.fahr", "no library with this name is listed in libs"),
    # reverse { }: a file's key, x(...) for one written out and X for a provider, which frc does not compile yet; and the key entries the build reads.
    ('reverse { "a.fahr" "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff"; "b.fahr" file("k.key"); }', "a.fahr", "x(00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff)"), ('reverse { "a.fahr" "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff"; "b.fahr" file("k.key"); }', "b.fahr", "X"),
    ('reverse { "a.fahr" env("K"); key env("K") "keys/k.key"; }', "a.fahr", "X"), ('reverse { "a.fahr" "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff"; }', "c.fahr", ""), ("reverse { }", "a.fahr", ""),
    ('reverse { "a.fahr" prompt(); key prompt() "k.key"; "b.fahr" token("t"); key token("t") "t.key"; }', "b.fahr", "X"),
    ('reverse { "a.fahr" env("K"); }', "a.fahr", "1:20: error: the build needs this key to encrypt the file"), ('reverse { "a.fahr" "k"; }', "a.fahr", "64 hex digits"),
    ('reverse { "a.fahr" from("x"); }', "a.fahr", "only for a reverse block in the code"), ('reverse { "a.fahr" disk("x"); }', "a.fahr", "this is not where a key comes from"),
    ('reverse { "a.fahr" server(); }', "a.fahr", "this provider takes one text in quotes"), ('reverse { key file("k") "p"; }', "a.fahr", "the build reads this key itself"),
    ('reverse { key "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff" "p"; }', "a.fahr", "the build reads this key itself"), ('reverse { key env("K") env("J"); }', "a.fahr", "a key entry ends with the file"),
    ('reverse { "a.fahr" "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff"; "a.fahr" "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff"; }', "a.fahr", "this file is already listed above"),
    ('reverse { key env("K") "a"; key env("K") "b"; }', "a.fahr", "this key is given above already"), ('reverse { } reverse { }', "a.fahr", "already stated"),
]

FACT = "{} ngc panic i64 fact(i64 in 0..21 n) {} {{ ret if (n == 0) 1 else n * fact(n - 1); }}"
# Options, a program, and "" if frc takes it, or a part of the error. $ is ngc void f() {
CASES = [
    ("x(00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff)", "ngc void g() { }\n$ g(); }", ""), ("X", "$ }", "a file's key from a provider"),
    ("", FACT.format("", "decreases n"), "recursion is off unless fahr.config allows it"), ("r2", FACT.format("", "decreases n"), "only with recursive in front"), ("r2", FACT.format("recursive", "decreases n"), ""),
    ("r1", FACT.format("", "decreases n"), ""), ("r1", FACT.format("", ""), "Say what gets smaller each time"), ("r1", FACT.format("recursive unbound", ""), "only as the last thing it does"),
    ("r1", "ngc panic i64 f(i64 in 0..21 n) decreases n { ret if (n == 0) 1 else f(n); }", "not proved to make what is after decreases smaller"),
    ("r1", "ngc panic i64 f(i64 in 0..21 n) decreases n { ret if (n == 20) 1 else f(n + 1); }", "not proved to make"), ("r1", "ngc panic i64 f(i64 in 0..21 n) decreases 20 - n { ret if (n == 20) 1 else f(n + 1); }", ""),
    ("r1", "ngc panic i64 f(i64 in 0..21 n) decreases n { if (n > 3) { ret f(3); } ret 0; }", ""), ("r1", "ngc panic i64 f(i64 in 0..21 n) decreases n { if (n > 2) { ret f(3); } ret 0; }", "not proved to make"),
    ("r1", "ngc panic i64 f(i64 in 0..21 n) decreases n { if (n > 0) { ret f(n / 2) + 1; } ret 0; }", ""), ("r1", "ngc panic i64 f(i64 in 0..21 n) decreases n { ret f(n / 2) + 1; }", "not proved to make"),
    ("r1", "ngc panic i64 f(panic i64 n) decreases n { if (n is Undefined) { ret 0; } if (n > 0) { ret f(n - 1) + 1; } ret 0; }", "nothing says how many levels deep"),
    ("r1", "ngc panic i64 f(panic i64 n) decreases n { if (n is Undefined) { ret 0; } if (n > 0) { ret f(n - 1); } ret 0; }", ""),
    ("r1", "ngc panic i64 f(modulo i64 n) decreases n { ret f(n - 1); }", "not proved to make"), ("r1", "ngc panic i64 f(panic i64 n) decreases n { ret f(n - 1); }", "not proved to make"),
    ("r1", "ngc panic i64 f(i64 in 0..9 n) decreases n { n = 8; if (n > 0) { ret f(n - 1); } ret 0; }", "a parameter that the function changes"),
    ("r1", "ngc void f(i64 in 0..9 a, i64 in 0..9 b) decreases a * 10 + b { if (b > 0) { f(a, b - 1); ret; } if (a > 0) { f(a - 1, 8); } }", ""),
    ("r1", "ngc void f(i64 in 0..9 a, i64 in 0..9 b) decreases a + b { if (b > 0) { f(a, b - 1); ret; } if (a > 0) { f(a - 1, 8); } }", "not proved to make"),
    ("r1", "ngc void f(i64 in 0..9 a) decreases a { if (a > 0) { g(a); } } ngc void g(i64 in 0..9 a) decreases a { f(a); }", "not proved to make"),
    ("r1", "ngc void f(i64 in 0..9 a) decreases a * 2 { if (a > 0) { g(a - 1); } } ngc void g(i64 in 0..9 a) decreases a * 2 + 1 { f(a); }", ""),
    ("r1", "unbound recursive ngc void f() { f(); }", ""), ("r1", "unbound recursive ngc void f() { f(); ret; }", ""), ("r1", "unbound recursive ngc void f() { if (true) { f(); } else { ret; } }", ""),
    ("r1", "unbound recursive ngc void f() { f(); panic i64 a = 1; }", "only as the last thing"), ("r1", "unbound recursive ngc void f() { unbound while (true) { f(); } }", "only as the last thing"),
    ("r1", "unbound recursive ngc void f(edit panic i64 a) { f(a); }", ""), ("r1", "unbound recursive ngc void f(edit panic i64 a) { panic i64 b = 1; f(b); }", "only as the last thing"),
    ("b", "$ bool a = true; if (a && a || a) { ret; } }", ""), ("", "$ bool a = true; if (a && a) { ret; } }", "has to be an integer"),
    ("g", "gc void f() { }", "fahr.config does not allow gc here"), ("g", "$ }", ""), ("n", "$ }", "fahr.config does not allow ngc here"), ("g", "global { gc bool a; }", "does not allow gc"),
    ("o(rg)", "ngc recursive void f() { }", "not in the order that fahr.config asks for"), ("o(rg)o(gr)", "ngc recursive void f() { }", ""), ("o(ur)", "ngc recursive void f() { }", ""), ("o(rug)", "unbound ngc recursive void f() { }", "not in the order"),
    ("E", "$ }", "express end"), ("A", "$ }", "a first index other than 0"),
    ("", "ngc panic i64 main() { panic i64 a = 1; ret a + 1; }", ""), ("", "ngc panic i64 main() { panic i64 a = 9223372036854775807; ret a + 1; }", "the program would end with it"), ("u70", "ngc panic i64 main() { panic i64 a = 9223372036854775807; ret a + 1; }", ""),
    ("m(start)", "ngc panic i64 main() { panic i64 a = 9223372036854775807; ret a + 1; }", ""), ("m(start)", "ngc panic i64 start() { panic i64 a = 9223372036854775807; ret a + 1; }", "the program would end with it"),
]
