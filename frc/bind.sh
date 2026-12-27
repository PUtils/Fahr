#!/bin/sh
# frc bind: glue for calling a module's functions from another language. docs/design/bindings.md is the design.
#
#   frc bind FILE [--lang c] [-o DIR] [--prefix NAME] [--export a,b]
#
# The functions bound are those FILE's interface, FILE.ifahr next to it, declares; --export names them instead, for a file with no
# interface. bind writes, next to FILE so that fahr.config and imports still resolve, a copy of FILE with the bind form added: a host
# call on the bind capability, and for each function one that decodes and checks its arguments, calls it and answers, and a main that
# asks which to run. It builds that with frc and nfas, adds the bind entry after the program's start, and writes, in DIR (default .):
#
#   NAME.h, NAME.c      the module's C API, with its bytecode in NAME.c
#   fahr_rt.h, fahr_rt.c   the runtime every bound module shares, over nanoFahr's nf_vm.h
#   NAME.bind.json      the manifest
#
# NAME is the file's name without .fahr, or --prefix.
launcher=$1
shift
here=$(dirname "$0")
usage() { echo "usage: frc bind FILE [--lang c] [-o DIR] [--prefix NAME] [--export a,b]" >&2; exit 2; }

file= dir=. prefix= exports= lang=c
while [ $# -gt 0 ]; do
    case "$1" in
        -o) [ $# -ge 2 ] || usage; dir=$2; shift ;;
        --prefix) [ $# -ge 2 ] || usage; prefix=$2; shift ;;
        --export) [ $# -ge 2 ] || usage; exports=$2; shift ;;
        --lang) [ $# -ge 2 ] || usage; lang=$2; shift ;;
        -*) usage ;;
        *) [ -z "$file" ] || usage; file=$1 ;;
    esac
    shift
done
[ -n "$file" ] || usage
[ -f "$file" ] || { echo "frc bind: no such file: $file" >&2; exit 2; }
case $lang in c) ;; *) echo "frc bind: no binding for $lang yet; there is c" >&2; exit 2 ;; esac
module=$(basename "$file" .fahr)
[ -n "$prefix" ] || prefix=$module
case $prefix in [A-Za-z_]*) ;; *) echo "frc bind: $prefix cannot start a C name: say another with --prefix" >&2; exit 2 ;; esac
case $prefix in *[!A-Za-z0-9_]*) echo "frc bind: $prefix is not a C name: say another with --prefix" >&2; exit 2 ;; esac
[ -d "$dir" ] || { echo "frc bind: no such folder: $dir" >&2; exit 2; }
tools=${MFAHR:-$here/../../microFahr/build}
[ -x "$tools/nfas" ] || { echo "frc bind: microFahr's nfas is not in $tools: build microFahr, or say where it is with MFAHR" >&2; exit 2; }

tmpd=$(mktemp -d) || exit 2
synth=
cleanup() { rm -rf "$tmpd"; [ -z "$synth" ] || rm -f "$synth"; }
trap cleanup EXIT
trap 'exit 2' INT TERM

awk -f "$here/doc.awk" -v json=1 "$file" | grep '"kind":"function"' > "$tmpd/all"
if grep -q '"kind":"function","name":"main"' "$tmpd/all"; then
    echo "frc bind: $file has a main; a module to bind has none, as the bind form gives it its own" >&2; exit 1
fi
# Which functions: --export, or the interface's
if [ -z "$exports" ]; then
    iface=${file%.fahr}.ifahr
    [ -f "$iface" ] || { echo "frc bind: $file has no interface, $(basename "$iface"): write one, or name the functions with --export" >&2; exit 1; }
    exports=$(sed -n 's/^[^/]*[ 	]\([A-Za-z_][A-Za-z0-9_]*\)[ 	]*(.*$/\1/p' "$iface" | grep -v '^host$' | tr '\n' ',')
fi
: > "$tmpd/chosen"
for n in $(printf '%s' "$exports" | tr ',' ' '); do
    grep "\"name\":\"$n\"" "$tmpd/all" | head -1 > "$tmpd/one"
    [ -s "$tmpd/one" ] || { echo "frc bind: $file has no function $n" >&2; exit 1; }
    cat "$tmpd/one" >> "$tmpd/chosen"
done
[ -s "$tmpd/chosen" ] || { echo "frc bind: there is nothing to bind" >&2; exit 1; }

# The module's structs, enums and functions with their types, as frc's signature table has them, once frc has checked it
"$launcher" sigs "$file" > "$tmpd/types" || { echo "frc bind: $file does not check" >&2; exit 1; }

# The bind form, next to the file
synth=$(dirname "$file")/.frcbind.$$.fahr
{ cat "$file"; awk -f "$here/bind_types.awk" -f "$here/bind.awk" -v what=fahr -v types="$tmpd/types" "$tmpd/chosen"; } > "$synth" || exit 1
FRC_BIND_FORM=1 "$launcher" asm "$synth" > "$tmpd/a.nfahr" 2> "$tmpd/err" || {
    cat "$tmpd/a.nfahr" "$tmpd/err" | sed "s|$(basename "$synth")|$(basename "$file") (with the bind form)|g" >&2
    echo "frc bind: the bind form of $file does not build" >&2
    exit 1
}

# The bind entry: the program's start without its setup, after the halt that ends the start. It runs main again, which asks which
# export to run. Its pc is the number of instructions before it.
awk '
    /^\.code/ { code = 1; print; next }
    code && !done && /^    li r14, / { top = $0 }
    code && !done && /^    jal r15, F/ { call = $0 }
    code && /^    [a-z]/ && !done { n++ }
    { print }
    code && !done && /^    halt r0$/ {
        print "    li r11, 0"; print top; print call; print "    halt r0"
        done = 1
        print n > "/dev/stderr"
    }
' "$tmpd/a.nfahr" > "$tmpd/b.nfahr" 2> "$tmpd/pc"
bind_pc=$(cat "$tmpd/pc")
[ -n "$bind_pc" ] || { echo "frc bind: cannot find where the program starts" >&2; exit 1; }
"$tools/nfas" "$tmpd/b.nfahr" -o "$tmpd/b.nfb" || exit 1

# The .nfb, read out: its sizes, its capabilities, its code and its data. Version 1 only; version 2 has encrypted regions.
nfb=$tmpd/b.nfb
words() { od -An -v -tu8 -j "$1" -N "$2" "$nfb" | tr -s ' \n' '  '; }
set -- $(od -An -v -tu4 -j 4 -N 4 "$nfb")
[ "$1" = 1 ] || { echo "frc bind: the bytecode is version $1, and bind reads version 1" >&2; exit 1; }
set -- $(words 8 48)
code_len=$1 mem_size=$2 io_cap=$3 ncaps=$4 data_len=$5 modules=$6
caps=
[ "$ncaps" -gt 0 ] && caps=$(od -An -v -tu4 -j 56 -N $((ncaps * 4)) "$nfb" | tr -s ' \n' '  ' | sed 's/^ //; s/ $//; s/ /,/g')
code_off=$((56 + ncaps * 4))
bytes() { od -An -v -tu1 -j "$1" -N "$2" "$nfb" | awk '{ s = ""; for (i = 1; i <= NF; i++) s = s (i > 1 ? "," : "") $i; print "'"$3"' " s }'; }
{
    echo "meta $code_len $mem_size $io_cap $data_len $modules $bind_pc"
    echo "caps $caps"
    bytes "$code_off" $((code_len * 8)) code
    [ "$data_len" -gt 0 ] && bytes $((code_off + code_len * 8)) "$data_len" data
} > "$tmpd/bytecode"

src=$(basename "$file")
for what in h c json; do
    case $what in h) out=$dir/$prefix.h ;; c) out=$dir/$prefix.c ;; json) out=$dir/$prefix.bind.json ;; esac
    awk -f "$here/bind_types.awk" -f "$here/bind.awk" -v what=$what -v types="$tmpd/types" -v module="$module" -v prefix="$prefix" -v source="$src" -v bytecode="$tmpd/bytecode" \
        "$tmpd/chosen" > "$tmpd/out" || exit 1
    mv "$tmpd/out" "$out"
done
cp "$here/bind/fahr_rt.h" "$here/bind/fahr_rt.c" "$dir/"
echo "frc bind: $prefix.h, $prefix.c, fahr_rt.h, fahr_rt.c and $prefix.bind.json in $dir"
