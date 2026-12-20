<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>main</code></h1>

*Built in.*

## Synopsis

```
ngc i64 main() { }
gc  void main() { }
ngc i64 main(str file, i64 count, bool verbose) { }
```

## Description

A program starts at `main` in `main.fahr`, next to [`fahr.config`](../design.md#the-project-config). A function named `main` in another file is an ordinary function; `fahr.config` can name a different start with `entry("file", name);`. `main` carries `gc` or `ngc` like [every function](gc-ngc.md).

**The return type picks the exit code.** A `void` entry exits with 0. An `i64` entry exits with its value as the code. Anything else is printed as text and exits with 0.

**Exit codes are 0 to 255.** The code a program ends with is the low eight bits the operating system keeps.

**The result is proved not to be `Undefined`.** A program that ended with `Undefined` would have no answer to give, so an entry whose return could be `Undefined` is a compile error, unless `fahr.config` says `underentry print 70;`, which prints that the result is `Undefined` and exits with that code. Derive the code from a comparison, from a value already proved in range, or print with a host call and return 0.

**Arguments come from the command line.** The parameters are the program's arguments, read as their types and checked before the entry runs; a wrong, missing or unknown argument stops the program with code 2.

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

An entry whose result could be `Undefined` is refused.

```fahr-refused
ngc panic i64 main(panic i64 n) {
    ret n + 1;
}
```

## In HOL4

The `fahr` theory models each function and how it runs, but not the program's entry point or its command-line arguments: those are how a built program is started, outside the definition. See the `fahr` theory in [hol/](../../hol). The entry point is not covered by the definition yet.

## See also

[`gc`, `ngc`](gc-ngc.md), [`ret`](ret.md), [`Undefined`](undefined.md)
