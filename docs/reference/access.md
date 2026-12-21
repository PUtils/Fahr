<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> <code>access</code></h1>

*Project config.*

## Synopsis

```
access {
    files <path> <right> { <right> } ;
    net <addr> ;
    net listen <port> ;
    limit files <n> ;
    limit net <n> ;
}
```

## Description

An `access` block in [`fahr.config`](../design.md#files-networking-and-access) states the filesystem paths and network addresses a project needs. It is default-deny: what the block does not grant is not reachable. The host grants what the block asks for, or less.

A `files` line names a path and the rights granted on it. Each right is separate, and nothing is implied by anything else:

| Right | What it allows |
|---|---|
| `read` | open for reading, read, `stat`, `listDir`, `exists` |
| `write` | open for writing, appending or truncating, and writing an existing path |
| `create` | bringing a new path into being: `open … create`/`new`, `writeFile`, `mkdir` |
| `remove` | delete a file, remove an empty directory |

`write` does **not** imply `create`: a program allowed to change existing files but not make new ones is granted `write` alone. A path reachable with more than one right lists them, `files "./cache" read write;`. At least one right is required; a `files` line with none is a compile error.

**A folder covers everything under it, and there are no patterns.** A grant on `"./data"` reaches every path below it. There is no glob matching: a path such as `"./data/*.txt"` grants exactly a path whose name contains those characters, not a pattern.

**Grant paths are absolute or relative to the `fahr.config` directory,** the same base as `modules` and the `libs` folders, so the files a program is allowed do not change with where it is launched. A relative path a running program opens is resolved against the working directory, as for any command-line tool; the host resolves it to its real location and checks it against the granted tree, refusing one that climbs out with `..` or through a symbolic link.

**`net` lines share the one block.** A `net "host:port";` line grants an outgoing address, and `net listen <port>;` a port to listen on. The networking track documents these; this page is the filesystem and the limits.

**`limit` caps how many handles are open at once,** one line for files and one for connections. Each is optional; without it the host's own ceiling stands. Past the limit a call gives `tooMany`.

```
limit files 64;
limit net 8;
```

Each option is stated once, so a second `access` block, or a repeated `fileerror`, is a compile error.

How much a refusal tells the program is set by [`fileerror`](fileerror.md).

## Trust

A program's filesystem reach is confined by a proved host boundary, so it cannot touch a path outside what it is granted. Which paths and rights are reachable is a small, host-side default-deny allowlist, stated here and granted by the host or narrowed further.

At run time the host confines all file access to one directory, named by the `MFRUN_FS_ROOT` environment variable. A path that would climb out of it — through `..`, a leading slash, or a symbolic link — is refused. With no `MFRUN_FS_ROOT` set, the runtime grants no file access at all, and a program that uses the files capability does not start, whatever its `access` block holds.

## Example

An `access` block granting read on one folder, write on another without `create`, and read-write on a third, with handle limits. The program itself only returns, since the file-operation library is not yet present; the config parses and is applied by the build.

```fahr-config
fileerror obstruct;
access {
    files "./data"  read;
    files "./out"   write;
    files "./cache" read write;
    limit files 64;
    limit net 8;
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

An unknown right is refused.

```fahr-config
access {
    files "./data" execute;
}
```

```fahr-refused
ngc panic i64 main() {
    ret 0;
}
```

A `files` line must grant at least one right, so one with none is refused.

```fahr-config
access {
    files "./data";
}
```

```fahr-refused
ngc panic i64 main() {
    ret 0;
}
```

## In HOL4

The `fahr` theory does not cover the `access` block: the sandbox policy is a compiler and host concern, written in `fahr.config` and applied by the build, and it is not part of the theory's value or kind. The page will state a theory fact if the definition ever reaches it.

## See also

[`fileerror`](fileerror.md), [access](../design.md#files-networking-and-access), [the project config](../design.md#the-project-config)
