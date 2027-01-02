<h1><img src="../logo/fahr-mark.svg" alt="" height="32"> The standard library</h1>

**Status: begun, 2026-12-29.** The modules that come with `frc`, in [`frc/lib`](../../frc/lib). A program imports one as any
other module, `import file { open, FileError };`, and `frc` finds it there with no `libs` entry. Libraries that do not come with
`frc` are [packages](../reference/libs-config.md), named in `fahr.config` and fetched from a folder, git or a registry.

Each page here is made by [`frc doc`](../../frc/README.md#tests-and-documentation) from a module's interface, its `.ifahr`:
the signatures, the contracts `frc` checks, and the doc-comments. The pages are never edited by hand. `sh frc/lib/docs.sh`
makes them again, and `sh frc/lib/docs.sh --check`, which the tests run, says which one is out of date.

## Modules

| Area | Module | What it has | Capabilities |
|---|---|---|---|
| Core | [`cmp`](cmp.md) | Where one value is against another, the smaller or larger of two, a value kept between two others | none |
| Core | [`bits`](bits.md) | The bits of a 64-bit word: count them, find the highest and lowest, powers of two, reverse the bits or the bytes | none |
| Core | [`num`](num.md) | Whole numbers read from text and written in any base from 2 to 36 | none |
| Core | [`optional`](optional.md) | Questions to ask an `option`, its value or a fallback, and a `result` or another `option` made from it | none |
| Core | [`outcome`](outcome.md) | Questions to ask a `result`, its value or error as an `option`, and the value or error changed by a function | none |
| Math | [`math`](math.md) | Correctly rounded functions of `f64`: `sqrt`, the sign, the next number up or down, and whether a value is a NaN or an infinity | none |
| Math | [`random`](random.md) | A seeded generator, xoshiro256**: 64-bit numbers, a number below `n` or between two, a float from 0 to 1, each as likely as the others | `entropy` (6), to seed from the system |
| Text | [`text`](text.md) | Whether a `str` is blank, and the start or end two have in common, counted in code points | none |
| Text | [`encoding`](encoding.md) | Bytes written as hexadecimal, base32, base64 and percent-encoded text | none |
| Files and I/O | [`file`](file.md) | Files and folders as bytes: open, read, write, close, make, remove, whether a path is there | `fs` (10) |

## How a module is laid out

- **One module, one interface.** `frc/lib/NAME.fahr` is the code and `frc/lib/NAME.ifahr` the names it makes public. A name the
  interface does not declare is private to the module.
- **A module that grows becomes a folder.** A dot in a module's name is a folder: `import text.unicode` is
  `frc/lib/text/unicode.ifahr`, and its page is `text.unicode.md`.
- **Tests sit beside the code,** in `frc/lib/NAME_test.fahr`. `frc test frc/lib` runs them all, and the tests run them too.
  A module that uses a capability has its tests run with it granted.
- **No module is a grab-bag.** A module is named for what it holds, never `util`, `misc`, `common` or `helpers`.

## Names

- **Modules** are short lowercase nouns: `file`, `text`, `math`, `time`, `net`.
- **Functions and values** are camelCase, as the whole standard library and the host calls are: `writeFileBytes`, `sortBy`.
- **Types and their cases.** Types are PascalCase, `FileError`, and their cases camelCase, `notFound`.
- **The module is the first word.** A name does not repeat its module: `file.open`, not `file.fileOpen`.
- **Whole words.** `capacity`, `options`, `error`, not `cap`, `opts`, `err`, except for a few everyone writes short, as `len`,
  `id`, `url`.

**The verbs** say what a call does with what it is given, so a name tells it without the signature:

| Verb | Meaning |
|---|---|
| `toX` | Makes a new value of another kind from one it reads, and may copy |
| `fromX` | Makes a value from the parts it is given, and may check them |
| `encode`, `decode` | Bytes to a value and back |
| `toStr`, `fromStr` | A value to its text, as the language's own `toStr`, and text back to a value |
| `get`, `find`, `take` | Give an `option`: absent is an ordinary answer |
| `require` | Gives a `result`: absent is an error |
| `isX`, `hasX` | Give a `bool` |
| `len`, `count` | `len` is known at once, `count` is worked out |
| `push`, `pop`, `insert`, `remove`, `clear` | Change a collection where it is |
| `sorted`, `reversed`, `trimmed` | Give a changed copy, beside `sort`, `reverse`, `trim`, which change in place |
| `open`, `close`, `write` | A file or a socket |

**Keywords are not names.** `read`, `parse`, `exists`, `free`, `in` and `is` are keywords, so no function has those names: a
file is read with `readH`.

**Errors are enums** with a case for each way a call can fail, as `FileError` is, and a call that can fail gives a `result`.
An error is never a sentinel value, such as `-1` or an empty string.

## Documentation

- **`//!` opens each interface** with what the module is for and, on a line of its own, the capabilities it uses:
  `Capabilities: fs (10).`
- **`///` above each declaration** says what the signature does not: units, ranges, what is given back when, and the order
  things happen in.
- **A contract is better than words.** What a `requires` or an `ensures` can say is said there, so `frc` checks it and the page
  shows it.

## Capabilities

A module reaches the outside world only through host capabilities, and each one it uses is declared once, at the top of its
`.fahr`, with the number in that one place:

```fahr
host panic i64 fs(panic i64 arg, read modulo u8[] inp, edit modulo u8[] out) = 10;
```

A module that uses none is pure: it computes, and what it gives depends only on what it is given.
