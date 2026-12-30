<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>publish</code></h1>

*Project config.*

## Synopsis

```
publish sources ;                       // every source under the project
publish file { "<path>" ; ... }         // exactly the files listed
```

## Description

The [`fahr.config`](fahr-config.md) statement that says which of a library's files go into the bundle `frc pack` adds to a
registry. See [packages](../design.md#packages).

- **`publish sources;`** ships every `.fahr` and `.ifahr` file under the project, leaving out `build/`, `fahr.lock` and
  `.git`. It is the short way to publish a library whose whole source is its interface and implementation.
- **`publish file { ... }`** ships exactly the files named, each a string literal `;`-terminated, relative to the
  `fahr.config` directory. Use it to keep tests, examples or scratch files out of the bundle.

Either way the bundle must carry `NAME.ifahr`, the library's interface, at its root, since that is what a consumer resolves;
`frc pack` refuses a `publish file` list that leaves it out. A project with no `publish` statement cannot be packed: `frc
pack` asks for one, so nothing is published by accident.

## `frc pack`

```
frc pack [--registry DIR] [--key PATH] [--force]
```

`frc pack` bundles the `publish` files, takes the bundle's SHA-256, writes it into the registry as
`blobs/<ab>/<digest>.tar`, and adds the line `VERSION sha256:<digest> <blob>` to `index/<ab>/NAME`. The registry is the
folder `--registry` names, or `$FRC_REGISTRY`. The library's `NAME` and `VERSION` come from the
[`package`](package-config.md) block in `fahr.config`, not the command line, so a library's identity lives with its source;
when the project is a git work tree, `VERSION` must match a tag on the current commit, or `--force`.

A version is **immutable**: packing the same bytes again does nothing, and a different bundle for a version already
published is refused unless `--force` replaces it in place. With a signing key — `--key PATH`, else `$FRC_SIGN_KEY` — `frc
pack` signs the index with `ssh-keygen -Y` (namespace `fahr-registry`); without one it writes the entry unsigned, and the
SHA-256 digest still stands as the root of trust. It never makes a key, and it never pushes: it writes the registry folder
for you to review and push.

## Example

A library that publishes its whole source. The program itself only returns; `publish` is read by `frc pack`, not by a
build, so the config is carried without packing anything.

```fahr-config
publish sources;
```

```fahr
ngc panic i64 main() {
    ret 0;
}
```

Result:

```text
exit 0
```

A library that names the files that ship, keeping the rest out of the bundle.

```fahr-config
publish file {
    "shape.ifahr";
    "shape.fahr";
    "area.fahr";
}
```

```fahr
ngc panic i64 main() {
    ret 0;
}
```

Result:

```text
exit 0
```

## In HOL4

The `fahr` theory does not cover the `publish` statement: a bundle and its registry are a launcher and package-manager
concern, outside the theory's value or kind.

## See also

[`package`](package-config.md), [`libs`](libs-config.md), [`version`](version-config.md), [`fahr.config`](fahr-config.md), [packages](../design.md#packages)
