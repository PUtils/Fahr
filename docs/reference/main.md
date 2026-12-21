<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>main</code> and <code>entry</code></h1>

*Built in.*

## Synopsis

```
gc  void main() { }
ngc panic i64 main() { }
ngc panic i64 main(str file, panic i64 count, bool verbose) { }
gc  result<panic i64, str> main() { }
```

`entry("file", name);` in [`fahr.config`](../design.md#the-project-config) names a different start.

## Description

A program starts at `main` in `main.fahr`, next to [`fahr.config`](../design.md#the-project-config). A function named `main` in another file is an ordinary function; `fahr.config` can name a different start with `entry("file", name);`. Like [every function](gc-ngc.md), the entry carries `gc` or `ngc`.

**The return type picks the exit code.** A `void` entry exits with 0. An integer entry exits with its value as the code, so the type is an integer that carries an [overflow mode](../design.md#overflow-modes), such as `panic i64`, never a plain `i64`. A [`result<T, E>`](result.md) exits with 0 when it is `ok`; when it is `err` it prints the error and exits with 1. Anything else is printed as text and exits with 0.

**Exit codes are 0 to 255.** The code a program ends with is the low eight bits the operating system keeps.

**The result is proved not to be `Undefined`.** A program that ended with `Undefined` would have no answer to give, so an entry whose return could be `Undefined` is a compile error, unless `fahr.config` says `underentry print 70;`, which prints that the result is `Undefined` and exits with that code. Derive the code from a comparison, from a value already proved in range, or print with a host call and return 0.

**Arguments come from the command line.** The parameters are the program's arguments, matched by name or by position, read as their types and checked before the entry runs; a wrong, missing or unknown argument stops the program with code 2. It prints `bad arguments`; a fuller message that names the arguments the program expected is planned. To read the arguments as values instead, `args()` gives them as a [`list<str>`](list.md), empty when there are none.

## Example

The entry returns a value, which becomes the exit code.

```fahr
ngc panic i64 main() {
    panic i64 a = 20;
    panic i64 b = 22;
    ret if (a < b) 0 else 1;
}
```

Result:

```text
exit 0
```

An `err` result prints its error and exits with 1.

```fahr
gc result<panic i64, str> main() {
    ret err("bad config");
}
```

Result:

```text
exit 1
stdout:
bad config
```

A return of any other type is printed as text, and the program exits with 0.

```fahr
gc str main() {
    ret "ready";
}
```

Result:

```text
exit 0
stdout:
ready
```

`args()` reads the arguments as a [`list<str>`](list.md); with none, the list is empty.

```fahr
host void print(read str text) = 1;
ngc panic i64 main() {
    list<str> a = args();
    print(`count ${a.len}\n`);
    ret 0;
}
```

Result:

```text
exit 0
stdout:
count 0
```

A parameter of `main` is a program argument; run with none, the program reports it and exits 2.

```fahr
ngc panic i64 main(panic i64 n) {
    if (n is Undefined) { ret 0; }
    ret n;
}
```

Result:

```text
exit 2
stdout:
bad arguments
```

An entry whose result could be `Undefined` is refused.

```fahr-refused
ngc panic i64 main(panic i64 n) {
    ret n + 1;
}
```

The return type must carry an overflow mode; a plain `i64` is refused, as it does not say what happens to a number that does not fit.

```fahr-refused
ngc i64 main() {
    ret 0;
}
```

## In HOL4

The `fahr` theory models each function and how it runs, but not the program's entry point or its command-line arguments: those are how a built program is started, outside the definition. See the `fahr` theory in [hol/](../../hol). The entry point is not covered by the definition yet.

## See also

[`gc`, `ngc`](gc-ngc.md), [`ret`](ret.md), [`result`](result.md), [`list<T>`](list.md), [`Undefined`](undefined.md), [the entry point](../design.md#the-entry-point)
