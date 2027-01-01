#!/bin/sh
# frc keygen N [-o FILE] [--hex]: N bytes of key for reverse(){}, from the system's random source.
#
# Making a key is its own step, apart from the build, so a build stays a function of the source and the key files. A key file is its bytes and
# nothing else, as nanoFahr's nfkeygen writes it, so file("k.key") reads it straight. --hex writes the bytes as hex digits and a new line instead:
# 64 of them for 32 bytes are what a key written in the program takes. N is 32 or more. The bytes themselves never go to a terminal.
usage() { echo "usage: frc keygen N [-o FILE] [--hex]   N bytes of key, 32 or more, from the system's random source" >&2; exit 2; }
count=
out=
hex=
while [ $# -gt 0 ]; do
    case $1 in
        -o) [ $# -ge 2 ] || usage; out=$2; shift ;;
        --hex) hex=1 ;;
        *[!0-9]* | '') usage ;;
        *) [ -z "$count" ] || usage; count=$1 ;;
    esac
    shift
done
[ -n "$count" ] || usage
# No more than 8 digits, so the number fits in the shell's arithmetic.
[ ${#count} -le 8 ] && [ "$count" -ge 32 ] || { echo "frc: a key is from 32 to 99999999 bytes" >&2; exit 2; }
if [ -z "$out" ] && [ -z "$hex" ] && [ -t 1 ]; then
    echo "frc: a key's bytes do not go to a terminal: write them to a file with -o or >, or as hex digits with --hex" >&2
    exit 2
fi
# /dev/urandom is the system's own generator, the one getentropy reads on macOS and Linux.
make() {
    if [ -n "$hex" ]; then
        head -c "$count" /dev/urandom | od -An -tx1 -v | tr -d ' \n' && echo
    else
        head -c "$count" /dev/urandom
    fi
}
if [ -z "$out" ]; then
    make || { echo "frc: the system's random source failed" >&2; exit 1; }
    exit 0
fi
# Only its owner reads a key file. A new file, written in full before it takes the name.
umask 077
tmp=$out.$$.tmp
make > "$tmp" && mv -f "$tmp" "$out" || { rm -f "$tmp"; echo "frc: cannot write $out" >&2; exit 1; }
