<h1><img src="../docs/logo/fahr-mark.svg" alt="" height="32"> frc, the Fahr compiler</h1>

**Status: begun, 2026-12-03. It reads all of Fahr, and checks and compiles [its core](#what-it-checks). Life and the fire run.**

frc is [written in microFahr](../docs/design.md#the-compiler-and-the-prover) and built with `mfc`, so it runs in nanoFahr's sandbox: a bug in it can read a program wrongly,
but cannot touch anything else on the machine. What it makes is nanoFahr bytecode, which runs in the same sandbox.

```bash
python3 tests/check_frc.py      # builds it, and tests it. mfc is looked for in ../microFahr/build, or where MFC says
frc/frc build examples/life.fahr    # makes a program, ./life. -o says another name
frc/frc check examples/life.fahr    # names, types and proofs
frc/frc check                       # every file of the project
frc/frc prove examples/sum_to.fahr  # has HOL4 prove its contracts. HOLDIR says where HOL4 is
frc/frc asm examples/life.fahr      # its nanoFahr assembly
frc/frc read examples/life.fahr     # only how it is written
frc/frc tree examples/life.fahr     # its tree
frc/frc hol examples/life.fahr      # the program as the definition in HOL4 has it
frc/frc test tests/vows_test.fahr   # runs its tests (functions named test_), and says which pass
frc/frc test tests/vows_test.fahr --coverage   # plants a change at a time and says how many the tests catch
frc/frc doc examples/sum_to.fahr    # a Markdown API reference from its signatures and contracts
frc/frc explain F0042               # what an error's code is about
frc/frc version                     # the versions of frc, nanoFahr and microFahr, nanoFahr's backends and modules, HOL4 and CakeML
frc/frc update                      # Fahr, nanoFahr and microFahr up to date where that is safe, and what that changed built again
frc/frc fix a.fahr                  # shows a change for the first error, or the choices. --write makes it, --pick N takes a choice, --all makes each fix in turn
frc/frc fmt a.fahr                  # writes a.fahr the one canonical way; --write makes the change, and without it frc fmt ends with 1 when a.fahr is not formatted
frc/frc repl                        # an interactive session: keeps items and bindings, runs statements, shows an expression's value
```

**Progress.** On a terminal, `frc build` shows how far it is while it works: the Fahr banner, a bar for the whole build that counts the
steps of every file it compiles (each module a program imports is one), how long it has taken and about how long is left, a bar for the file it is on with the step it is at (reading
`fahr.config`, finding imports, resolving packages, reading interfaces, checking names, types and proofs, compiling, assembling,
linking), the target it makes, how many nanoFahr instructions it generated, and what it takes from the machine: the CPU time its
processes have used, those that have ended (as the shell's `times` says) and those running (as `ps` says, twice a second), their
memory now and at its peak, and how many are running. What is left is an estimate from the build itself: the checks to come, each as
long as those done took on average, and the compile of the whole program, about a sixth of a check for each file. The modules to come
are counted ahead from their sources' `import` lines, for the display only; the build still finds them as it always has. The bars move only when a step is done; between steps
they glide there, and a spinner turns. frc writes a program's code all at once, at the end, so the count of instructions is only
known then: a build that is made shows the display whole, every bar full and the count at its number, for about a quarter of a second,
and then it is gone. When the build ends the display is gone, and what is left is what the build says without it: its
errors and warnings, which are kept back while it is drawn, so none is drawn over. It is drawn only where stderr is a terminal, and not
where `TERM` is `dumb` or unset, or `CI` is set; `NO_COLOR` draws it without colour. `--no-progress`, or `FRC_PROGRESS=never` for every
run, turns it off. A pipe, a file and `--json` never get it. The display is [`progress.sh`](progress.sh) and [`progress.awk`](progress.awk):
one `awk` that redraws 25 times a second and a `ps` twice a second, so it costs a build almost nothing but that last quarter of a
second, and nothing at all when it is off.

**No variable is needed where Fahr, nanoFahr and microFahr are checked out side by side,** as `git clone` of each into one folder makes
them: frc finds microFahr's assembler and runner in `../microFahr/build`, and nanoFahr in `../nanoFahr`, next to this repository, also
through the link `install.sh` makes. Four variables override that, or add what is not part of the three:

| Variable | What it says | Needed |
|---|---|---|
| `MFAHR` | where microFahr's `nfas` and `mfrun` are | only where microFahr is not next to Fahr |
| `NANOFAHR` | where nanoFahr is, for `frc version` | only where nanoFahr is not next to Fahr |
| `HOLDIR` | HOL4's folder | only for `frc prove` |
| `CAKEMLDIR` | CakeML's folder | only for `frc version` to show it |
| `FRC_PROGRESS` | `never` turns off `frc build`'s progress display | never |

**To run frc from anywhere,** `sh frc/install.sh` puts a link to this checkout's `frc/frc` in `~/.local/bin`, which needs no sudo, or in the
folder it is given, as `sudo sh frc/install.sh /usr/local/bin` for every user. The link runs the checkout as it changes. The script says
where the folder is not on `PATH`, and which of the variables above are not set where they would be needed.

**Updates.** `frc update` fetches Fahr, nanoFahr and microFahr, and fast-forwards each to its origin's default branch where it is on that
branch, clean, and has no commits of its own; any other is left as it is, with a line that says why, and nothing is ever switched,
stashed, reset or merged. It then builds what moved: microFahr's `mfc`, `mfrun` and `nfas` when microFahr or nanoFahr moved, and only
where nanoFahr is clean on its default branch, as they carry it, inside the opam switch `nanofahr-vst` where `ccomp` is not on `PATH`;
and `build/frc` when Fahr or `mfc` moved, or it is not there. A failed build keeps the old one. nanoFahr's own builds, HOL4 and CakeML are
left alone. `--dry-run` says what it would do, `--no-build` only updates, and `--only REPO` takes one of the three. It ends with
`frc version`, and with 1 if a fetch, a fast-forward or a build failed.

**Versions.** Fahr, nanoFahr and microFahr each have a `VERSION` file, and a tag `vVERSION` for each release. `frc version` shows the three,
with the commits past each tag, the commit, and `-dirty` for changes not committed; nanoFahr's backends with their tier, from nanoFahr's
`backends.txt`, and whether each is built; its modules; and HOL4 and CakeML. `frc version --short`, or `frc --version`, is the first line.

There is a man page, [`frc.1`](frc.1), for the commands, options, `fahr.config` and environment at a glance: `man ./frc/frc.1`.

## Errors and warnings

frc says every error it can find, in a file or a whole project. Each error and warning says where it is, why, and what can be done about it:

```
line 2 in a.fahr has an error!
-------------------
2     i64 x = 3;
      ^^^
-------------------
The reason is, that this does not say what happens to a number that does not fit. A number that goes past its type is something Fahr never decides for the program: each integer type says what happens then, with its overflow mode or a range.
-------------------
What you can do:

* Write panic, clamp, modulo, assertive or wassertive in front of i64, or a range after it
* Using reference for: overflow modes (docs/design.md#overflow-modes), number widths (docs/design.md#number-widths), overflow modes, in short (docs/reference/README.md#overflow-modes)
```

A warning begins `line 3 in a.fahr has a warning`, and its list also says what to keep in mind if it is left as it is. Where an option of `fahr.config` changes
the outcome, the list names the option. Where `frc fix` has a change, the list shows the line as it would be after it:

```
line 2 in a.fahr has an error!
-------------------
2     pnaic i64 x = 1;
            ^^^
-------------------
The reason is, that frc expected [ here, not i64. pnaic is no word of Fahr, and looks like panic, so frc took it for a name, and what follows a name here does not fit.
-------------------
What you can do:

* You can try to fix it using fahr compiler fixer: frc fix a.fahr --pick N, with one of these:
    1. write panic in place of pnaic
      2 |     panic i64 x = 1;
* Compare the line with the rule for what you meant to write
* Using reference for: the grammar (docs/grammar.md#reading-the-rules), keywords and statements (docs/reference/README.md#keywords-and-statements)
```

- **A misspelling** is looked for where it helps: a name that is not declared, against the other names in the file and Fahr's words, and a word that the
  grammar cannot read, against Fahr's words, as in `whlie` and `viod`. A word of another language says what Fahr has instead, as `let` and `null` do. A name
  that is in the file, but not known where it is used, is said to be.
- **Warnings about what is never used:** a variable that is never read, other than a parameter; a value that is written over before anything
  reads it, in the same run of statements; and a statement after `ret`, `break` or `continue` in the same block, which is never reached. A
  name that would hide another is not a warning, as Fahr does not allow it.
- **Why a proof does not hold.** After an error that something is not proved, frc says what the value can be, and for each variable in it, what it
  can be there and the line that made it so: its declaration, or the statement after which it is so. frc keeps, for each fact it knows about a
  variable, the statement it is from.
- **Other places an error is about** are marked with `-` and what they are: the two sides that do not go together, with their types, the variable or
  the function's type that a value goes to, and the function that is given too few or too many arguments. frc writes each as a `note:` after its
  error, at its own place; the short form keeps them as they are, and the long form shows each under the line it is on.
- **The carets** are under all of what the error is about: a whole expression, as in `(a + b) * 2`, over as many lines as it takes, with the
  middle left out past four. frc gives where it ends only when the launcher asks for it, so what it prints by itself stays one place per message.
- **What is there twice,** a name, a label, a word in front of a function, an option or a file in `fahr.config`, is shown where it is first, as a line above the error.
- **Every error at once.** frc goes on after an error, up to 1000 of them. A token that cannot be read, as text with no closing quote or a number that runs into a name, is passed over, to its closing quote or the
  end of its line for text, and a name that no program can write stands in its place, so that what is wrong only because of it is not said.
  Where the file cannot be read, the statement with the mistake is taken out of its tokens,
  and the rest is read again. In an expression, a part with a wrong name or type is passed over, and so is what it is in, and the other parts are checked, so that a
  statement can have more than one error. A statement with such an error is then passed over, and the next is checked; a function whose header is wrong is passed over
  whole. A statement whose value is not proved is taken to do what it says, and the proof goes on after it, with what it writes having some value of its type.
  A name in a statement that was passed over is spoiled, so an error that only follows from that one, as the name it declared being not known, is not said.
  A function with an error is taken to do what its contracts say, for those that call it. The errors are in the order of their lines, and the long form ends with how many
  there are. `--first` keeps only the first that frc finds.
- **A whole project.** `frc check`, with no file, checks every `.fahr` file under the nearest folder with a `fahr.config`, from here up, and `frc check FOLDER`
  those under that folder. Folders whose names start with a dot, and `build`, are left out. A `fahr.config` with an error is said first, and stops it.
  Otherwise each file's errors and warnings are said, and the long form ends with how many errors the project has, and in how many files.

- **Codes.** Each entry of [`reports.txt`](reports.txt) has a code, as `F0042`, which stays with it; a new entry takes the next. The long form
  ends with it, and `--json` has it. `frc explain F0042`, or `frc explain` with a part of the message, prints the whole entry: the messages it
  is for, why Fahr has the rule, an example, what can be done, what `frc fix` does, and the pages to read.
- **Colour.** Where frc writes to a terminal, errors are red, warnings yellow and notes cyan, unless `NO_COLOR` is set. `FRC_COLOR=always`
  or `never` decides it for every run. A log, a pipe and `--json` have none.
- **`--json`** writes each error and warning as a JSON object on a line of its own, for editors: its file, `severity`, `line`, `column`,
  `end_line` and `end_column`, the `message`, the `reason` and why Fahr has the rule (`because`), its `notes`, each with its own place, what to
  `do`, the `config` that changes it, the `fix` and the `choices` of `frc fix`, each as `edits` (the `line` it starts at, how many lines it
  takes out, and the lines it puts in their place), and the pages to read (`see`). It works with a whole project too.
- **`--concise`,** or `report short;` in `fahr.config`, writes each on one line, as `a.fahr:2:5: error: this does not say ...`. `report long;` is the default.
- **`report long "logs" "frc.log";`** also writes them to `logs/frc.log`, next to `fahr.config`. If that file is there already, the next is `frc-1.log`, then `frc-2.log`.
  A log is written only when there is something in it.
- **`--pedantic`** makes warnings errors for one run, as `pedantic all;` does for the project. Such an error says that it would be a warning without it.
- **Both flags** work with every command.
- **`frc fix FILE`** takes the first error, and what [`reports.txt`](reports.txt) says can be done about it. A **fix** keeps what the program means, and is made
  as it is: a missing `;`, `)`, `]` or `}`, braces around the statement after an `if`, `while` or `for`, `a < b < c` as `a < b and b < c`, a word in front of a
  function or a file in `fahr.config` that is there twice, `recursive` where `fahr.config` asks for it, `as` where a value goes to another integer type, with parentheses around a value of more than one token, and an `else` or `skip` after a value that is never Undefined.
  A **choice** is one of several, and only the programmer knows which is meant: the overflow mode, `gc` or `ngc`, the name or word that a misspelling is near, a value
  taken out of a `ret`, `!= 0` after a number used as a condition, which of two values is cast where they do not go together, a parameter lent to edit where it
  is written, a first value where a variable is declared, text in double quotes or closed at the end of its line, and a test before a statement that leaves the
  function where a value is Undefined, 0 or less as a divisor, or outside an array or a range. A range test is on the name, so that frc learns from it: for
  `a + 1` in `0..10`, it is `not (a in -1..9)`. `frc fix` lists them, and `--pick N` takes one.
- **What frc fix makes sure of.** Each change is tried in the file, which is then checked again, and kept only if the error is gone from its place, and there are no more errors in all
  than before. Where another comes in its place, as a value that is not Undefined but may be 0, the list says which. A choice that
  does not do that is listed as such. The change is shown, and written with `--write`, or after a yes. The file is put back after each try, and if the run is stopped;
  it is not written if it changed while frc fix ran, or if it cannot be written. Lines that end in a carriage return keep it, and a file with no newline at its end
  gets none. `--all` makes each fix in turn, and stops at an error that needs a choice or a hand.
- **`frc fmt FILE`** writes a file the one canonical way. It changes only the space between tokens, never the tokens themselves, so the program means what it did; to
  be sure of that it tokenises its own output and checks that the tokens are the very same ones, and writes nothing if they are not. It indents by the brackets that
  are open (four spaces a level, one more for a line that carries on the one before it), puts one space on each side of a binary operator and after `,` and `;`, none
  just inside `(` `)` and `[` `]`, none before a call's `(` or an index's `[`, none between a unary operator and what it acts on, and none around `.` `..` `#` `##`; it
  collapses a run of blank lines to one, and ends the file with a single newline. The spacing around `<` `>` and `>>` is left as it was, since whether they open a
  type's arguments or compare cannot be told without the types. A block comment, a `lang` or `parse` block, and the lines between `// fmt: off` and `// fmt: on` pass
  through untouched. Without `--write`, `frc fmt` shows the change and ends with 1 when the file is not formatted and 0 when it is, so it is a check for a script or CI;
  `--write` makes the change in place.

| File | What it does |
|---|---|
| [`reports.txt`](reports.txt) | For each message: why Fahr has the rule, what to do, what `frc fix` does, what in `fahr.config` changes it, and the pages to read |
| [`report.awk`](report.awk) | Writes frc's one-line messages in the long form, with the line from the file and the table's entry |
| [`fix.sh`](fix.sh) | `frc fix`: tries each change, checks the file again, shows it and writes it |
| [`fixes.awk`](fixes.awk), [`fix.awk`](fix.awk) | The changes, and what runs one on a file. A new change is a function in `fixes.awk`, named in `reports.txt` after `fix` or `choose` |
| [`fmt.sh`](fmt.sh) | `frc fmt`: formats a file, shows the change or writes it, and ends with 0 or 1 to say whether it was formatted |
| [`fmt.awk`](fmt.awk) | The formatter: the source into tokens and back with canonical spacing and indentation, checking its own output holds the same tokens |
| [`explain.awk`](explain.awk) | `frc explain`: an entry of `reports.txt`, by its code or the words of its message |
| [`project.sh`](project.sh) | `frc check` on a whole project |
| [`token.awk`](token.awk) | Tokens, how far apart two words are, and Fahr's words, which it reads from the grammar |

## How it reads a program

[The grammar](../docs/grammar.md) is the only place where Fahr's syntax is written. [`tables.py`](tables.py) turns its rules into a small program for a parsing machine, and
the machine runs it over the source. The machine keeps its own stacks, since microFahr has no recursion.

| File | What it does |
|---|---|
| [`tables.py`](tables.py) | Writes `tables.mfahr` from the grammar. Where one token of looking ahead decides between two ways to go on, the machine goes one way and never back. That leaves 43 of 2,183 instructions as choices to come back to |
| [`store.mfahr`](store.mfahr) | What the other files share: the sizes, and everything that is kept |
| [`text.mfahr`](text.mfahr) | Writing text out, and messages with a line and a column |
| [`tokens.mfahr`](tokens.mfahr) | The source into tokens, with labels replaced, and which names are types |
| [`parse.mfahr`](parse.mfahr) | The machine, and the tree it makes. A rule with only one part is left out of the tree, and its part stands for it |
| [`main.mfahr`](main.mfahr) | The commands. frc's whole input is on standard input, since microFahr's host has no files: a command, the source's name, and the source |

## `fahr.config`

`frc` reads the [`fahr.config`](../docs/default.md) in the file's folder, or in the nearest folder above it that has one. What it does with each option so far:

| Option | Now |
|---|---|
| `recursion`, `cbit`, `order`, `memory`, `pedantic`, `underentry`, `entry`, `report`, `seed` | Done. `entry` matters where it names the file being built. `seed N all` fixes the map hash seed; `seed random all` is the default. Both `strict` and `lazy` refuse the word in the project's own code, as there are no libraries yet |
| `express end`, `default array` other than 0 | Refused, as they change what a program means, and frc does not compile that yet |
| `proof`, `endian`, `hot`, `default channel`, `infi` and `round`, `fetch`, `compatible`, `libs`, `access` | Read, and there is nothing yet that they change |

Each option is stated once. A file with no `main` is built into a program that does nothing, with a warning.

## Recursion

It is off [unless `fahr.config` allows it](../docs/design.md#recursion). Where it is on:

- **`decreases` is proved** at each call back, also between functions that call each other. It can be variables and numbers with `+` and `-`, and `*` by a number, and an argument can also
  be divided, as in `f(n / 2)`.
- **A call back that is the last thing a function does is a jump,** and takes no room, so it can go on for ever in an `unbound` function. It has to be `ret f(x);`, or `f(x);` with nothing
  after it, give back the same type, and have at most five words of arguments, with no struct or array by value, and no variable of its own lent.
- **Any other needs a largest depth,** which comes from the types of the parameters, as `fact(i64 in 0..21 n)` is at most 21 levels. The stack has room for all of them.

## Contracts

frc shows [contracts](../docs/design.md#loops-and-contracts) in the way it shows everything else, from how small and how large each variable can be, and uses only those it has shown.

| Clause | Shown | Used |
|---|---|---|
| `requires` | At each call. Where it is not, the call is refused | From the start of the function |
| `ensures` | Wherever the function gives something back | After a call, as in `a[f(9)] = 1;` with `ensures ret in 0..10`. Not between functions that call each other, as what one ensures rests on the other |
| `invariant` | Before the loop, after each turn and at each `continue` | At the start of each turn, and after the loop if it has no `break` |
| `decreases` | See below | |

- **A clause that works with `Undefined` does not hold.** So `requires n >= 0` also says that `n` is a number.
- **Clauses that need each other** are first all believed, and those that then do not hold are taken out, until the rest hold with nothing but each other.
- **What frc cannot show is a warning,** and is not used. It shows `c >= 0` and `i in 0..a.len`, and not `c <= i`, as it does not compare variables with each other. That is for
  [`frc prove`](#frc-prove). A clause with a call, `forall`, `exists` or `old` is not checked by either yet. The design has the build fail where a contract is not shown, and that waits
  until `frc prove` covers more of the language.

### `frc prove`

```
$ frc/frc prove examples/sum_to.fahr
proved sum_to : it ends, 9 s
proved main : it ends, 0 s
```

`sum_to` says `2 * total == i * (i + 1)` in its loop. HOL4 proves that, with nothing written by hand.

- **What is proved about a function:** run by [the definition](../hol/fahrScript.sml) on any arguments that its types and `requires` allow, it never does what the definition has no
  meaning for, such as an index outside an array, a range not kept or an `Undefined` that is used. Where it ends, its `ensures` hold. It ends, if every loop says what gets smaller or is
  one where frc sees it.
- **How:** frc prints each function in the definition's form, with its contracts as expressions of the same definition. [`fahrProveScript.sml`](../hol/fahrProveScript.sml) has a formula
  that is worked out from a function's statements, and the theorem that a function for which it holds is as above. [`fahrProveLib.sml`](../hol/fahrProveLib.sml) proves the formula, going
  through conditions in the order the program runs, and deciding what it can by arithmetic. It knows sums, products of variables with known ends, and `/` and `%` by a number.
- **What it rests on:** HOL4's kernel and its axioms, the definition, and that frc prints the function it compiles. Each theorem is checked to use no oracle and no axiom of its own.
- **What it covers so far:** functions whose parameters and variables are numbers and `bool`, and calls between them. A function with a struct, an array, a global, a host call, recursion or
  bits is left out, and said to be.
- **What is open** is shown with what is left to prove, as in `c + 2 <= i + 1`. That can be because it is false, because an invariant is missing, or because the arithmetic is too hard.
  `FRC_LIMIT` is how many seconds a function gets, 300 if it is not set.
- **What was proved is used.** It is written to `FILE.proved`, with a checksum of the file and of what `fahr.config` says about it. As long as that is right, `frc check` and `frc build`
  take the contracts of the functions in it as shown, and ask nothing more about them.

### Loops that end

**A loop has to be shown to end, or be `unbound`.** frc sees it in these:

- a `for` that counts to an end that its body does not move;
- one whose condition compares two sums, such as `lo < hi`, where something brings them closer in every turn, nothing takes them apart, and no number wraps or stays where it is.
  That is `i = i + 1`, `i--` or `n = n / 2`, in the body itself and not inside an `if`, and without a `continue`;
- one where the same is so of what is after `decreases`. If it is not, there is a warning, as for the other clauses;
- one that always leaves in its first turn.

## What it checks

The core: the integers from 4 to 256 bits with their modes and ranges, `bool`, arrays, structs, globals, host calls, functions, `if`, `while`, `for`, `ret if`, named loops, `else` and `skip`.
Anything else is refused with "frc cannot compile this yet".

- **Names:** each is declared, means one thing, and is used where it can be.
- **Types:** from the inside of an expression out, and then back in, since an expression [follows its destination](../docs/design.md#overflow-modes). In `clamp i16 c = a + b;` the `+` is done in
  `clamp i16`. Where there is no destination, as in a comparison, both sides need the same mode.
- **Numbers as they are written** are worked out, so `H * W - 1` is one number, and has to fit where it goes.
- **What has to be proved,** by following each function once in the order it runs, with what is known about each variable:
  - an index is inside its array, a divisor is not 0, and a range is kept;
  - a value that is compared, used as an index or given to a host call is not `Undefined`;
  - unsigned arithmetic in `panic` does not go past its type. The other modes say what happens there, and frc knows it: after `a = a + 100;` with `clamp u8 a`, `a` is at least 100;
  - a variable has a value on every way to where it is read, and a function always gives one back;
  - a global that is lent is [not used by its own name](../docs/design.md#a-lent-global), and no call leads back to the same function.
- **Where a proof comes from:** a test such as `if (i in 0..8)`, a counting `for`, a range type, `else` and `skip`, and arithmetic on what is known. A call can change any global, so it ends
  what is known about them.
- **Order:** an expression is worked out from left to right, and the second side of `and` and `or` only where it is needed. So `g + f()` reads `g` before `f` runs.
- **After an `if`,** frc knows what both ways through it say.

| File | What it does |
|---|---|
| [`types.mfahr`](types.mfahr) | Types, and the names a program declares |
| [`exprs.mfahr`](exprs.mfahr) | The types in an expression, and where each part goes |
| [`stmts.mfahr`](stmts.mfahr) | Declarations and statements |
| [`prove.mfahr`](prove.mfahr) | What is proved about variables and expressions |
| [`vows.mfahr`](vows.mfahr) | Contracts, and whether a loop ends |
| [`follow.mfahr`](follow.mfahr) | The same for statements, in the order they run |
| [`config.mfahr`](config.mfahr) | `fahr.config`. Its options for a file become one line of text, which comes with the command |
| [`circle.mfahr`](circle.mfahr) | Recursion: what gets smaller, which calls are jumps, and how deep it goes |
| [`proofs.mfahr`](proofs.mfahr) | Prints functions with their contracts, for `frc prove` |
| [`hol.mfahr`](hol.mfahr) | Prints the program in the form of [the definition](../hol/fahrScript.sml), with what each comparison, index and cast works in |

## Tests and documentation

**`frc test`** runs a file's tests and says, for each, whether it passes. A test is a function named `test_` that takes
nothing and gives back `panic i64`: `0` passes, and anything else is the number of the check that failed — the same idea as
[`own.fahr`](../tests/own.fahr). frc writes a small `main` that calls one test and gives back its result, builds it on the normal
build path, and runs it, so a test needs no `main` of its own and the result rides the program's exit code. A file that has a
`main` and no `test_` functions is run as one test, so `own.fahr` works as it is.

```
$ frc/frc test tests/vows_test.fahr
  test_clamp_saturates ....... ok
  test_modulo_wraps .......... ok
  test_range_saturates ....... ok
tests/vows_test.fahr: 4 of 4 tests passed
```

A failing test says how it failed — `FAILED (returned 7)` for check 7, or `trapped` where an assertive number did not fit or an
index or divisor was wrong. The exit code is `0` when every test passes, `1` when one fails. `frc test FOLDER`, or `frc test` with
no file, runs every `*_test.fahr` under the folder or the project. `--json` writes one object a test, for editors.

**`frc test --coverage`** is a mutation measure, in the spirit of the tests: it plants one change at a time in the code the tests
cover — a flipped comparison, `+` for `-`, a literal set to `0` — re-runs the suite, and requires a test to catch it. What survives
is a gap the tests do not pin down.

```
$ frc/frc test tests/cover_test.fahr --coverage
coverage: the tests caught 4 of 4 planted changes
```

**`frc doc`** makes a Markdown API reference from a source or an interface (`.ifahr`): each function with its signature as it is
written and the `requires`, `ensures`, `invariant` and `decreases` clauses that stand in its header — the machine-checked contract,
the part of the reference frc can vouch for — and each struct, global, `@LABEL`, host capability and import. It reads the file for
how it is written first, so it refuses what `frc read` refuses. `-o` writes to a file, `--json` writes one object a declaration, and
`frc doc FOLDER` (or `frc doc` alone) documents every `.fahr` and `.ifahr` under the folder or the project.

A `///` block right above a declaration, or `//!` for the file, is a **doc-comment**: `frc doc` reads it as that declaration's
description and puts it above the signature. Comments are not in frc's tree, so `frc doc` reads them from the source, by line
adjacency — a doc-comment is an ordinary `//` comment to the rest of the toolchain. `--no-doc` leaves them out, for a reference of
signatures and contracts alone.

**The standard library,** the modules in [`lib`](lib) that come with frc, is documented this way: its reference is in
[`docs/lib`](../docs/lib/README.md), made from each module's interface by [`lib/docs.sh`](lib/docs.sh), and its tests are the
`*_test.fahr` files beside the modules, which the tests run with `frc test frc/lib`.

| File | What it does |
|---|---|
| [`test.sh`](test.sh) | `frc test`: finds the tests, builds and runs each, reports them, and `--coverage` plants changes and counts the ones the tests catch |
| [`doc.awk`](doc.awk) | `frc doc`: reads a source file and writes its API reference, in Markdown or as JSON |
| [`doc.sh`](doc.sh) | `frc doc`: validates the file with `frc read`, then runs `doc.awk`, for a file or a whole folder |

## Bindings

**`frc bind`** writes the glue for calling a module's functions from C as typed C functions, as
[the design](../docs/design/bindings.md) says. The functions bound are those the module's `.ifahr` declares, or those `--export` names.

```
$ frc/frc bind calc.fahr -o out
frc bind: calc.h, calc.c, fahr_rt.h, fahr_rt.c and calc.bind.json in out
```

```c
calc_module *m;
fahr_options opts = fahr_defaults();
calc_open(&opts, &m);
int64_t r;
fahr_status s = calc_add(m, 2, 3, &r);   // FAHR_OK, r == 5
```

- **How a call goes in.** frc bind adds a bind form to a copy of the file, next to it so that `fahr.config` and imports still resolve:
  a host call on the bind capability, 32, and for each function one that decodes its arguments, checks each against its type's range
  and the function's `requires`, calls it and answers, and a `main` that asks which export to run. It builds that, and adds the bind
  entry after the program's start: the start without its setup, which runs that `main` again. A call sets the instance's `pc` to the
  bind entry, its fuel and its status, and runs it. The arguments and the result cross by `hostio`, so the host never writes into the
  instance's memory to make a call: the bind form asks for them, as how many bytes there are and then the arguments, reads them with
  a cursor, and puts its answer together in a buffer of its own.
- **A `str` or a `T[]` is made by frc itself.** Fahr has no way to make either from bytes, so frc, given the `K` option, which frc bind
  asks for, knows two built-ins in the bind form's own functions, those named `fahr_bind_...`: `fahr_bind_text(buf, at, n)`, a `str`
  of the `n` bytes of `buf` from `at`, and `fahr_bind_view(a, n)`, the array `a` lent to a `T[]` parameter as long as `n`. Both keep
  to their array even if they are given too much. The bind form checks a `str`'s bytes are UTF-8 before it makes one.
- **The codes.** `main` halts with 0 when there was no export to run, which is how `open` ends the program's start, 1 when it answered,
  and 3 when the export's number is not one of its own. Any other code is the program ending, as 126 for an assertive number that does
  not fit.
- **One instance, many calls.** `NAME_open` makes the instance and runs the program's start once, so a module's globals keep their
  values from one call to the next. `NAME_reset` puts it back as it was after `open`.
- **Every way a call ends** is a `fahr_status`, with what else there is to say in `NAME_error`: `FAHR_REFUSED` and which argument (the
  number of arguments, for a `requires`), `FAHR_UNDEFINED`, `FAHR_OUT_OF_FUEL`, which `NAME_resume` goes on from, `FAHR_NO_CAPABILITY`
  and which, `FAHR_TRAP`, `FAHR_ENDED` and its code, `FAHR_BUSY` from inside a host handler, and `FAHR_CLOSED` and `FAHR_STALE` for a
  module closed, or opened before `fahr_clear`.
- **Capabilities** are granted by number with `fahr_grant`, and none is granted otherwise. The header lists those the module asks for.
- **The bytes layer,** `fahr_call`, takes the export's number and its arguments encoded, eight bytes a word, little-endian, and a
  `str`'s bytes after its length, as `NAME.bind.json` says; the languages that are not C will sit on it.
- **What crosses so far:** integers of 8 to 64 bits, in any mode and with or without a range; `bool`; `f64`; `str`, read or copied,
  and as a result; arrays of the numbers, `T[N]` read, copied or lent to `edit`, and `T[]` read or lent to `edit`; structs, enums,
  `option<T>` and `result<T, E>`, read or copied, and as a result; and a `void` result.
  - A `str` is a pointer and a length in C, `const char *s, size_t s_len`, and can hold a 0; one that is not UTF-8 is refused. A `str`
    given back is a `fahr_str`, its bytes with a 0 after them in memory the glue allocated, which `fahr_free` frees. One longer than
    the call's I/O, 64 KiB less the answer's head, is `FAHR_TOO_LARGE`.
  - A `T[N]` is a C pointer to its `N` elements, and a `T[]` a pointer and a count, `const` unless it is lent to `edit`. Each crosses
    as its count and then each element; the bind entry refuses a wrong count or an element out of its type.
  - An array lent to `edit` comes back after the result, and the glue writes it over the caller's only when the call ends with
    `FAHR_OK`; a `panic` element that is `Undefined` after the call makes it `FAHR_UNDEFINED`.
  - A struct, an enum, an option or a result is a C type the header declares, passed by a `const` pointer and given back through
    `out`. For `PREFIX`: a struct `S` is `PREFIX_S`, with its fields as the struct has them, a `T[N]` field a C array and a `str`
    field a `fahr_str`; an enum `E` with no payload is a C `enum PREFIX_E` with `PREFIX_E_case` constants, and one with a payload is
    `PREFIX_E`, its case in `which` (a `PREFIX_E_case`) and each case's fields in `as.case`; `option<T>` is `PREFIX_option_T`, `some`
    and `value`; `result<T, E>` is `PREFIX_result_T_E`, `ok` and `as.ok` or `as.err`. A type's part of a name is `i64`, `u8`, `bool`,
    `f64`, `str`, the struct's or the enum's own, `i64x3` for `i64[3]`, or the option's or the result's own, as `option_i64`. One that
    has a `str` in it has `PREFIX_NAME_free`, which frees the `str` in one a call gave back.
  - An enum's C constants are the numbers the source gives its cases, `PREFIX_Http_ok` 200 for `ok = 200`, and a case with none is
    its place from 0. The glue turns them into places and back, as only the place crosses; an enum two of whose cases would have
    one constant is refused.
  - Each crosses as the [encoding](../docs/design/bindings.md#14-the-encoding) says: a struct field by field, in the order it is
    written; an enum, an option or a result as its case's place from 0 (`some` and `ok` are 0) and then that case's fields. The bind
    entry refuses a case that is not one of them, and checks each field as it would an argument; a `panic` field that is `Undefined`
    in a result makes it `FAHR_UNDEFINED`. A value that is not one of the C enum's constants, on the way in, is `FAHR_BAD_INPUT`.
  - frc bind makes a struct by clearing it and setting its fields, so it refuses a struct that cannot be cleared: one with a range
    that leaves 0 out, or with an enum in it. An array in an enum's case and an array of `str` or of arrays inside one of these are
    refused too.
  - A call's arguments take 4088 bytes at most, so a `T[]` has 510 elements at most; past that it is `FAHR_TOO_LARGE`. More input
    than the arguments take is `FAHR_BAD_INPUT`.

  A `str` lent to `edit`, an array of `str`, a range on an array's element, a `requires` about a `T[]`, a struct or an enum lent to
  `edit`, the rest of the design's types, typed host handlers and the other languages are to come, and anything else is refused,
  with why.

`fahr_rt.c` is built against nanoFahr's `hol/vm/rt/nf_vm.h` and linked with its `build/libnfvm.a`, which `make lib` there builds.
Nothing frc bind writes is proved: it is marshalling, outside the trusted base, and a bug in it cannot let the instance out.

| File | What it does |
|---|---|
| [`bind.sh`](bind.sh) | `frc bind`: chooses the functions, writes the bind form, builds it, adds the bind entry, and reads the bytecode out |
| [`bind.awk`](bind.awk) | The bind form in Fahr, the C header and source, and the manifest, from the functions' signatures |
| [`bind_types.awk`](bind_types.awk) | The types, read from frc's signature table (`frc sigs` of the module), and the code for each struct, enum, option and result: its Fahr reader and writer, its C type and codec, and its manifest record |
| [`bind/fahr_rt.h`](bind/fahr_rt.h), [`bind/fahr_rt.c`](bind/fahr_rt.c) | The runtime every bound module shares: the lock, the instance, the calls and the host |

## Separate compilation

A library is one or more `.fahr` files with a `.ifahr` next to each, its **interface**: the names it makes public, written as declarations with no body — `struct Shape { panic i64 w; panic i64 h; }` and `ngc panic i64 area(read Shape s);`. The library is checked and proved on its own, and a program that uses it needs only the interface. [`examples/modules`](../examples/modules) is a library, its interface, and a program that imports it.

- **A program imports a module.** `import geometry { area, Shape };` brings those names into scope; `import geometry;` lets them be named `geometry.area` and `geometry.Shape`. The program sees only the names the interface declares — nothing else the library defines.
- **A library conforms to its interface.** Every name the interface declares must be defined in the library, with the same type; a function's parameters, their ways of being passed and its result all have to match. A name the library defines but the interface leaves out is private to it.
- **Each name is public only where it is declared public.** A `@LABEL` is local unless the interface declares it.
- **A library has one identity,** the real path of its `.ifahr`. So the same library imported twice, under any names, is refused, and the order of imports never matters.

frc itself reads one source and writes to standard output, with no files of its own, so the launcher does the linking. `frc sigs` turns a `.ifahr` into a compact table of its signatures, and a `.fahr` that checks into one of its structs, enums and functions, which frc bind reads; `frc imports` lists the modules a file imports. For a check, the launcher finds each imported module's `.ifahr` under the project folder (a dot in the name is a folder), turns it and any sibling `.ifahr` into tables, and gives them to frc ahead of the source, each tagged as a module the file uses or as the interface the file is checked against. An imported function is trusted at its declared signature; final code is still written for the whole program at once.

An `.ifahr` may import other modules and name their structs and enums: their tables are made first and given to frc with it, and its own table names those types in full, `geo.shapes.Shape`. A module's labels, the `@NAME (value)` lines of its `.ifahr`, go to frc in a section of their own, and are kept apart until an import brings one in with `@NAME` in its braces; it is then used as `NAME` or `module.NAME`, and a label the module does not have is refused. A call written through an import's `as` name or its full name, `sh.kind(s)` or `geo.shapes.kind(s)`, is made one name before the source is parsed, as is a type written through a dotted module's full name, `geo.solid.cube.Cube`.

**A build compiles the modules with the program.** For `asm` and `build`, and so for `frc bind`, the launcher checks the program as a check would, then checks each module it imports, and each module those import, on its own against its `.ifahr`, and puts each one's source, the `.fahr` beside that `.ifahr`, after the program's, those a module imports before it. frc makes one program of them before it parses anything ([`units.mfahr`](units.mfahr)): a module's own top-level names become `module.name` wherever it uses them, so a private `helper` in two modules, or in a module and the program, stays two; each unit's imports turn the names it brings in into those same `module.name`s, `alias.x` and `module.x` included; and the imports go. The modules' tokens come before the program's, as a name is known only after it is declared, and every place in the program's source is where it was. The whole program is compiled under the program's own `fahr.config`: whether each module should keep its own, as its own check does, is still open. A module needs its `.fahr` beside its `.ifahr`.

**What an interface's signatures can hold:** the plain types (integers, floats, `bool`, `str`, arrays, structs and enums), and a `list<T>`, a `map<K, V>` or a function value `R fn(P)` whose types are plain, any of them as the `T` and `E` of an `option` or a `result`. A list of lists, or a list of options, is refused at its declaration in the interface.

**A generic function in an interface** is declared as in a program, with no body: `ngc T pick<T>(T a, T b, bool c);`. Its table records its type parameters and its signature with each of them in its place. A program that imports it gets a copy for each list of types it calls it with, written or found from the arguments as for a generic of its own, and checks that copy at its signature; a build compiles the library's body for those types. The library's generic of that name must have as many type parameters, in the same places.

Not yet: a generic type or a generic enum in an interface, a bound on a type parameter of a generic function in an interface, a list, a map or a function value of anything but plain types, calling a qualified name as `geometry.area(s)` (import the name in braces to call it), importing a `@LABEL`, a module name of more than one segment at a use site, and naming library folders with `modules` in `fahr.config`.

| File | What it does |
|---|---|
| [`units.mfahr`](units.mfahr) | Whole-program builds: the imported modules' sources after the program's, made one program by their names before it is parsed |
| [`modules.mfahr`](modules.mfahr) | Interfaces and imports: the `sigs` and `imports` commands, reading the signature tables the launcher feeds in, binding imported names, and checking a library against its interface |

## The code it writes

The registers, the calls and the way a program is packed are [`mfc`'s](https://github.com/PUtils/microFahr), so a Fahr program runs on the same runner.

- **Where values are.** In a register a number is a whole word, and `Undefined` is the lowest one. In memory each type has its own size, and its own lowest number is
  `Undefined`. A struct's fields are in the order they are written.
  A struct literal, `Point { x: 1, y: 2 }`, works its values out in the order written, each into a register or a place of its own, and then puts them in a place of the
  frame, cleared first, at their fields. Not yet: a list, a map or a handle as a field's value in one, and a struct literal in HOL4's form.
- **Each step in its own mode,** as [the definition](../hol/fahrScript.sml) has it. Where frc proved that a number fits, there is no check. `panic` on `i64` is one
  instruction of nanoFahr's. For `clamp`, `assertive`, and ranges that wrap, arithmetic on 64 bits gives the exact result in 128, and a routine puts that in the type.
- **No check on an index or a divisor,** since each is proved. If frc were wrong there, the program could read or write another of its own variables, and not leave the sandbox.
- **Variables and numbers in registers.** The variables, numbers and addresses that a function uses most are kept in the registers it has no other use for. A use in a loop counts as
  8, and in a loop inside it as 64. frc goes through each function until what is kept and what is free agree. Around a call, what is kept is put away.
- **Sums.** Arithmetic on variables where nothing can go past the ends is only a sum, so `((y + 1) * 2 + row - 2) * 1280` is `y * 2560 + row * 1280`. The numbers in an index, as in
  `heat[y + 1][x - 1]`, go into the instruction that reads it, so five neighbours need one address.
- **Comparisons** and the jumps after them are one or two instructions, as `x <= 5` is `x < 6`.
- **The stack is as large as it has to be,** worked out from the calls, and from how deep recursion can go.
- **Not decided yet:** a `wassertive` number wraps and says nothing, and an `assertive` one that does not fit ends the program with code 126, saying nothing.
- **Bits.** `&&`, `||`, `^`, `~`, `<<`, `>>`, `<<|` and `|>>` work on the bits of the type, and `implies` and `iff` on bools. A shift or rotate has to be by less
  than the width, and so does `n` in `x#n`, which frc has to see from a test or a constant. `x##n` wraps `n`. `x#n = v` writes `x with #n = v` back.
- **`i4` and `u4`** are a byte each on their own, and two to a byte in an array, the first in the low half. One in an array has no address, so it is not lent.
- **`i128` to `u256`** are kept in memory, the low word first, and in a register as their address, as a struct is. Arithmetic is exact: both sides are
  made into nine words, which hold any sum, difference or product, and a routine puts the result in the type by its mode. Division goes bit by bit. A shift's
  amount or a bit's number of one of these types is used by its low word, as it is proved to be inside the type.
- **`str`** is a length word and then the UTF-8 bytes, in room that frc works out from the whole program: each variable, parameter, result and part of an expression
  has the most bytes it can hold, and a read of a local counts only what was put in it before, so `s = s + "!"` is fine. What grows in a loop without a bound is refused.
  Every `str` in an array or a struct has the same room, so a program has one size for all of them. `keep()` copies; a function that writes a `str` it is given works on
  its own copy, unless it is lent to edit. The methods are a library written in microFahr, [`lib/str.mfahr`](lib/str.mfahr), whose code is put in frc by
  [`lib/make.py`](lib/make.py), and only what a program uses goes in it. Case and white space are Unicode's, from one table. A template, `` `${a} and ${b}` ``, is read as
  `("" + (a).toStr() + " and " + (b).toStr() + "")`. `s.split(sep)` makes a new list, a node for each piece, each with the room of a `str` in a
  struct; `xs.join(sep)` takes an array, whose length bounds the result's room, and not yet a list. `str out = "" most N;` has room for
  `N` bytes in place of the bound worked out for it; a value put there that could be longer is tested first, and when it does not fit the
  variable keeps what it had and its `else` runs. `c"..."` fills an `i8` array with its bytes and a 0,
  which the array has to have room for, and 0 in the rest. `for (T x in e)` walks an array, or the code points of a `str`, and `for (edit T x in e)` writes the
  elements where they are.
- **`switch`** works its value out once and keeps it in the frame, then tries each case's values in turn, and jumps to the body of the first that holds, or to
  `default`. The bodies follow each other, so `fallthrough;` is a jump to the next one, and after the last to the end. A switch that gives a value, as all of what a
  variable is given or of what `ret` gives, leaves each arm's value in the same place. frc proves each case from what was known before the switch, but for what the
  switch writes, and does not yet use which case holds.
- **`enum`** is kept as a struct is: its tag first, as small as the number of cases allows, and then the payload of any case, where the most aligned of
  them can be. Each case is a struct of its payload, and a field with no name is `value`. A case is written short, `circle(2)`, where the value goes to its enum,
  or where only one enum has it, and `Shape.circle(2)` otherwise. `match` tries each arm's tag in turn, and the case inside it, then gives its name the address of
  the payload, which can be read and not written, and tries the guard. Every case has to be named in an arm without a guard. A match that gives a value works as a
  switch does. `c as T` gives the number of a case of an enum whose cases hold nothing, or `Undefined` for a case with none, and a `switch` on such an
  enum compares tags. Not yet: generic enums of a program's own, and a str in a case of one.
- **`option<T>`** and **`result<T, E>`** are enums that frc makes once for each set of types: `some` and `none`, `ok` and `err`. `x?` tests the tag: on
  `none` or `err` the function gives back its own `none`, or an `err` with the same value, and otherwise `x?` is what is in `some` or `ok`. A function that
  uses `?` gives an `option` for an `option`, and a `result` with the same error type for a `result`. All the str inside cases and structs share one length, so
  a str taken out of one and put back in a longer one is refused.
- **`throw`, `try` and `catch`.** `throw Undefined;` is caught by `catch (Undefined)`, which names nothing, and said as `throws(Undefined)`. One word in memory says which type was thrown, or 0, and the value is after it, in room for the largest type thrown.
  A `throw`, and a `?` on an `err`, go straight to the nearest `catch` of the type in the same function, if there is one. Otherwise `throw` writes the word and
  the value and leaves the function, and each call to a function that `throws` tests the word after it: to a `catch` here, or on out. Every type that can be
  thrown has to be caught or said in `throws( )`, and `main` throws nothing. A number thrown goes as the first integer type a `catch` or `throws( )` has.
  frc proves each `catch`, and what comes after the `try`, from what was known before it, but for what the `try` writes.
- **A call's fallback,** `f(x){v}`, gives what is in the `ok` or `some` the call gives, or `v` for an `err` or a `none`, and for a call that can give
  `Undefined`, `v` in its place. A type in front of `v` is the call's own. `f(x){err v}` makes an `option` a `result`, with the `err` `v` for a `none`. Not yet:
  a fallback on a call that throws, or to a function with contracts.
- **Methods.** `impl T { ... }` gives a struct or an enum of the program's own its methods, whose first parameter is `self`, `read self` or `edit self`. Before
  anything is checked, `x.f(a)` becomes `f(x, a)` in the tree, for each name some `impl` has, and the function is found by the type of `x`, so two types can each
  have a method of a name. From there a method is a function. `trait` is a list of headers, and `impl Trait for T` has to give each one, with `T` for `self`.
  A trait is only that for now. Not yet: a method's value that is not in a variable given to `read self`, a trait with type parameters, and `T.f(x)`.
- **Generics.** `struct Pair<A, B>` and `T max<T>(T a, T b)` are copied once for each list of types they are used with, and each copy is checked and
  compiled as if it were written out. A call's types are written, as `max<i64>(a, b)`, or come from its arguments: a parameter of type `T`, `T[]`,
  `G<T, U>`, `R fn(T)`, `option<T>` or `result<T, E>` gives them. A bound, as `T : Shape + Named`, refuses a type with no `impl` of the trait at the use. As frc has no recursion, a body that calls
  a copy not made yet is checked again once it is made. In a copy, `x is Undefined` for a type that has no `Undefined` is `false`, where in other code it
  is refused. Not yet: generic enums and traits, a generic method, an array as a type's argument, and
  generics in HOL4's form.
- **`list<T>`** is three words where its variable is: its first node, its last, and how many there are. A node is the next one, the one before, and the element. Nodes
  are taken from 16 MB after the globals, which a program has only if it uses a list, and one that is let go is kept for the next node of its size. A program that
  runs out ends with 125, saying nothing, which is not decided yet. A list starts as `[a, b]` or `[]`. `push`, `pushFront` and `clear` change it, `insert(i, v)`
  gives `false` and changes nothing if `i` is past the end, and `pop`, `popFront`, `remove(i)` and `get(i)` give an `option`. Each method is a function frc makes
  for each list type, so its arguments are checked and proved as any call's are, and its code is written where it is called. `for (T x in xs)` walks the nodes,
  and nothing in the loop may change how many there are: a call that could, or that is given `xs` to edit, is refused. A generic parameter `list<T>` gives `T`
  its type. A list in a block lets its nodes go when the code leaves the block, as an arena is reset, and a global list keeps them. A list is a value: given by
  value, given back, put in another with `=` or started from another, it is a copy with nodes of its own, and a call's list moves instead. A call that gives
  one back is the value of a declaration, of `=` or of `ret`. A `str` in a node is kept as one in a struct is. A list or a map can be in a struct, an array or another list or map, and is copied and let go
  with what holds it: frc writes a routine for each such type that lets its nodes go, and one that copies them. Not yet: reading such an element out as a
  copy, by `get`, `pop`, `popFront`, `remove` or `for` without `edit`, and lists in HOL4's form.
- **`map<K,V>`** is five words: a list's three, its table of buckets, and the log2 of how many there are. An entry is linked in the order it was put in, so
  `for (K k, V v in m)` walks them in that order, and is in its bucket's chain too. A key is hashed with SipHash-1-3: a word as its eight bytes, and a `str`, which is kept in the entry after the value, as its bytes, and then found by its
  bytes too, and the table starts with 8 buckets and
  doubles when there are more entries than buckets. Entries and tables come from the same memory as a list's nodes. A map starts as `{ k: v, ... }`, or `= 0`
  for none. `for (edit K k, V v in m)` changes each value where it is, and the keys are copies. `set(k, v)` puts a value in or replaces it, `get(k)` and `remove(k)` give an `option`, and `has(k)` a `bool`. A generic parameter `map<K, V>`
  gives `K` and `V` their types. A map lets its entries and table go, and is copied, as a list is. SipHash is keyed from a seed the host writes at the start through its `entropy` capability, so bucketing differs between runs while the order above does not; `seed N all` in `fahr.config` fixes the seed instead. Not yet:
  keys that are not integers of 64 bits or less, `bool` or `str`, and maps in HOL4's form.
- **`hash(x, method)`** feeds a state in the frame the value's bytes: an integer's as it is kept, the low byte first, an `i4` or `u4` as a byte, a `bool` as one, a
  float its bits, a `str` its bytes, and inside an array, a struct, a list or a case its length in 8 bytes first. An array or a list is its elements in order, a struct
  its fields, and an enum its case's number in the order the cases are written, as a byte, and then its fields; `none` is 0 and `some` 1. A value with parts is fed
  by a routine for its type. `crc32` is zlib's and gives `u32`, `fnv1a` is the 64-bit FNV-1a and `siphash` SipHash-2-4 with a key of 0, each `u64`, and
  `sha256` gives `u256`, its digest's first byte the highest. Not yet: `xxh3`, `blake3`, a hash in HOL4's form, and a map, a pointer, a channel, a thread or a
  function to hash.
- **`decode(raw, e){fallback}` and `encode(s, e)`** are routines in nanoFahr assembly that keep their state in the frame. decode writes into a new `str` with room for
  each byte as three, or as the fallback, and encode writes the bytes into a place of their own and then makes a node for each, or gives `none`. The WHATWG
  decoders' errors are each the fallback. The tables of the single-byte encodings are in [`codectab.mfahr`](codectab.mfahr), which [`codec.py`](codec.py) writes from
  the standard's `indexes.json`, and a program has those it uses after the Unicode tables. Not yet: decode of a list or of an array whose length is not known
  there, a fallback on encode, the multi-byte Chinese, Japanese and Korean encodings, and both in HOL4's form.
- **Threads.** `chan<T> c = channel(n)` makes a channel that holds `n` values, and `channel()` one that holds none, so a send waits until its value is
  received. `c.send(v)` waits for room and `c.recv()` for a value. `thread<T> w = spawn f(...)` starts a thread, or `spawn f(...);` one that is not kept,
  and `join(w)` waits for it to end and gives `result<T, i64>`. For now every thread runs in the one machine, and a thread runs until it waits, when the
  next in a ring goes on. A receive always waits, and nothing can ask whether a value is there, so the output never depends on the order threads run in.
  A thread is given only integers, `bool`, floats, channels and threads, by value, and nothing it calls may use a global, so it shares nothing but its
  channels. Channels and threads are blocks in the same memory as a list's nodes, and a thread's stack is the rest of its block, as big as its function needs.
  When every thread waits, none can go on, and the program ends with 124, saying nothing, which is not decided yet. When `main` ends, so does the program.
  Not yet: a thread's own machine, protocols and `c.other()`, sending what is not a word, `share()`, a capacity that is not written there, `spawn` with a
  closure or of a function that throws or is generic, a channel or thread in a struct, an array, a global or given back, `join` giving an `err`, as a panic in
  a thread ends the whole program, letting a thread's memory go, and threads in HOL4's form.
- **`async` and `await`.** A call to an `async` function gives a `future<T>`, kept as `future<T> x = f(...)` or awaited straight away, `await f(...)`.
  The call only puts the future in the queue of its thread. Each `await` runs that queue, the oldest future first, on a stack of the future's own, and then
  takes the value, so nothing runs a future but an await and the output is the same every time. `await all(x, y)` awaits them in the order written and gives
  an array of their values. A future is kept only in a variable of the function that makes it, which awaits it once, in the block it was made in, and one
  never awaited is a compile error. What `wait async` throws comes out where its future is awaited; what `err async` throws, at the next await of anything in
  the function that made it, and again at its own await. An async function that throws says one of the two, and one that does not says neither. Not yet:
  futures of what is not a word, an async function given more than words or throwing what is not a word, an async method, `race` and `select`, `nondet`,
  `sleep`, and I/O that waits, such as `readFileAsync`.
- **Pointers.** `T *` and `ptr<T>` are a word: an address, and from bit 48 the generation of the block it is in. `&x` and `pointer_to(x)` take the address
  of a global or a part of one, whose generation is 0 and which is always alive. `alloc<T>(n)` gives a `T[] *` of `n` elements, or `Undefined` when there is
  no room, and `alloc<T>(n, a)` puts the block in arena `a`. `free(p)` lets a block go, and raises its generation, so every copy of a pointer to it is dead;
  `a.reset()` lets all of an arena's blocks go. An arena is a global, or a variable of a block, which is reset when the code leaves the block by its
  end, `break`, `continue`, `fallthrough` or a way out of the function, or a parameter lent with `edit`. `p == q` and `p != q` say whether two live
  pointers point at the same place; there is no `<`, as addresses are not visible. `pin(p)` and `unpin(p)` mark a block that is not to be moved, and
  `scatter()` gives 1 less the largest free block over all that is free, as an `f64`. `defrag()` slides blocks down over the free ones, and
  `defrag(a)` only those of arena `a`. A block that a word outside the blocks points at stays where it is, as does a pinned one. Each block keeps the
  type of its elements, and for each type alloc is given frc writes where its pointers are, so every pointer in a block to one that moves is changed to
  where it went. Above 64 pointers in an element, or a pointer in an enum, what the block points at stays where it is instead. What moves gets a
  generation above any before it, so a dead pointer stays dead. A function that lends something, or calls one that could defrag, does not. Blocks of `i4` and `u4` hold two elements in a byte. A pointer is followed only from a variable, as `p.x`, `p[i]`, `p.len`, `*p` and `*p = v`, and frc has to
  prove it alive there: tested with `is Undefined`, or made by `alloc` or `&` and not passed by a call since, as a call could free it. Indexes are proved
  inside `p.len` the same way as an array's. A `T[] *` goes to a `T *` only when it has an element. Blocks are powers of two from 64 bytes, in a region
  of their own with a list of each size; when there is no room, the free ones next to each other are merged, and a bit for each 32 bytes says where a
  block starts, so a pointer into a merged block is dead too.
- **`gc`.** In a `gc` function `alloc` gives a block that is collected, and `free` and `reset` are refused. When alloc finds no room, it marks every `gc`
  block that a word points at, from the globals, the nodes of lists, the stack in use and every other block, and lets the rest go. A word points at a
  block only if it has the block's address and generation and the bit says a block starts there; the registers are put away first, as around a call.
  Threads take turns in one machine, so a thread can collect while the others wait; then the first stack is scanned from its top to where it is in use, or all of it from a thread, and the stacks of the
  others are in the nodes of lists. An arena of a block is reset when the code leaves the block, by its end, `break`, `continue`, `goto`, `ret` or a
  throw to a `catch` outside it; a `goto` into an arena's block past where it starts is refused. Not yet: an arena in a struct or given back, a pointer
  to a list, a map or a handle, which waits for lists in globals and structs, and pointers in HOL4's form, so a function that uses one is not proved.
- **Sort.** `sort`, `sortDesc`, `sortStable` and `sortBy` sort an array or a `list<T>` in place, and `sorted`, `sortedStable` and `sortedBy` give a copy as
  the value of a declaration. After what is sorted come, in any order, a method, `desc`, `stable` and `by:` a field of a struct or a function
  `bool f(read T a, read T b)`, true when `a` comes before `b`. frc writes a routine for each kind of sort a program has. An array is sorted in place by
  `bubble`, `insert`, `select` or `quick`, and `sort(xs)` picks `insert` for 16 elements or fewer and `quick` for more, or `insert` when it is to be stable.
  A stable `select` moves the first of those left down one place at a time. A list is sorted by a merge sort that relinks its nodes, which is stable, whatever
  method is named. A `str` is ordered by its bytes. A key that does not fit the method, such as `count` without a range type, is refused. `merge`,
  `radix` (a counting pass for each byte of the key), `count`, `bucket` (a counting pass into a bucket for each element, then `insert`) and a stable
  `quick` (each part copied out before, the same as and after its pivot, in order) take memory as long as the array, and a table. For an array whose
  length frc knows it is in the frame, up to 1 MB, so frc's count of the stack says it is there; otherwise it comes from `alloc`, and when there is none
  the sort throws `Undefined`, caught by `catch (Undefined)`. Not yet: sorting by a function that throws or requires something.
- **An array written out,** `[a, b, c]`, is the value of a declaration, of `=` or of `ret`, and has as many elements as the array. It is put together in the
  frame before the statement. Not yet: one anywhere else, and one inside another.
- **What a host gives back.** An integer, an `f64` or a `bool` is the word the host answers with. A `str`, a fixed array, a plain struct or enum, an
  `option` or a `result` comes back encoded as [the bindings](../docs/design/bindings.md#14-the-encoding) encode it, in an area of 4088 bytes the call
  lends the host for its output, so such a host takes no `edit` parameter of its own. frc reads it with a cursor and checks each length against what the
  host wrote and the room, each `str` is UTF-8, each number fits its type and range, each case number names a case, and that nothing is left over. An
  answer that is wrong halts the program with exit code 123, a host's fault the program cannot catch. The checks are code frc writes at the call, from
  the type, with the UTF-8 routine next to `N_COPY`, and are not proved. A `str` in an array, a struct or a payload has the room every such
  `str` has, which such a host makes 4088 bytes, so each of them then takes 4096 bytes in that program. Not yet: `f32`, `i128` to `u256`, `i4` and `u4` arrays, a `T[]`, a list, a map and a handle.
- **`assert c;`** is tested while the program runs, and one that does not hold stops it with 126, as `assertive` does. frc proves what comes after
  it from `c`.
- **`bitSize(x)`, `byteSize(x)` and `byteBits()`** are numbers frc works out, for a value of an integer, a `bool`, or an array of them, packed as it
  is kept. Not yet: a type in the parentheses, which the grammar has no form for, and the size of a struct, an enum or a `str`.
- **`x as bits T`** reads the bits of an integer, a float, or an array of them as another integer or float of the same `bitSize`, with the sign or zeros above them. An
  array reads in the machine's byte order, so `u8[4] as bits u32` is the four bytes least-significant first. A `panic` type can get its reserved value, which has to be
  proved away before use. Not yet: a struct, and reading into an array.
- **`f32` and `f64`** use nanoFahr's float instructions. An `f32` is worked out in `f64` and rounded once to `f32`, which gives the same for `+`, `-`, `*` and `/`.
  A float written in the program is its digits as a whole number, times or over a power of ten, both held exactly, so the one operation rounds it once. Up to
  2^53 and 10^22 for `f64`, and 2^24 and 10^10 for `f32`. An integer as `f32` keeps the bits under 2^11 as one, so it is rounded once too, and a
  `panic` integer's `Undefined` is NaN. `round(x, way)` takes the whole part with `ftoi`, the fraction exactly, and adds or takes one by the way; a NaN, or what
  `i64` cannot hold, is `Undefined`. `%` is C's `fmod`, exact, as musl works it out on the bits as whole numbers. A float is not refined by what the program tests. `round` gives what it goes to, when it is the whole value: a float, whole and with the sign of 0 kept, or an integer of 64 bits or fewer in any mode, where NaN is 0 in `clamp` and `modulo`, an infinity is the end it is past in `clamp` and 0 in `modulo`, and a float past 2^63, whole already, is wrapped or clamped exactly. Elsewhere it is `panic i64`. Not yet: `f16` and the other widths, and
  a float written with more digits than these.
- **`over(x, mode);`** gives a variable, a field such as `over(p.x, modulo)`, or every integer in an array, another mode in the code written from
  there to the end of its block, and the declared one again after it. A field over reaches that field of that variable alone. Not yet: a whole `lazy struct`.
- **`goto name;`** jumps to `name:` anywhere in the function. A loop's name is a label too, so `goto` to it starts the loop over, a `for` with its
  first statement. One back says `unbound`, or `decreases` and what gets smaller, which frc does not prove yet. frc knows nothing at a label of what the function writes.
- **`reverse(key) { }`** is checked: the key has to be one of the [providers](../docs/reverse.md#2-what-the-parentheses-take), a literal key, 64 hex digits, is a warning that
  cannot be turned off, and any other provider can throw `Undefined`. A function used only inside a block goes with it, and frc says when one
  used inside stays plain, because it is used outside too or as a value. With a key written in the program, `frc asm` marks each block and
  each such function between labels, with a `.keyslot` for each block and a `.reverse` for each stretch of instructions under a key, and nfas encrypts
  them. `frc build` stops there, since no runner decrypts code yet, and a key from a provider waits for nfas to take one. `reverse { }` in
  fahr.config covers whole files the same way, and checks that the build has a key file for each key that comes only at run time.
- **Not yet:** an index of `i128` to `u256`, a range or an array length past 2 to the 61, lending one `i4` or `u4` of an array or a host an array of them or of
  `i128` to `u256`, `with` on a number that has a range, a `main` with parameters or one that gives back `i128` to `u256`, and lending a host a `bool` to edit.

| File | What it does |
|---|---|
| [`emit.mfahr`](emit.mfahr) | Single instructions, where things are in memory, the routines that some operations call, and the debug-info markers |
| [`gen.mfahr`](gen.mfahr) | Expressions, places and calls |
| [`wide.mfahr`](wide.mfahr) | `i128` to `u256`: their arithmetic, bits and casts, and the routines for them |
| [`code.mfahr`](code.mfahr) | Statements, functions and the whole program. It is gone through twice: first to see how much room everything takes, then to write it |
| [`nfdbg.awk`](nfdbg.awk) | Turns the markers `build -g` leaves in the assembly into the `.nfdbg` sidecar |
| [`strs.mfahr`](strs.mfahr) | `str`: text in quotes, the methods' types, what has to be proved of them, `keep()`, and how long each `str` can be |
| [`strgen.mfahr`](strgen.mfahr) | The code for `str`, and the calls to the library |
| [`hostgen.mfahr`](hostgen.mfahr) | What a host gives back when it is more than a word: read from its answer, checked and laid out, and the UTF-8 routine |
| [`lists.mfahr`](lists.mfahr) | `list<T>`: its type, its methods, a loop over it, their code, and the routines for its nodes |
| [`maps.mfahr`](maps.mfahr) | `map<K,V>`: its type, its methods, a loop over it, their code, SipHash-1-3, and the routines for its table |
| [`hash.mfahr`](hash.mfahr) | `hash(x, method)`: its type, the bytes a value is fed as, the routine for each type with parts, and the routines of each method |
| [`codec.mfahr`](codec.mfahr) | `decode` and `encode`: their types, their code, and the routines of each encoding |
| [`codectab.mfahr`](codectab.mfahr) | The single-byte encodings' tables, as [`codec.py`](codec.py) writes them. Not to be changed by hand |
| [`threads.mfahr`](threads.mfahr) | Channels and threads: their types, `spawn`, `send`, `recv` and `join`, and the routines that run the threads in turn |
| [`futures.mfahr`](futures.mfahr) | `async`, `await` and `future<T>`: the checks, the queue each thread runs at an await, and where what is thrown comes out |
| [`pointers.mfahr`](pointers.mfahr) | Pointers, `alloc`, `free` and arenas: their types, what proves a pointer alive, and the routines that make, free, merge, collect and pack blocks |
| [`strcode.mfahr`](strcode.mfahr) | The library, as `lib/make.py` writes it. Not to be changed by hand |

## Debug info

`frc build FILE -g` also writes `OUT.nfdbg`, the sidecar the [debugger](https://github.com/PUtils/nanoFahr) reads to work at the source
level: which source span each instruction came from, where each function is and over which instructions, and which register or
memory slot holds each named variable. It is a distinct artifact, apart from `check` and `--json`; the debugger runs without it at
the bytecode level, and with it the source level switches on. The format is [`debug/nfdbg-format.md`](https://github.com/PUtils/nanoFahr) in the nanoFahr repository.

- **How.** With `-g`, frc weaves `#@nfdbg` comment lines into the assembly, each right before the instruction it is about. `nfas`
  ignores them, so the program is the same; [`nfdbg.awk`](nfdbg.awk) counts the instructions between them to turn each into a record with the
  right instruction indices, and writes the sidecar next to the program.
- **The call convention frc declares.** nanoFahr has no call stack: `jal rA, t` writes the return index to register `A`. frc returns
  through `r15`, keeps the stack in memory at `r14` growing down, and a function that calls out saves its return index at the start of
  its frame. The sidecar says so in a `frame` record, and the debugger rebuilds the call stack from it.
- **The variables it shows.** A named `i8`..`u64` or `bool`, in its register or its frame slot; a struct as the bytes of its slot; an
  array as its bytes with its element's tag, so its length is those bytes over the element's width; and a `read` or `edit` parameter,
  which keeps an address, as a `ptr` that names what it points at: `ptr:<elem>` for a scalar or struct, and `ptr:<elem>*<count>` for an
  array, with `count` a `?` when only the run knows it. Each tag is one the format already has. A variable lives over the whole
  function, where register allocation keeps it.
- **Catching a stale sidecar.** `target code_len` is the number of instructions, which the debugger checks against the program, and
  `filehash` is a hash of the source, to catch an edit.

## `frc keygen`

`frc keygen N [-o FILE] [--hex]` makes a key for [`reverse(key) { }`](../docs/reverse.md): N bytes, 32 or more, from the system's random
source. Without `--hex` they are written as they are, as nanoFahr's `nfkeygen` writes them, so a key file is its bytes and `file("k.key")` reads
it straight; they never go to a terminal. With `--hex` they are hex digits and a new line, and 32 bytes are the 64 digits a key written in the
program takes. `-o` writes a file that only its owner can read. Making a key is its own step, so a build stays a function of its source and its
key files. [`keygen.sh`](keygen.sh) does it.

## `frc repl`

Fahr is a whole-program language that is checked, proved and compiled: it has no top-level evaluation, every statement lives in a
function, and output goes through a program's own host calls. So `frc repl` keeps the session as source and recompiles it on each
entry, rather than evaluating a line on its own.

```
$ frc/frc repl
fahr> panic i64 x = 21;
fahr> x + x
42
fahr> ngc panic i64 dbl(panic i64 n) { ret n + n; }
fahr> dbl(x)
42
fahr> :quit
```

- **What an entry is.** A top-level **item** — a `struct`, `enum`, `global`, `host` or function, or an `import` — is kept. A
  **statement** (it ends in `;` or `}`), a binding such as `panic i64 x = 3;` included, is kept and becomes part of the session's
  `main`. A bare **expression**, with no trailing `;`, has its value shown. An entry over more than one line is read on until its
  braces balance. Lines that begin with `:` are [commands](#commands).
- **How it runs.** Each entry rebuilds one whole program: a small prelude (the `print` host call and the value-showing helpers),
  the kept items, and a `main` of the kept statements, with the new entry added. frc checks, proves and assembles it the same as
  `frc build`, and nanoFahr runs it in its sandbox. The REPL prints only the output since the last entry: the VM is deterministic,
  so the replayed statements make exactly the output they made before, and that prefix is stripped.
- **What persists.** Items and statements persist and run again on every later entry; this is how a binding keeps its value. Because
  a replayed statement's side effects happen again, `frc repl` is output only for now (capability 1, `print`, which the prelude
  provides); a host call for any other capability is refused. An expression is shown but not kept, so it has no lasting effect.
- **Showing a value.** An integer is shown in decimal (for values within ±10<sup>18</sup>), and a `bool` as `true` or `false`. A
  value of another type cannot be shown yet; call `print` for your own output.
- **Commands.** `:list` shows what is kept, `:drop` forgets the last statement (or item), `:reset` forgets everything, `:type EXPR`
  says how an expression would be shown, `:help` lists these, and `:quit` leaves.
- **It is a launcher tool.** [`repl.sh`](repl.sh) synthesises each program and drives the launcher to read, build and run it;
  nothing here changes what frc or the VM do. Values and a program's output go to standard output, and prompts, `:list` and errors to
  standard error, so a session can be scripted on standard input.

## How it is tested

[`check_frc.py`](../tests/check_frc.py) compares the tree frc makes with the one [`check_grammar.py`](../tests/check_grammar.py) finds, which reads the same rules in a different
way and shows that there is only one reading. It does so for each example in the grammar, each program in [examples](../examples), a list of odd numbers, texts and
signs, and programs made up from the rules at random, some with a token left out, doubled, changed or moved. What the grammar refuses, frc has to refuse. Common
mistakes have a message of their own, and each is checked too, as are 312 small programs about names and types, 63 about proofs, and 103 about contracts and loops, wrong ones and right ones that look wrong, 92 about `fahr.config` and recursion, and 23 about separate compilation, each with the signature tables a project would feed in, as well as the [`examples/modules`](../examples/modules) project checked through the launcher on disk.

**The definition runs what frc prints.** [`programs.py`](../hol/programs.py) has frc print five programs in HOL4's form, and [a theory](../hol/fahrProgramsScript.sml) runs each by the
definition. Life, the fire, `sum_to` and [`shared.fahr`](../tests/shared.fahr) have to give what microFahr's compiler makes of the same source, byte for byte.
[`own.fahr`](../tests/own.fahr) has what only Fahr has, and checks itself. A wrong type, mode or destination would show there.

**What frc takes must never go wrong.** [`check_proofs.py`](../tests/check_proofs.py) makes up programs full of tests, loops, contracts, indexes, and calls that change what was tested. Where frc
refuses a statement, it is taken out, until frc takes the program. The program is then run by the definition, as [`run_hol.py`](../tests/run_hol.py) has it in Python, with values at the
ends of their types, and must never do what the definition has no meaning for. This is a test and not a proof.

**The code does what the definition says.** [`check_code.py`](../tests/check_code.py) compiles each operation, cast and comparison, in each mode, on each integer type and on
ranges, and runs it with numbers at the ends of the types and past them. It does the same with the made-up programs, which print what their functions give back and what is in
their variables, and with [`structs.fahr`](../tests/structs.fahr) and [`kept.fahr`](../tests/kept.fahr), about what is kept in registers. Programs of `str` methods on
characters whose case and white space are not simple, and [`strs.fahr`](../tests/strs.fahr), are run the same way, values hashed by each method are checked against [`hashes.py`](../tests/hashes.py), with [`hash.fahr`](../tests/hash.fahr), bytes decoded and text encoded in each encoding against [`whatwg.py`](../tests/whatwg.py), with [`codec.fahr`](../tests/codec.fahr), and [`each.fahr`](../tests/each.fahr), [`pointers.fahr`](../tests/pointers.fahr), [`gc.fahr`](../tests/gc.fahr) and [`defrag.fahr`](../tests/defrag.fahr) have to print what they should.
`lib/make.py --test` runs the library on thousands of calls and compares each with Python. All has to be what the definition gives, as `run_hol.py` has it. Life, `shared.fahr` and 30 frames of the fire
have to be what `mfc` makes of them. These are tests and not proofs, and nothing relates the code to the definition in HOL4 yet.

**HOL4 proves what is right, and nothing else.** [`check_prove.py`](../tests/check_prove.py) runs `frc prove` on [`prove.fahr`](../tests/prove.fahr) and two examples, where it has to prove
every function, and on [`prove_bad.fahr`](../tests/prove_bad.fahr), whose functions do not do what they say, go past a range, call what they may not or do not end.

**Each message has its own long form.** [`check_reports.py`](../tests/check_reports.py) has each message of the tests above in `reports.txt`, each page it names there, and runs
the long form, `--concise`, `--pedantic`, `report` with its log, and `frc fix` with its fixes and choices on small projects: carets under whole expressions and over lines,
misspelled names and words, every error of a file and of a whole project at once, files with carriage returns or no last newline, and a file that cannot be written.
Each entry of `reports.txt` has a program of its own that gets its message, and its long form has to name the entry's code; the few with none say why. It checks
`--json`, colour and `frc explain` too.

**Versions and the install.** [`check_version.py`](../tests/check_version.py) runs `frc version`, `--short` and `--version` against a
made-up nanoFahr and microFahr, with their colours and what it says of what it cannot find, and `install.sh`, whose link has to run frc
from another folder.

**Updates, on made-up repositories.** [`check_update.py`](../tests/check_update.py) runs `frc update` on clones of made-up origins,
with stand-ins for microFahr's build: what it updates and builds, each reason it leaves a repository as it is, a fetch and a build that
fail, and its flags.

**reverse, before a runner decrypts it.** [`check_reverse.py`](../tests/check_reverse.py) has frc and nfas encrypt programs with nested
blocks, loops, calls and throws, and opens them with nanoFahr's own ChaCha20 and Poly1305 through [`reverse_open.c`](../tests/reverse_open.c):
each region's tag has to verify, the code has to be the plain build's, instruction for instruction, and a tag or key changed by one bit has to be
refused. The plain build has to run and give what it should.

**Errors do not stop frc.** [`fuzz_frc.py`](../tests/fuzz_frc.py) breaks the examples and the test programs at random, by a token taken out, put in twice, swapped
with the next or by a character put in, 300 times, and frc has to end, with 0 or 1, and write only errors, warnings and notes at places in the file. A seed
makes a failure happen again: `python3 tests/fuzz_frc.py 300 SEED`.

**How long a build takes.** [`frc_speed.py`](../tests/frc_speed.py) times `frc build`, best of three, on the examples, `tests/pointers.fahr` and
two made-up programs of about 1,000 and 10,000 lines, and runs the made-up ones, which have to print what they should. It is there to see the
time per line as programs grow.

**microFahr's checker, on microFahr's tests.** [`against_mfc.py`](../tests/against_mfc.py) turns microFahr's 340 or so checker tests and reference examples into Fahr, and frc has to take
what microFahr takes and refuse what it refuses, but for a list of differences that are meant.

**The REPL.** [`check_repl.py`](../tests/check_repl.py) feeds scripted lines to `frc repl` and checks what it shows: a binding kept and used later, a function defined and called, the
output shown entry by entry with the replayed part stripped, an integer's sign and size and a `bool`, a refused redefinition and an undeclared name that leave the session intact, that
`print` is provided and `main` is the REPL's, `:drop` and `:reset`, that a capability past output is refused, and `:type`.

**`frc test` runs its tests.** [`check_test.py`](../tests/check_test.py) runs `frc test` on [`vows_test.fahr`](../tests/vows_test.fahr), whose
`test_` functions all pass, and on [`own.fahr`](../tests/own.fahr) as one test; checks that a failing test gives exit 1 and names the check,
that a file with both a `main` and `test_` functions is refused, `--json`, the folder walk, and `--coverage` on [`cover_test.fahr`](../tests/cover_test.fahr),
where every planted change is caught, and on a file with an untested branch, where one survives.

**`frc doc` makes the reference.** [`check_doc.py`](../tests/check_doc.py) runs `frc doc` on examples and an interface and checks that each
signature, contract, struct field, global, label and host capability is in the Markdown, that a contract is not folded into the signature,
that `--json` parses, that a `///` doc-comment is shown and `--no-doc` leaves it out, and that a file `frc read` refuses `frc doc` refuses too, with nothing on standard output.

**`frc bind` binds.** [`check_bind.py`](../tests/check_bind.py) binds four modules and calls them from C, built with the address and
undefined-behaviour sanitizers against nanoFahr's `libnfvm.a`: each type that crosses at the ends of its range, refused arguments and
a refused `requires`, an `Undefined` result, globals kept and reset, a capability not granted and then granted, a host handler that calls
back in, a program that ends, out of fuel and resumed, a closed and a stale module, fixed arrays read, copied and lent to `edit` and
written back, `str` in and out with what is not UTF-8 refused, `T[]` read and lent to `edit`, the limits of the room, and the bytes layer
with short, long and random inputs, a `str` or an array longer than what is left, and an element out of range. It checks the manifest, and that what cannot be bound yet is refused with why.

**What a host gives back.** [`check_host.py`](../tests/check_host.py) runs programs on nanoFahr's VM with a small C host that answers each call with
bytes it is given: a `str` with characters of each length, an array, structs with a `str`, an array, a range and a `bool`, an enum's three cases, `ok`
and `err`, `some` and `none`, arrays of structs and of `str`, and an `f64` and a `u8` in the word; and 31 wrong answers, each of which halts the program
before it goes on: bytes that are not UTF-8 in each way they can fail, lengths and counts that are wrong or past the end, numbers past their type or
range, a `bool` that is 2, case numbers that name no case, and bytes left over.

## Limits

A million bytes of source, 262,143 tokens and 65,535 different names. A file that is larger is refused, and says so.

## How fast it is

60 frames of [the fire](../examples/fire.fahr), 320 by 200, without its window, in processor time on an M1 Pro, 2026-12-03:

| | nanoFahr's first interpreter | Its [prepared interpreter](https://github.com/PUtils/nanoFahr/blob/main/docs/design/speed.md) |
|---|---|---|
| `mfc` | 24.6 s | 6.7 s |
| frc before it kept anything in registers | 17.7 s | |
| frc | 5.6 s | 0.66 s |

The last is 11 ms a frame. microFahr's runner has to be built with the prepared interpreter, which nanoFahr has had since 2026-11-25.

## What comes next

1. What the language has and frc does not compile yet, listed as "Not yet" above, before it is proved.
2. Then each is proved, one at a time: its meaning in [the definition](../hol/README.md), `frc prove` for it, and the code against the definition.
