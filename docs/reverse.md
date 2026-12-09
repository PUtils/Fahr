<h1><img src="logo/fahr-mark.svg" alt="" height="32"> reverse(){}: a proposal</h1>

**Status: proposed. Nothing here is decided.** This page puts nanoFahr's [reverse{} design](https://github.com/PUtils/nanoFahr/blob/main/docs/design/reverse.md)
into Fahr: the syntax, what it means, and what is left to decide. Each question has options, their costs and a recommendation, which is input to the
decision and not the decision. Once decided, an item moves to [the design](design.md#decided).

## What it is for

`reverse(key) { ... }` keeps the code inside it from being read off the disk. Its bytecode is shipped encrypted, and the VM decrypts one instruction at
a time as it runs it, then clears it. It is for a game, or any program, whose author will not set up DRM: it moves an attacker from "unzip the folder"
to "find the key or trace the VM".

**It is mathematically safe, not foolproof.** The compiler and the VM are proved to run the encrypted code exactly as the plain code. Nothing proves
that the owner of the machine cannot get the code back: the key is on that machine while the code runs, and a tracer can record every instruction. The
docs and the compiler's messages keep the two words apart.

**It is not `crypt { }`.** `crypt` hides data, with fully homomorphic encryption, and never puts its key on the machine. `reverse` hides code, holds its
key at run time, and is far cheaper. The two work together: the decrypter that reveals what `crypt` computes runs inside `reverse`.

## The shape proposed

```
ngc void level_two() {
    reverse(file("keys/level2.key")) {
        spawn_bosses();
        run_level();
    } trace {
        panic exit;
    }
}
```

- **`reverse ( key ) block`** is a statement. The code of the block, and of the functions only it calls, is encrypted with the key.
- **What is in the parentheses is where the key comes from,** not the key: a key provider.
- **`trace { }` after it is optional.** It runs if a best-effort check finds a common tracer or debugger, and the program says what to do.

## The questions

### 1. What reverse covers

| Option | Cost |
|---|---|
| **A block, as above** | The VM has to know where each encrypted region starts and ends. A call out of the block runs plain code, and one into it from elsewhere has to be refused or encrypted twice |
| **A function, as a word in front of it:** `reverse(k) ngc void f()` | Simplest for the compiler and the VM: a region is whole functions. Says nothing finer than a function |
| **A module, in `fahr.config`:** `reverse(k) file { ... }` | No change to the code. Every function of the files is covered, which is what most games want |

**Recommendation: the block, and in `fahr.config` for whole files.** A block that is a function's whole body is the function form, so it needs no word
of its own. A function called only from inside a block is encrypted with it; one called from outside too stays plain, and the compiler says so.

### 2. What the parentheses take

The provider says where the key is at run time, which is the threat model, so the compiler types it by where the key comes from:

| Provider | Where the key is at run time | What the compiler says |
|---|---|---|
| `"text"`, a literal | In the shipped program, next to the lock | A warning that cannot be turned off: this hides the code from `strings`, and nothing more |
| `env("NAME")`, `file("path")`, `prompt()` | Given when the program starts | Nothing |
| `server(...)` | Sent by a server once it checks what the program sends | Needs a network capability |
| `from(value)` | Worked out from a value the program has made, such as the state at the end of the last level | A warning when the value has few bits |
| `token(...)` | From hardware or a licence | Needs that capability |

- **A number, `reverse(32)`, is not a provider.** A key generated at compile time and built into the program is the literal case with more bits.
  Making a key is its own step, `frc keygen 32 > level2.key`, so a build stays a pure function of the source and the key files, and the same source
  and keys give the same bytes. **Recommendation: refuse a number, and point to `frc keygen`.**
- **A passphrase goes through a slow key derivation** (Argon2id). Its cost, not the passphrase's length, is what slows a guesser down. The compiler
  warns on low entropy, never on a short count of characters.
- **Each provider is a host capability,** so the sandbox shows what a program reads its keys from.

### 3. A wrong or missing key

The VM can tell a wrong key before it runs anything: each region has a tag over its ciphertext (encrypt, then MAC), checked when the code enters it.

| Option | Cost |
|---|---|
| **It throws `Undefined`,** caught with `catch (Undefined)` or said with `throws(Undefined)`, as a sort that runs out of memory does | The program can say "wrong key" and go on. Every `reverse` needs a `try` or a `throws` around it |
| **The program stops,** with its own exit code | Nothing to write. A program cannot recover, or ask again |
| **It gives a value:** `reverse(k) { ... } else { ... }` | A new form of handler, used nowhere else |

**Recommendation: it throws `Undefined`.** It is the same as the other things that can fail for lack of something outside the program. A provider that
cannot fail, a literal, throws nothing.

### 4. What may be inside

- **Anything that compiles outside it,** with the same meaning: `reverse` changes what the bytes on disk look like and how fast the code runs, never
  what it does. **Recommendation: no restriction.**
- **`hot` functions:** hot reload swaps code while it runs, which an encrypted region makes harder. **Recommendation: refused inside `reverse` at first.**
- **Nested `reverse` with another key:** a region inside a region, such as each level's code inside the game's. **Recommendation: allowed, each region
  with its own key, which is how [progressive decryption](https://github.com/PUtils/nanoFahr/blob/main/docs/design/reverse.md#per-region-keyed-decryption-and-progressive-decryption) is written:**

```
reverse(from(level_one_state)) {
    run_level_two();
}
```

### 5. `trace { }` and `panic exit`

`trace { }` runs if a cheap check finds a lazy tracer: a debugger attached to the process, breakpoint bytes, timing that is far off. It never finds a
tracer that runs the whole VM in an emulator, and it can be patched out. So:

- **It is opt-in, and never on by default,** since it also fires on honest players' virtual machines, Wine and antivirus.
- **It needs a way to stop at once.** Fahr has no `exit` statement yet. **Recommendation: two, as nanoFahr's design has them:** `panic exit;` stops on
  the instruction, with no cleanup, and `lazy exit;` runs what `main` returning runs. Both take an optional code, `panic exit 3;`.
- **Recommendation: `trace` may only follow a `reverse`,** so it is never mistaken for protection on its own.

### 6. Read-resistance after decryption

With the key, the decrypted bytecode is plain nanoFahr, which anyone can read. Randomising the instruction encoding for each build, with a VM made for
that build and proved equivalent, means a crack of one copy does not work on the next. **Recommendation: later, as a `fahr.config` option,
`reverse encoding random;`.** It needs a VM generator in nanoFahr first.

## What is proved, and what is assumed

- **Proved, in HOL4:** encrypting is a pure function of the code and the key; for every key, the decrypting VM on the encrypted code behaves as the plain
  VM on the plain code; at most one instruction's plaintext is in memory at each step; `frc keygen` writes the bytes the system gives it. The key is an
  input, so each theorem holds for every key.
- **Assumed:** the cipher is secure, the system's random numbers are good, and the CPU and the system are what they say. HOL4 proves that decrypting
  undoes encrypting, never that the cipher is hard to break.

## What it needs

1. **The syntax decided,** and added to [the grammar](grammar.md): `"reverse" "(" expr ")" block [ "trace" block ]`.
2. **A decrypting fetch in nanoFahr:** a region table in the bytecode file, a key slot for each region, and ChaCha20 with the instruction's address as
   the counter, so any instruction decrypts on its own, as a jump needs. Its proof is the theorem above.
3. **`frc keygen`,** and the providers as host capabilities.
4. **frc:** checking the providers, putting a region's functions together, encrypting them, and the throw for a wrong key.
5. **`trace { }`,** and `panic exit` and `lazy exit`.
