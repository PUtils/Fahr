<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>package</code></h1>

*Project config.*

## Synopsis

```
package {
    name "<name>" ;
    version "<x.y.z>" ;
}
```

## Description

The [`fahr.config`](fahr-config.md) block that gives a library its identity: the `name` other projects depend on and the
`version` this project publishes. [`frc pack`](publish-config.md#frc-pack) reads it — there is no name or version on the
command line, so a library's identity lives in one place, with its source. See [packages](../design.md#packages).

- **`name`** is the library's name: letters, digits, `_` or `-`. It is what a consumer writes in [`libs`](libs-config.md)
  and the `NAME` under which the registry indexes the bundle. It cannot be empty.
- **`version`** is an exact version like `1.4.2` — digits and dots, the same three-part shape a dependency pins with
  [`version`](version-config.md). A range such as `^1.2` is a dependency's way of accepting several versions, never a
  library's own version, so it is refused here.

`name` and `version` are each stated at most once, and the whole `package` block, like every other option, at most once.
A project that never publishes needs no `package` block; `frc pack` asks for one when it is missing.

### Git tags

When the project is a git work tree and the current commit (`HEAD`) carries any tag, `frc pack` checks that `version` is
one of those tags — bare or `v`-prefixed, so `1.4.2` matches a `1.4.2` or `v1.4.2` tag. This keeps a published version in
step with the release you tagged: you bump `version`, commit, `git tag v1.4.2`, then `frc pack`. A commit with no tag, or a
project outside git, skips the check, and `--force` packs past a mismatch. `frc pack` only reads git; it never tags or
commits for you.

## Example

A library that names itself and the version it publishes, and ships its whole source.

```fahr-config
package {
    name "geometry";
    version "1.4.2";
}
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

## In HOL4

The `fahr` theory does not cover the `package` block: a library's identity and its registry are a launcher and
package-manager concern, outside the theory's value or kind.

## See also

[`publish`](publish-config.md), [`libs`](libs-config.md), [`version`](version-config.md),
[`fahr.config`](fahr-config.md), [packages](../design.md#packages)
