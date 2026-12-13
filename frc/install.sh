#!/bin/sh
# Puts frc on PATH: a link to this checkout's frc/frc in a folder of PATH, so that frc runs from anywhere, and runs this checkout as it changes.
#
#   sh frc/install.sh [FOLDER]
#
# FOLDER is ~/.local/bin by default, which needs no sudo; ~/bin is another. For every user, sudo sh frc/install.sh /usr/local/bin.
# Where Fahr, nanoFahr and microFahr are checked out side by side, frc needs no variable: it finds the other two next to this repository.
# MFAHR and NANOFAHR say where they are otherwise. HOLDIR is only for frc prove, and CAKEMLDIR only for frc version to show CakeML. What
# is needed goes in the shell's profile, as this prints; it changes no profile itself.
set -e
here=$(cd "$(dirname "$0")" && pwd -P)
dir=${1:-$HOME/.local/bin}
mkdir -p "$dir"
if [ -e "$dir/frc" ] && [ ! -L "$dir/frc" ]; then
    echo "frc install: $dir/frc is there already, and is not a link: take it away first" >&2
    exit 1
fi
ln -sf "$here/frc" "$dir/frc"
echo "frc install: $dir/frc is a link to $here/frc"
[ -x "$here/../build/frc" ] || echo "frc install: frc is not built yet: run python3 tests/check_frc.py in $(dirname "$here")"
case ":$PATH:" in
    *":$dir:"*) ;;
    *) echo "frc install: $dir is not on PATH: add  export PATH=\"$dir:\$PATH\"  to the shell's profile" ;;
esac
# What frc looks for, and where it finds it now
root=$(dirname "$here")
[ -n "${MFAHR:-}" ] || [ -x "$root/../microFahr/build/mfrun" ] || echo "frc install: microFahr is not next to this repository: set MFAHR to its build folder, for frc build"
[ -n "${NANOFAHR:-}" ] || [ -f "$root/../nanoFahr/tools/nfas.c" ] || echo "frc install: nanoFahr is not next to this repository: set NANOFAHR to it, for frc version"
[ -n "${HOLDIR:-}" ] || echo "frc install: only for frc prove: HOLDIR, HOL4's folder, is not set"
[ -n "${CAKEMLDIR:-}" ] || echo "frc install: only for frc version to show CakeML: CAKEMLDIR is not set"
echo
"$dir/frc" version
