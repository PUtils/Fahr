#!/bin/sh
# The standard library's reference pages: one Markdown page in docs/lib for each interface (.ifahr) under frc/lib,
# made by frc doc from its signatures, contracts and doc-comments. A module in a folder, frc/lib/text/unicode.ifahr,
# gets the page docs/lib/text.unicode.md. The pages are never edited by hand: the words are in the .ifahr.
#
#   sh frc/lib/docs.sh            write the pages
#   sh frc/lib/docs.sh --check    say which pages are missing, out of date or left over, and exit 1 if any is
here=$(cd "$(dirname "$0")" && pwd -P)
root=$(dirname "$(dirname "$here")")
frc="$root/frc/frc"
out="$root/docs/lib"
check=
[ "$1" = --check ] && check=1

tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT

(cd "$here" && find . -name '*.ifahr' | LC_ALL=C sort) | while IFS= read -r f; do
    rel=${f#./}
    page=$(printf '%s' "${rel%.ifahr}" | tr / .).md
    "$frc" doc "$here/$rel" -o "$tmp/$page" 2>"$tmp/said" || { cat "$tmp/said" >&2; exit 1; }
done || exit 1

if [ -z "$check" ]; then
    mkdir -p "$out"
    for p in "$tmp"/*.md; do cp "$p" "$out/"; done
    exit 0
fi

bad=0
for p in "$tmp"/*.md; do
    name=$(basename "$p")
    if [ ! -f "$out/$name" ]; then
        echo "docs/lib/$name: missing; run sh frc/lib/docs.sh"; bad=1
    elif ! cmp -s "$p" "$out/$name"; then
        echo "docs/lib/$name: out of date; run sh frc/lib/docs.sh"; bad=1
    fi
done
for p in "$out"/*.md; do
    name=$(basename "$p")
    [ "$name" = README.md ] && continue
    [ -f "$tmp/$name" ] || { echo "docs/lib/$name: no interface in frc/lib makes it"; bad=1; }
done
exit $bad
