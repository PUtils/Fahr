<h1><img src="logo/fahr-mark.svg" alt="" height="32"> Getting started with Fahr</h1>

This is an early release. The toolchain is involved — building the compiler needs CompCert — so the steps below are worth following in order. By the end you will have built the compiler and run a Fahr program.

## Prerequisites

Required:

- A C toolchain.
- [CompCert](https://compcert.org/) (`ccomp`) — microFahr's compiler `mfc` is built with it.
- `clang`.
- A static [raylib](https://www.raylib.com/), for the windowed examples. `frc` and `mfc` look for it under `RAYLIB=path`, default `/opt/homebrew`.

Optional:

- [HOL4](https://hol-theorem-prover.org/) (`HOLDIR=path`), needed only for `frc prove`.
- [CakeML](https://cakeml.org/) (`CAKEMLDIR=path`), needed only for `frc version` to report its version.

## Layout: three repositories, side by side

Fahr is built from three repositories, and the simplest setup is to clone all three into one parent folder. Checked out side by side, the tools find each other with no environment variables: `frc` finds microFahr's `mfrun` and `nfas` in `../microFahr/build`, and nanoFahr in `../nanoFahr`.

```bash
mkdir fahr && cd fahr
git clone https://github.com/PUtils/Fahr.git
git clone https://github.com/PUtils/nanoFahr.git
git clone https://github.com/PUtils/microFahr.git
```

## Build mfc

microFahr's compiler `mfc` needs nanoFahr beside it (the clone above puts it there). Build and test it:

```bash
cd microFahr
make
make test
```

This produces `build/mfc` and the host runner. (`make test` runs the windowed examples, so it uses raylib.)

## Build frc

Back in Fahr, one command builds `frc` and runs its tests. It looks for `mfc` in `../microFahr/build`, or wherever `MFC` points:

```bash
cd ../Fahr
python3 tests/check_frc.py
```

To run `frc` from anywhere, install a link to it on your `PATH` — this goes in `~/.local/bin` and needs no `sudo`:

```bash
sh frc/install.sh
```

## Build and run a program

`frc build` makes a program, and `frc check` runs the names, types and proofs without building:

```bash
frc/frc build examples/life.fahr   # makes ./life
./life                             # Conway's Game of Life, a few generations
frc/frc check examples/fire.fahr   # names, types and proofs, builds nothing
```

`./life` prints each generation as a grid of `#` and `.` and exits 0. `frc check` prints any errors and warnings it finds, or nothing when everything checks out, as with `fire.fahr` here. When a program carries contracts it cannot settle on its own — such as the loop invariants in `examples/life.fahr` and `examples/sum_to.fahr` — `frc check` reports them as warnings, and `frc prove` discharges them with the machine-checked prover (this needs HOL4; see Prerequisites).

Programs run sandboxed. File access is confined to the directory named by the `MFRUN_FS_ROOT` environment variable; with none set, the runtime grants no file access, so a program that opens a file does not start. (The examples above use no files.)

## Next steps

- [The reference](reference/README.md): a page for every keyword, type, operator and host call.
- [The design](design.md): what is decided, and what is still open.
- `frc explain F0042` — what an error code means, with an example and what to do about it.
- `frc --version` — the versions of frc, nanoFahr and microFahr, and which backends are built.
