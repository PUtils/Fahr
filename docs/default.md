<h1><img src="logo/fahr-mark.svg" alt="" height="32"> Defaults</h1>

**Status: 2026-12-03.** Every option of [`fahr.config`](design.md#the-project-config), its default, and why. A project with no
`fahr.config`, or one that leaves an option out, gets the default.

| Option | Default | Why | Where |
|---|---|---|---|
| `cbit` | Off: `&` and `\|` are logical, `&&` and `\|\|` bitwise | Fahr keeps microFahr's `&` and `\|` for `and` and `or`, so a microFahr program means the same in Fahr. `cbit` is for programmers who prefer C's meanings | [Bit operations](design.md#bit-operations) |
| Memory management allowed | Both `gc` and `ngc` | The choice between collection and freeing by hand is the programmer's, per function. `memory ngc strict all;` restricts it, for a project that wants a guarantee, such as that no collector runs | [Memory](design.md#memory) |
| Libraries under a memory restriction | Stated each time: `strict` covers them, `lazy` does not | The two give different guarantees, so neither is a silent default | [Memory](design.md#memory) |
| Hot reload | Off | Code that can change while it runs is a choice. `hot all;` or `hot file { }` allows the functions marked `hot` to be replaced | [Language](design.md#language) |
| Map seed | From the `entropy` host call, at start: `seed random all;` | Maps iterate in insertion order, so no program's output depends on the seed. Taking it at start keeps builds bit for bit reproducible, which a seed made up per build did not. `seed 42 all;` states one | [Lists and maps](design.md#lists-and-maps) |
| Recursion | Off: `recursion disable;` | The stack is sized when the program is built, so it cannot run out. A project that needs recursion enables it, for every function or only for those marked `recursive` | [Recursion](design.md#recursion) |
| Channel capacity | 0: `channel()` holds nothing | `send` then waits for the other side, and no memory is reserved that was not asked for. `default channel(1) all;` changes it | [Threads](design.md#threads-and-async) |
| When a mode applies | After each operation: `express each;` | The machine works one operation at a time, so it costs nothing extra. `express end all;` works the whole expression out exactly, which needs more than 64 bits inside for `i64` | [Overflow modes](design.md#overflow-modes) |
| Order of a function's words | Any | The order changes nothing. A project that wants its files to look alike restricts it | [The words in front of a function](design.md#the-words-in-front-of-a-function) |
| Proving | `proof auto;`: a build proves what is missing or out of date | A build then never uses a proof about older code. `proof manual;` makes it fail instead, for a machine without HOL4 | [The compiler and the prover](design.md#the-compiler-and-the-prover) |
| First index of an array | 0 | As in microFahr and C. `default array[1] all;` changes it | [Lists and maps](design.md#lists-and-maps) |
| How errors and warnings are written | Long: `report long;` | Each says where it is, why, what can be done and which pages to read, for a reader who does not know the rule yet. `report short;`, or `frc build --concise` for one run, writes each on one line. `report long "logs" "frc.log";` also writes them to a log in that folder, numbered `frc-1.log` and on if the name is taken | [The compiler and the prover](design.md#the-compiler-and-the-prover) |
| Warnings | Warnings, not errors | `--pedantic` makes them errors for one run, and `pedantic all;` for the project | [Errors](design.md#errors) |
| Byte order of bit casts | The machine's: `endian machine all;` | On nanoFahr that is little-endian, whatever the processor. `endian big file { }` is for code that reads or writes another order | [Sizes](design.md#sizes-bit-casts-and-no-unions) |
| Digits of `infi` and `inff` | No limit | A value is `Undefined` when memory runs out. `default infi(1000000) all;` sets a limit, and 0 is none | [Infinite numbers](design.md#infinite-numbers-infi-and-inff) |
| Entry point | `main` in `main.fahr`, next to `fahr.config` | A program starts where most readers look first. `entry("file", name);` names another. If neither exists, the build warns and the program only runs `global { }` | [The entry point](design.md#the-entry-point) |
| Fetched libraries | Deleted after they are compiled: `fetch delete;` | A public library fetched at compile time is checked against the lock file's hash, compiled, then deleted. `fetch cache;` and `fetch vendor "lib";` keep it | [Packages](design.md#packages) |
| Different versions of one library | An error: one version has to fit all | Two copies of a library can disagree with each other. `compatible lib all;` allows each library its own | [Packages](design.md#packages) |
| `Undefined` from the entry | `underentry error;`: refused unless proved not to happen | A program then never ends with no answer. `underentry print 70;` prints it and exits with a code | [The entry point](design.md#the-entry-point) |
| How `inffN` rounds | Stated each time, or an error | Rounding changes results, so it is never silent. `default round(banker) all;` states it once | [Infinite numbers](design.md#infinite-numbers-infi-and-inff) |
| Access | Granted by the host | The host decides which paths and addresses a program reaches, as nanoFahr's capabilities do now. `access { }` in `fahr.config` states them, and the host then grants those or fewer | [Access](design.md#files-networking-and-access) |
