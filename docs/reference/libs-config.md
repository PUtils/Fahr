<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>libs</code></h1>

*Project config.*

## Synopsis

```
libs {
    <name> version "<v>" ;                       // an exact version, or a range with ^
    <name> latest lock ;                         // the newest, resolved and pinned at frc update
    <name> first build ;                         // the earliest, resolved at every compile
    <name> version "<v>" git "<url>" ;           // from a git repository
    <name> folder "<path>" ;                     // from a folder
}
```

## Description

The [`fahr.config`](fahr-config.md) block that lists a project's dependencies. `fahr.config` is the manifest, in the spirit of Cargo. See [packages](../design.md#packages).

Each line names a library and, optionally, a version selector and where it comes from:

- **The version** is `version "1.4.2"`, an exact version or a range with `^`, or one of the words [`latest`](version-config.md) and [`first`](version-config.md), which pick a version when they are resolved. A library may also name no version, taking whatever the lock file pins.
- **When `latest` or `first` resolve** is the next word: [`lock`](version-config.md) at `frc update`, then pinned in the lock file, or `build` at every compile. A library found again at every build, as `latest build` is, gives a warning and is named in the trust report.
- **Where it comes from** is `git "<url>"` or `folder "<path>"`, each a string literal. A folder path is relative to the `fahr.config` directory. With neither, the library comes from a registry.

A public library can be fetched at compile time, checked against the hash in the lock file, compiled, then handled as [`fetch`](../design.md#packages) says: deleted by default, cached, or vendored into the project. The lock file is `fahr.lock`, in the config's own style. Two libraries that need different versions of a third get one version that fits both, unless `compatible lib` turns that error off.

**What `frc` accepts today.** The `libs` block parses in all its forms of version and source, and `frc build` and `frc check` resolve it. A library the program `import`s is fetched from its folder, git repository or registry, compiled, and pinned in `fahr.lock` by exact version or commit and by content hash; the lock is honoured on later builds and rewritten by `frc update`. Resolution is lazy: a library that is declared but never `import`ed is checked by the config parser and otherwise left alone, so a project that imports none builds as though the block were absent. A registry is a content-addressed store named by the `$FRC_REGISTRY` environment variable (a local folder so far); a fetched library's hash is always checked against the lock, and its signature where it has one. The convenience commands `frc add` and `frc remove`, which would edit this block for you, are not yet built — edit `fahr.config` by hand for now.

## Example

A `libs` block naming three dependencies: a pinned registry version, a registry library tracked at `latest` and re-resolved at every build, and a local folder. `main` imports none of them, so — resolution being lazy — the block is carried by the build without any of them being fetched.

```fahr-config
libs {
    geometry version "1.4.2";
    nightly latest build;
    mine folder "../mine";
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

An empty `libs` block is allowed, declaring no dependencies.

```fahr-config
libs {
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

The `fahr` theory does not cover the `libs` block: dependencies and their resolution are a launcher and package-manager concern, outside the theory's value or kind. The page will state a theory fact if the definition ever reaches it.

## See also

[`version`, `latest`, `first`, `lock`](version-config.md), [`fahr.config`](fahr-config.md), [packages](../design.md#packages)
