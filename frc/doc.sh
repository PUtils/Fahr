#!/bin/sh
# frc doc: a Markdown API reference for a Fahr file or an interface (.ifahr), from the
# signatures it declares and the contracts frc checks, with any /// doc-comments. The file
# is read for how it is written first, so that frc doc refuses what frc read refuses; the
# reference itself is then made from the source by doc.awk, which needs nothing built.
#
#   frc doc FILE [-o OUT] [--json] [--no-doc]
#   frc doc [FOLDER]                 every .fahr and .ifahr under the folder (or the project)
#
# --json writes one object a declaration, for editors and the web. With no -o the reference
# goes to standard output. A doc-comment -- a /// block right above a declaration, or //! for
# the file -- is read as that declaration's description and put in the reference above its
# signature. --no-doc leaves the doc-comments out, for a reference of signatures and contracts
# alone.
launcher=$1
shift
here=$(dirname "$0")

file= out= json= nodoc=
while [ $# -gt 0 ]; do
    case "$1" in
        --json) json=1 ;;
        --no-doc) nodoc=1 ;;
        -o) [ $# -ge 2 ] || { echo "frc doc: -o takes a file" >&2; exit 2; }; out=$2; shift ;;
        -*) echo "frc doc: no such option: $1" >&2; exit 2 ;;
        *) [ -z "$file" ] || { echo "frc doc: one file or folder at a time" >&2; exit 2; }; file=$1 ;;
    esac
    shift
done

# one FILE: validate how it is written, then write its reference.
one() { # FILE TITLE
    "$launcher" read "$1" >&2 || exit 1
    awk -v title="$2" -v json="$json" -v nodoc="$nodoc" -f "$here/doc.awk" "$1"
}

# A whole project or folder: a reference per file, in order, under one heading.
walk() { # DIR
    find "$1" -type d \( -name '.*' -o -name build \) -prune -o -type f \( -name '*.fahr' -o -name '*.ifahr' \) -print \
        | LC_ALL=C sort | while IFS= read -r f; do
        rel=${f#"$1"/}
        "$launcher" read "$f" >&2 || exit 1
        if [ -n "$json" ]; then
            awk -v title="$rel" -v json=1 -v nodoc="$nodoc" -f "$here/doc.awk" "$f"
        else
            printf '\n<!-- %s -->\n\n' "$rel"
            awk -v title="$rel" -v nodoc="$nodoc" -f "$here/doc.awk" "$f"
        fi
    done
}

run() {
    if [ -z "$file" ] || [ -d "$file" ]; then
        top=${file:-.}
        if [ -z "$file" ]; then
            d=$(pwd -P)
            while [ ! -f "$d/fahr.config" ] && [ "$d" != / ]; do d=$(dirname "$d"); done
            [ -f "$d/fahr.config" ] && top=$d
        fi
        walk "${top%/}"
    else
        [ -f "$file" ] || { echo "frc doc: no such file: $file" >&2; exit 2; }
        one "$file" "$(basename "$file")"
    fi
}

if [ -n "$out" ]; then
    tmp=$(mktemp) || exit 2
    trap 'rm -f "$tmp"' EXIT
    run > "$tmp" || exit 1
    rm -f "$out"
    mv "$tmp" "$out"
    echo "frc doc: wrote $out" >&2
else
    run
fi
