<h1><img src="logo/fahr-mark.svg" alt="" height="32"> reverse(){}</h1>

**Status: decided, 2026-12-10.** The syntax and meaning below are settled, and the grammar has them. frc reads and checks `reverse`, and with a key written in the
program it writes the assembly that nfas encrypts; it makes no program of it until nanoFahr's decrypting runtime lands. This page takes nanoFahr's [reverse{} design](https://github.com/PUtils/nanoFahr/blob/main/docs/design/reverse.md)
into Fahr, and states, as importantly, its honest limits.

## What it is for

`reverse(key) { ... }` keeps the code inside it from being read off the disk. Its bytecode is shipped encrypted, and the VM decrypts one instruction at
a time as it runs it, then clears it. It is for a game, or any program, whose author will not set up DRM: it moves an attacker from "unzip the folder"
to "find the key or trace the VM".

**It is mathematically safe, not foolproof.** The compiler and the VM are proved to run the encrypted code exactly as the plain code. Nothing proves
that the owner of the machine cannot get the code back: the key is on that machine while the code runs, and a tracer can record every instruction. The
docs and the compiler's messages keep the two words apart.

**It is not `crypt { }`.** `crypt` hides data, with fully homomorphic encryption, and never puts its key on the machine. `reverse` hides code, holds its
key at run time, and is far cheaper. The two work together: the decrypter that reveals what `crypt` computes runs inside `reverse`.

## The shape

```
ngc throws(Undefined) void level_two() {
    reverse(file("keys/level2.key")) {
        spawn_bosses();
        run_level();
    }
}
```

- **`reverse ( key ) block`** is a statement. The code of the block, and of the functions only it calls, is encrypted with the key.
- **What is in the parentheses is where the key comes from,** not the key: a key provider.
- **A whole file is covered from `fahr.config`,** with no change to its code, which is what most games want.

## What is decided

### 1. What reverse covers

**A block statement, `reverse(key) { ... }`, and a `fahr.config` form for whole files.** A block that is a function's whole body needs no word of its
own. A function called only from inside a block is encrypted with it; one called from outside too stays plain, and the compiler says so.

**The `fahr.config` form** (decided 2027-01-01) is one `reverse { }` block, with a key for each file it covers, so the option is stated once:

```
reverse {
    "src/level2.fahr" file("keys/level2.key");
    "src/boss.fahr" env("BOSS_KEY");
    key env("BOSS_KEY") "keys/boss.key";
}
```

Each function of a covered file is encrypted, whoever calls it, and a block inside keeps its own key. An entry that starts with `key` is for the build:
to encrypt, the build needs the key that `env`, `prompt`, `server` or `token` give only at run time, so it says which file holds it, and a build stays a
function of its source and its key files. A `file` provider needs no entry, since the build reads the same file, and `from` is only for a block in
the code, as its value is the program's.

### 2. What the parentheses take

A key **provider**, not a key, since where the key is at run time is the threat model. The compiler types the provider by where the key comes from:

| Provider | Where the key is at run time | What the compiler says |
|---|---|---|
| `"text"`, a literal | In the shipped program, next to the lock | A warning that cannot be turned off: this hides the code from `strings`, and nothing more |
| `env("NAME")`, `file("path")`, `prompt()` | Given when the program starts | Nothing |
| `server(...)` | Sent by a server once it checks what the program sends | Needs a network capability |
| `from(value)` | Worked out from a value the program has made, such as the state at the end of the last level | A warning when the value has few bits |
| `token(...)` | From hardware or a licence | Needs that capability |

- **A number, `reverse(32)`, is not a provider, and is refused.** A key generated at compile time and built into the program is the literal case with
  more bits. Making a key is its own step, `frc keygen 32 > level2.key`, so a build stays a pure function of the source and the key files, and the same
  source and keys give the same bytes.
- **`frc keygen N [-o FILE] [--hex]`** (decided 2027-01-01) writes N bytes, 32 or more, from the system's random source: raw, as nanoFahr's
  `nfkeygen` does, so a key file is its bytes and nothing else, or as hex digits with `--hex`. The raw bytes never go to a terminal.
- **A passphrase goes through a slow key derivation** (Argon2id). Its cost, not the passphrase's length, is what slows a guesser down. The compiler
  warns on low entropy, never on a short count of characters.
- **Until frc has Argon2id, a literal is a key written out** (decided 2027-01-01): exactly 64 hex digits, its 32 bytes, as `frc keygen 32 --hex`
  writes them. Any other text is refused, so that no program's key changes when the derivation comes.
- **Each provider is a host capability,** so the sandbox shows what a program reads its keys from. They share one, `CAP_KEY`, capability 14
  (decided 2027-01-01), whose word says which: 1 `env`, 2 `file`, 3 `prompt`, 4 `server` and 5 `token`. A literal and `from` need no host.

### 3. A wrong or missing key

**It throws `Undefined`,** caught with `catch (Undefined)` or said with `throws(Undefined)`, as a sort that runs out of memory does. It is the same as
the other things that can fail for lack of something outside the program. The VM tells a wrong key before it runs anything: each region has a tag over
its ciphertext (encrypt, then MAC), checked when the code enters it. A provider that cannot fail, a literal, throws nothing.

### 4. What may be inside

**Anything that compiles outside it,** with the same meaning: `reverse` changes what the bytes on disk look like and how fast the code runs, never what
it does. A `hot` function may be inside, though hot reload of an encrypted region is harder for the runtime. A `reverse` may nest inside another with
its own key, which is how [progressive decryption](https://github.com/PUtils/nanoFahr/blob/main/docs/design/reverse.md#per-region-keyed-decryption-and-progressive-decryption)
is written:

```
reverse(from(level_one_state)) {
    run_level_two();
}
```

### 5. No tracer detection

There is no `trace { }` block and no `exit` statement in this design. A cheap check for a debugger never finds a tracer that runs the whole VM in an
emulator, and it can be patched out, so building it into the language would promise a protection it cannot keep. The security story rests on the key, not
on detecting who is watching.

### 6. Read-resistance after decryption

With the key, the decrypted bytecode is plain nanoFahr, which anyone can read. Randomising the instruction encoding for each build, with a VM made for
that build and proved equivalent, means a crack of one copy does not work on the next. **This comes later, as a `fahr.config` option,
`reverse encoding random;`.** It needs a VM generator in nanoFahr first.

## What is proved, and what is assumed

- **Proved, in HOL4:** encrypting is a pure function of the code and the key; for every key, the decrypting VM on the encrypted code behaves as the plain
  VM on the plain code; at most one instruction's plaintext is in memory at each step; `frc keygen` writes the bytes the system gives it. The key is an
  input, so each theorem holds for every key.
- **Assumed:** the cipher is secure, the system's random numbers are good, and the CPU and the system are what they say. HOL4 proves that decrypting
  undoes encrypting, never that the cipher is hard to break.

## What it needs

frc compiles `reverse` once these are built, in order:

1. **A decrypting fetch in nanoFahr:** a region table in the bytecode file, a key slot for each region, and ChaCha20 with the instruction's address as
   the counter, so any instruction decrypts on its own, as a jump needs. The file format, the assembler's `.keyslot` and `.reverse`, the cipher and the
   abstract model are built; the decrypting step in the runner is being built. Its proof is the theorem above.
2. **`frc keygen`,** and the providers as host capabilities.
3. **frc:** checking the providers, which is done, putting a region's functions together, encrypting them, the throw for a wrong key, and the
   `fahr.config` form.
4. **Later:** per-build randomised encoding, as a `fahr.config` option, once nanoFahr has a proved VM generator.
