<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>version</code>, <code>latest</code>, <code>first</code>, <code>lock</code></h1>

*Project config.*

## Synopsis

```
libs {
    <name> version "1.4.2" ;       // an exact version, or a range with ^
    <name> latest lock ;           // the newest version, resolved and pinned at frc update
    <name> first lock ;            // the earliest version, resolved and pinned at frc update
    <name> latest build ;          // the newest version, resolved at every compile
}
```

## Description

The words that pin a dependency's version inside a [`libs`](libs-config.md) block in [`fahr.config`](fahr-config.md). See [packages](../design.md#packages). A library in the block names one of:

| Written as | Picks |
|---|---|
| `version "1.4.2"` | an exact version, or a range with `^`; the lock file always pins one |
| `latest` | the newest version available |
| `first` | the earliest version available, for compatibility |

`latest` and `first` do not name a version themselves, so they say **when** they are resolved, with one of two words:

| Written as | Resolved |
|---|---|
| `lock` | at `frc update`, then pinned in the lock file |
| `build` | at every compile, which is not reproducible |

So `http latest lock;` takes the newest version at the next `frc update` and pins it; `nightly latest build;` takes the newest at every build, which gives a warning and is named in the trust report. A library that names no version at all takes whatever the lock file already pins.

`first` exists for compatibility: a project that wants the oldest version a dependency still offers, so that it keeps working against the widest range of that dependency's consumers, writes `first`.

**What `frc` accepts today.** All three selectors, and both resolution words, parse. The resolver that would act on them — fetching, pinning and writing the lock file `fahr.lock` — is not yet built, as noted on the [`libs`](libs-config.md) page. The words are documented here as they parse.

## Example

A `libs` block using each selector: an exact version, `latest` pinned at update, and `first` pinned at update. The program does not import from them, so it builds while resolution is still pending.

```fahr-config
libs {
    geometry version "1.4.2";
    http latest lock;
    oldcodec first lock;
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

`latest build` resolves at every compile rather than at `frc update`.

```fahr-config
libs {
    nightly latest build;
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

The `fahr` theory does not cover version pinning: dependencies and their resolution are a launcher and package-manager concern, outside the theory's value or kind. The page will state a theory fact if the definition ever reaches it.

## See also

[`libs`](libs-config.md), [`fahr.config`](fahr-config.md), [packages](../design.md#packages)
