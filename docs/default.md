<h1><img src="logo/fahr-mark.svg" alt="" height="32"> Defaults</h1>

**Status: 2026-11-23.** Every option of [`fahr.config`](design.md#the-project-config), its default, and why. A project with no
`fahr.config`, or one that leaves an option out, gets the default. "Not decided" marks a default that is still open.

| Option | Default | Why | Where |
|---|---|---|---|
| `cbit` | Off: `&` and `\|` are logical, `&&` and `\|\|` bitwise | Fahr keeps microFahr's `&` and `\|` for `and` and `or`, so a microFahr program means the same in Fahr. `cbit` is for programmers who prefer C's meanings | [Bit operations](design.md#bit-operations) |
| Memory management allowed | Both `gc` and `ngc` | The choice between collection and freeing by hand is the programmer's, per function. A project restricts it only if it wants a guarantee, such as that no collector runs | [fahr-memory.md](https://github.com/PUtils/nanoFahr/blob/main/docs/design/fahr-memory.md#what-a-programmer-chooses) |
| Libraries allowed | Not decided | Whether a restriction such as "`ngc` only" covers libraries, and whether an `ngc` library may be used in a `gc` project. fahr-memory.md recommends that "`ngc` only" covers libraries | [Memory, 2e](design.md#2-memory) |
| Hot reload | Not decided | The roadmap says a config file can enable it for whole files, or forbid it. What happens with neither is not decided | [Language](design.md#language) |
| Map seed | From the `entropy` host call, at start | Maps iterate in insertion order, so no program's output depends on the seed. Taking it at start keeps builds bit for bit reproducible, which a seed made up per build did not. `fahr.config` can state one | [Lists and maps](design.md#lists-and-maps) |
| Entry point | `main` in `main.fahr`, next to `fahr.config` | A program starts where most readers look first. `entry("file", name);` names another. If neither exists, the build warns and the program only runs `global { }` | [The entry point](design.md#the-entry-point) |
| Fetched libraries | Deleted after they are compiled | A public library fetched at compile time is checked against the lock file's hash, compiled, then deleted. `fahr.config` can keep a cache or vendor the source instead | [Packages](design.md#packages) |
| Access | Granted by the host | The host decides which paths and addresses a program reaches, as nanoFahr's capabilities do now. `access { }` in `fahr.config` states them, and the host then grants those or fewer | [Access](design.md#files-networking-and-access) |

The statement syntax of every option but `cbit` is [not decided](design.md#1-what-fahr-adds-to-microfahr).
