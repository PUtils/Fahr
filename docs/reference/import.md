<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>import</code></h1>

*Keywords and statements.*

## Synopsis

```
import geometry;                 // names stay qualified: geometry.area(s)
import geometry { area, Shape }; // chosen names brought in: area(s), Shape
import net.http as http;         // the module renamed: http.get(url)
```

## Description

`import` makes another module's public names available. The compiler finds the module's [`.ifahr`](ifahr.md) along the folders [`fahr.config`](fahr-config.md) lists, and a folder gives a dotted name, `net.http`; source never names a file path.

A module's names are **qualified by default**: after `import geometry;` its `area` is `geometry.area`. A list in braces brings chosen names in directly, so they are used unqualified, and `as` renames the module. A name brought in that clashes with another is a compile error, and there is no `import *`. The same library cannot be imported twice, under any name.

What a module makes public is exactly what its [`.ifahr`](ifahr.md) declares; a label is brought in and written like any other name, as `@NAME`.

## Examples

Imported by name, a module's functions and types are used qualified. The module is given beside the program as its interface and its implementation.

```fahr file=counter.ifahr
ngc panic i64 step(panic i64 n);
```

```fahr file=counter.fahr
ngc panic i64 step(panic i64 n) { ret n + 1; }
```

```fahr
import counter;

ngc panic i64 main() {
    panic i64 r = counter.step(41);
    if (r is Undefined) { ret 0; }
    ret r;
}
```

Result:

```text
exit 42
```

A list in braces brings names in directly, so they need no module in front.

```fahr file=counter.ifahr
ngc panic i64 step(panic i64 n);
```

```fahr file=counter.fahr
ngc panic i64 step(panic i64 n) { ret n + 1; }
```

```fahr
import counter { step };

ngc panic i64 main() {
    panic i64 r = step(41);
    if (r is Undefined) { ret 0; }
    ret r;
}
```

Result:

```text
exit 42
```

`as` renames the module, and its names are then qualified by the new name.

```fahr file=counter.ifahr
ngc panic i64 step(panic i64 n);
```

```fahr file=counter.fahr
ngc panic i64 step(panic i64 n) { ret n + 1; }
```

```fahr
import counter as c;

ngc panic i64 main() {
    panic i64 r = c.step(41);
    if (r is Undefined) { ret 0; }
    ret r;
}
```

Result:

```text
exit 42
```

There is no `import *`: a brace list names each name it brings in.

```fahr-refused
import counter { * };

ngc panic i64 main() { ret 0; }
```

## In HOL4

An import is resolved before the `fahr` theory sees the program: the theory reads a program whose names are already resolved to the modules they came from, not the `import` statement.

## See also

[`.ifahr` files](ifahr.md), [`host`](host.md), [Labels, `@`](label.md)
